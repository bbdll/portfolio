--!strict
-- S3.4 Arayüz veri modeli: Mac bunu doğrudan arayüze basar; mantık arayüzde olmaz. Metinler
-- Strings'ten, sayılar Economy.format ile. Birleştirici modül (S3): kardeş saf modülleri require eder.
-- Roblox API'si yok.

local Boxes = require("./Boxes")
local CafeSave = require("./CafeSave")
local CafeTier = require("./CafeTier")
local CatCatalog = require("./CatCatalog")
local DailyReward = require("./DailyReward")
local Decor = require("./Decor")
local Economy = require("./Economy")
local IncomeTick = require("./IncomeTick")
local IndexRewards = require("./IndexRewards")
local Onboarding = require("./Onboarding")
local Events = require("./Events")
local Hooks = require("./Hooks")
local Passes = require("./Passes")
local PlaytimeRewards = require("./PlaytimeRewards")
local Pets = require("./Pets")
local Progression = require("./Progression")
local Quests = require("./Quests")
local Roster = require("./Roster")
local Strings = require("./Strings")
local Tutorial = require("./Tutorial")
local FeatureTips = require("./FeatureTips")

local HudModel = {}

HudModel.INDEX_PAGE_SIZE = 24
HudModel.STORAGE_SORTS = { "value", "tier", "newest", "name" }

export type Context = {
	now: number,
	session: any?,
	passes: any?, -- Passes.effects
	owned: { [string]: boolean }?, -- sahip olunan pass'ler (Starter teklifi)
	event: any?,
	friends: number?,
}

local RANK: { [string]: number } = {}
for i, tier in CatCatalog.TIERS do
	RANK[tier.id] = i
end

local function money(amount: number): string
	return Economy.format(math.max(0, amount))
end

local function round1(x: number): string
	local s = string.format("%.1f", x)
	return (string.gsub(s, "%.0$", ""))
end

-- Kutu kartları: fiyat, etkin luck, alınabilir mi, kilit; en sonda Wish.
local function boxes(data: CafeSave.Data, ctx: Context, e: Progression.Effects): { any }
	local rb = Progression.rebirthBonuses(data.progression.rebirths)
	local input: Boxes.LuckInput = {
		skill = e.luckSkill,
		rebirth = rb.luck,
		luckyEvery = e.luckyEvery,
		food = Quests.foodLuck(data.buffs :: any, ctx.now),
		event = if ctx.event then ctx.event.luck else nil,
		pass = if ctx.passes then ctx.passes.luck else nil,
	}
	local list = {}
	for _, box in Boxes.BOXES do
		local name = Strings.get("box_" .. box.id)
		if box.wish then
			table.insert(list, {
				id = box.id,
				name = name,
				wish = true,
				ready = Boxes.canOpenWish(data.boxState :: any, ctx.now),
				progress = math.min(1, data.boxState.starTreats / Boxes.WISH_THRESHOLD),
				progressText = Strings.get("hud_wish_progress", { have = data.boxState.starTreats, need = Boxes.WISH_THRESHOLD }),
			})
		else
			local price = Boxes.price(box.id) :: number
			local locked = box.minRebirth ~= nil and data.progression.rebirths < box.minRebirth
			local luck = Boxes.effectiveLuck(box.id, input, data.boxState :: any)
			local gifts = data.giftBoxes[box.id] or 0
			table.insert(list, {
				id = box.id,
				name = name,
				price = price,
				priceText = money(price),
				luck = luck,
				luckText = Strings.get("hud_box_luck", { luck = round1(luck) }),
				affordable = not locked and (gifts > 0 or data.cash >= price),
				locked = locked,
				lockText = if locked then Strings.get("hud_box_locked_rebirth", { n = box.minRebirth }) else nil,
				gifts = gifts,
				lucky = Boxes.isLucky(data.boxState :: any, e.luckyEvery),
			})
		end
	end
	return list
end

local function questList(data: CafeSave.Data): { any }
	local list = {}
	for _, kind in { "starter", "daily", "weekly" } do
		local set = (data.quests :: any)[kind]
		if set then
			local current = if kind == "starter" then Quests.starterCurrent(set) else nil
			for index, q in set.quests do
				if kind ~= "starter" or index == current then
					local key = if kind == "starter" then "starter_" .. q.id else "quest_" .. q.id
					table.insert(list, {
						set = kind,
						index = index,
						id = q.id,
						text = Strings.get(key, { n = q.target }),
						progress = q.progress,
						target = q.target,
						ready = q.progress >= q.target and not q.claimed,
						claimed = q.claimed,
					})
				end
			end
		end
	end
	return list
end

-- Ana HUD verisi.
function HudModel.build(data: CafeSave.Data, ctx: Context): { [string]: any }
	local e = IncomeTick.effects(data)
	local rate = IncomeTick.rate(data, ctx :: any, e)
	local xp = data.progression.xp
	local level = Progression.levelFor(xp)
	local low, high = Progression.xpForLevel(level), Progression.xpForLevel(level + 1)
	local ob = data.onboarding
	-- basamak vaat eden ilk garanti ("aynı kedi" garantileri metinsiz geçilir)
	local consumed = CafeSave.toMap(ob.consumed)
	local next = nil
	for _, g in Onboarding.GUARANTEES do
		if g.box > ob.boxes and not consumed[g.id] and (g.minTier or g.exactTier) then
			next = g
			break
		end
	end
	local guarantee = nil
	if next then
		local tierText = Strings.tier((next.minTier or next.exactTier) :: string)
		local left = next.box - ob.boxes
		guarantee = {
			id = next.id,
			boxesLeft = left,
			text = if left <= 1 then Strings.get("hud_next_guarantee_one", { tier = tierText }) else Strings.get("hud_next_guarantee", { tier = tierText, n = left }),
		}
	end
	local starter = nil
	local remaining = Passes.starterRemaining(data, ctx.now)
	if remaining > 0 and not (ctx.owned and ctx.owned.starter_paws) then
		starter = {
			secondsLeft = remaining,
			text = Strings.get("hud_starter_offer", { hours = remaining // 3600, minutes = (remaining % 3600) // 60 }),
		}
	end
	local spa = CafeSave.quarantineCount(data)
	local tier = data.cafe.tier
	local nextTier = if tier < CafeTier.MAX then CafeTier.get(tier + 1) else nil
	local canTier, tierReason = CafeTier.canUpgrade(data.cash, tier, data.progression.rebirths, #data.index)
	local score, bonus = Decor.bonus(data.cafe.layout :: any, data.cafe.counterLevel)
	-- sol menü rozeti: alınabilir bir yükseltme var mı (kilitli değil, para yetiyor)
	local upgradeReady = false
	for _, u in Progression.UPGRADES do
		local cost = Progression.upgradeCost(u.id, data.progression.upgrades[u.id] or 0)
		if cost and level >= Progression.upgradeMinLevel(u.id) and data.cash >= cost then
			upgradeReady = true
			break
		end
	end
	return {
		upgradeReady = upgradeReady,
		cash = data.cash,
		cashText = Strings.get("hud_cash", { amount = money(data.cash) }),
		diamonds = data.diamonds, -- S5.1
		-- S5.5 luck kombosu: Cash'in hemen altında küçük satır (kullanıcı kararı); seri 2+ değilse nil
		comboText = if ctx.session and ctx.session.combo and ctx.session.combo.count > 1
			then Strings.get("hud_combo", { n = ctx.session.combo.count, luck = math.floor(Hooks.comboLuck(ctx.session.combo.count) * 100 + 0.5) })
			else nil,
		diamondsText = Strings.get("hud_diamonds", { amount = data.diamonds }),
		rate = rate,
		rateText = Strings.get("hud_rate", { amount = money(rate) }),
		level = level,
		levelText = Strings.get("hud_level", { level = level }),
		xpFrac = if high > low then math.clamp((xp - low) / (high - low), 0, 1) else 0,
		boxes = boxes(data, ctx, e),
		nextGuarantee = guarantee,
		quests = questList(data),
		eventTimer = if ctx.event and ctx.event.endsAt then { id = ctx.event.id, secondsLeft = math.max(0, ctx.event.endsAt - ctx.now) } else nil,
		starterOffer = starter,
		spaCount = spa,
		spaText = if spa == 1 then Strings.get("cat_spa_napping_one") elseif spa > 1 then Strings.get("cat_spa_napping", { count = spa }) else nil,
		tier = {
			tier = tier,
			id = CafeTier.get(tier).id,
			name = Strings.get("cafe_tier_" .. CafeTier.get(tier).id),
			nextText = if nextTier then Strings.get("hud_tier_next", { name = Strings.get("cafe_tier_" .. nextTier.id), cost = money(nextTier.cost) }) else Strings.get("hud_tier_max"),
			canUpgrade = canTier,
			reason = tierReason,
		},
		decor = { score = score, bonus = bonus },
		daily = DailyReward.status(data.daily, ctx.now),
		tutorial = (function()
			local h = Tutorial.hint(data.tutorial :: any)
			return if h then { id = h.id, text = Strings.get(h.hint), target = h.target, index = h.index, total = h.total } else nil
		end)(),
		tip = (function()
			if Tutorial.hint(data.tutorial :: any) then
				return nil -- önce ilk oturum rehberi
			end
			local daily = DailyReward.status(data.daily, ctx.now)
			local t = FeatureTips.next(data, { canTier = canTier == true, dailyReady = daily ~= nil and daily.canClaim == true })
			return if t then { id = t.id, text = Strings.get(t.text), target = t.target } else nil
		end)(),
	}
end

-- Index sayfası: katalog sırası (basamak, sonra katalog); görülmeyen kedinin adı "???".
function HudModel.index(data: CafeSave.Data, page: number): { [string]: any }
	local seen = CafeSave.toMap(data.index)
	local size = HudModel.INDEX_PAGE_SIZE
	local all = CatCatalog.CATS
	local pages = math.max(1, math.ceil(#all / size))
	local p = math.clamp(math.floor(if type(page) == "number" and page == page then page else 1), 1, pages)
	local entries = {}
	for i = (p - 1) * size + 1, math.min(p * size, #all) do
		local cat = all[i]
		local known = seen[cat.id] == true
		table.insert(entries, { catId = cat.id, tier = cat.tier, seen = known, name = if known then Strings.catName(cat) else Strings.get("hud_unknown_cat") })
	end
	return { page = p, pages = pages, owned = #data.index, total = #all, entries = entries, tiers = IndexRewards.tierProgress(data) }
end

-- Depo listesi (kafedekiler dahil, inCafe bayrağıyla). sort: "value" | "tier" | "newest" | "name".
-- S5.5 görünen yakın hedefler (ilerleme çubukları): her biri { id, text, left, total? }. Sıra: en yakın önce.
function HudModel.goals(data: CafeSave.Data, ctx: Context): { any }
	local list = {}
	local ob = data.onboarding
	local g = Onboarding.nextGuarantee({ boxes = ob.boxes, consumed = CafeSave.toMap(ob.consumed), bestRank = ob.bestRank } :: any)
	if g then
		table.insert(list, { id = "guarantee", left = g.boxesLeft, text = Strings.get("goal_guarantee", { n = g.boxesLeft, tier = Strings.tier(g.minTier or g.exactTier or "Rare") }) })
	end
	if data.playSeconds < Onboarding.RHYTHM_UNTIL then
		local n = Onboarding.RHYTHM_EVERY - (ob.boxes % Onboarding.RHYTHM_EVERY)
		table.insert(list, { id = "rhythm", left = n, total = Onboarding.RHYTHM_EVERY, text = Strings.get("goal_rhythm", { n = n }) })
	end
	for _, rule in Boxes.PITY do
		local left = rule.hard - ((data.boxState :: any)[rule.counter] or 0)
		table.insert(list, { id = "pity_" .. rule.tier, left = left, total = rule.hard, text = Strings.get("goal_pity", { n = left, tier = Strings.tier(rule.tier) }) })
	end
	local pet = Pets.nextPet(data.pets)
	if pet then
		local odds = Pets.odds(pet.id) :: any
		local line = if odds.guaranteedBox then Strings.get("pet_odds_guaranteed", { n = odds.guaranteedBox }) else Strings.get("pet_odds", { n = Economy.format(odds.oneIn) })
		table.insert(list, { id = "next_pet", text = Strings.get("goal_next_pet", { pet = Strings.get("pet_" .. pet.id), odds = line }) })
	end
	for _, m in Onboarding.LUCKY_MOMENTS do
		if data.playSeconds < m.at and not table.find(ob.consumed, m.id) then
			local minutes = math.ceil((m.at - data.playSeconds) / 60)
			table.insert(list, { id = "lucky_moment", left = minutes, text = Strings.get("goal_lucky_moment", { minutes = minutes }) })
			break
		end
	end
	local nextHour = Events.nextStart("lucky_hour", ctx.now)
	if nextHour then
		local active = false
		for _, e in Events.activeAt(ctx.now) do
			active = active or e.id == "lucky_hour"
		end
		local minutes = math.ceil((nextHour - ctx.now) / 60)
		table.insert(list, { id = "lucky_hour", left = minutes, active = active, text = if active then Strings.get("goal_lucky_hour_now") else Strings.get("goal_lucky_hour", { minutes = minutes }) })
	end
	local combo = ctx.session and ctx.session.combo
	if combo and combo.count > 1 then
		table.insert(list, { id = "combo", left = combo.count, text = Strings.get("goal_combo", { n = combo.count, luck = math.floor(Hooks.comboLuck(combo.count) * 100 + 0.5) }) })
	end
	return list
end

-- S5.5 yarın önizlemesi (çıkışta ve günlük panelde "Tomorrow: …").
function HudModel.dailyPreview(data: CafeSave.Data, now: number): { day: number, diamonds: number?, boxes: { [string]: number }?, text: string }
	local status = DailyReward.status(data.daily :: any, now)
	local day = if status.canClaim then status.day else (status.day % DailyReward.CYCLE) + 1
	local reward = DailyReward.DAYS[day]
	return { day = day, diamonds = reward.diamonds, boxes = reward.boxes, text = Strings.get("daily_tomorrow", { day = day, diamonds = reward.diamonds or 0 }) }
end

-- S5.6 oynama süresi ödülü paneli: sıradaki basamak, kalan süre metni, hazır mı, AUTO açılışına kalan dakika.
function HudModel.playtime(data: CafeSave.Data, ctx: Context): { [string]: any }
	local session = ctx.session or {}
	local elapsed = if type(session.joinedAt) == "number" then math.max(0, ctx.now - session.joinedAt) else 0
	local autoUnlocked = table.find(data.claims, PlaytimeRewards.AUTO_CLAIM) ~= nil
	local claimed = PlaytimeRewards.claimedToday(data.playtime, ctx.now, session.playtimeClaimed)
	if autoUnlocked then
		-- AUTO açıkken son basamak (büyük hediye) oturumluk: yalnızca bu oturumda alındıysa alınmış sayılır
		for i, s in PlaytimeRewards.STEPS do
			if s.auto then
				claimed[i] = (session.playtimeClaimed or {})[i]
			end
		end
	end
	local st = PlaytimeRewards.status(elapsed, claimed)
	local left = st.secondsLeft
	local autoLeft = math.max(0, math.ceil((30 * 60 - elapsed) / 60))
	return {
		step = st.step,
		ready = st.ready,
		readyCount = st.readyCount,
		secondsLeft = left,
		text = if st.step == nil then nil
			elseif st.ready then Strings.get("playtime_ready")
			else Strings.get("playtime_next", { minutes = math.floor(left / 60), seconds = string.format("%02d", left % 60) }),
		autoUnlocked = autoUnlocked,
		autoText = if autoUnlocked then nil else Strings.get("playtime_auto", { minutes = autoLeft }),
	}
end

-- S5.4 pet envanteri: her pet için ad, nadirlik, etki, sahiplik, takılı mı ve üzerine gelince gösterilecek
-- şans metni ("1 in 600 per box" + "Drops after Mochi…"; ilk pet "Guaranteed on box 20").
function HudModel.pets(data: CafeSave.Data): { any }
	local list = {}
	for _, pet in Pets.PETS do
		local odds = Pets.odds(pet.id) :: any
		local lines = {}
		if odds.guaranteedBox then
			table.insert(lines, Strings.get("pet_odds_guaranteed", { n = odds.guaranteedBox }))
		else
			table.insert(lines, Strings.get("pet_odds", { n = Economy.format(odds.oneIn) }))
			table.insert(lines, Strings.get("pet_odds_after", { pet = Strings.get("pet_" .. odds.after) }))
		end
		table.insert(list, {
			id = pet.id,
			name = Strings.get("pet_" .. pet.id),
			rarity = pet.rarity,
			income = pet.income,
			luck = pet.luck,
			oneIn = odds.oneIn,
			owned = table.find(data.pets.owned, pet.id) ~= nil,
			equipped = data.pets.equipped == pet.id,
			oddsText = table.concat(lines, "\n"),
		})
	end
	for _, pet in Pets.PASS_PETS do -- S5.6 Starter Paws'a özel
		table.insert(list, {
			id = pet.id,
			name = Strings.get("pet_" .. pet.id),
			rarity = pet.rarity,
			income = pet.income,
			luck = pet.luck,
			pass = true,
			owned = table.find(data.pets.owned, pet.id) ~= nil,
			equipped = data.pets.equipped == pet.id,
			oddsText = Strings.get("pet_odds_pass"),
		})
	end
	return list
end

function HudModel.storage(data: CafeSave.Data, sort: string?): { any }
	local list = {}
	for _, cat in data.cats do
		local entry = CatCatalog.get(cat.catId)
		if entry then
			local value = Roster.value(cat)
			table.insert(list, {
				uid = cat.uid,
				catId = cat.catId,
				name = Strings.catName(entry),
				tier = entry.tier,
				fuseLevel = cat.fuseLevel,
				mutation = cat.mutation,
				size = cat.size,
				value = value,
				valueText = Strings.get("hud_rate", { amount = money(value) }),
				inCafe = cat.slot ~= nil,
				order = tonumber(string.sub(cat.uid, 2)) or 0,
			})
		end
	end
	local mode = if type(sort) == "string" and table.find(HudModel.STORAGE_SORTS, sort) then sort else "value"
	table.sort(list, function(a, b)
		if mode == "tier" and RANK[a.tier] ~= RANK[b.tier] then
			return RANK[a.tier] > RANK[b.tier]
		elseif mode == "newest" and a.order ~= b.order then
			return a.order > b.order
		elseif mode == "name" and a.name ~= b.name then
			return a.name < b.name
		elseif a.value ~= b.value then
			return a.value > b.value
		end
		return a.order < b.order
	end)
	return list
end

return HudModel
