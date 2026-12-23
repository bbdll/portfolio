--!strict
-- S3.1 Oyuncu eylemleri (çekirdek). Sunucu: istemci niyeti → oran sınırı → GameActions.apply →
-- kaydet/çoğalt. Bütün kurallar burada; sunucu ince yapıştırıcıdır.
-- apply(data, action, ctx) → (ok, reason?, events). data yerinde değişir; ok = false ise hiç değişmez
-- (her eylem önce doğrular, sonra yazar). Olaylar arayüz ve dopamin içindir; event.notable,
-- Onboarding.NOTABLE_EVENTS kimliğidir (Onboarding.isNotable ile sayılır).
-- Oturum durumu (sunucu belleği, kaydedilmez) ctx.session'da: cezbetme zamanları, sevme, müşteri
-- servisleri, bekleyen çevrimdışı kazanç, müşteri çizelgesi (CafeCustomers.Cafe).
-- Birleştirici modül (S3): kardeş saf modülleri require eder. Roblox API'si yok.

local Accessories = require("./Accessories")
local Achievements = require("./Achievements")
local Boxes = require("./Boxes")
local CafeCustomers = require("./CafeCustomers")
local CafeSave = require("./CafeSave")
local CafeTier = require("./CafeTier")
local CatCare = require("./CatCare")
local CatCatalog = require("./CatCatalog")
local DailyReward = require("./DailyReward")
local Diamonds = require("./Diamonds")
local Decor = require("./Decor")
local Economy = require("./Economy")
local Events = require("./Events")
local Hooks = require("./Hooks")
local Income = require("./Income")
local IncomeTick = require("./IncomeTick")
local Leaderboard = require("./Leaderboard")
local Onboarding = require("./Onboarding")
local Passes = require("./Passes")
local PlaytimeRewards = require("./PlaytimeRewards")
local PawTree = require("./PawTree")
local Pets = require("./Pets")
local Progression = require("./Progression")
local Quests = require("./Quests")
local Roster = require("./Roster")
local Tutorial = require("./Tutorial")
local FeatureTips = require("./FeatureTips")

local GameActions = {}

-- Eylem kimlikleri (altın liste: silinmez, yeniden adlandırılmaz, sadece sona eklenir).
GameActions.ACTIONS = {
	"login", "openBox", "buyUpgrade", "rebirth", "respec", "buyNode", "moveCat", "sellCat", "petCat",
	"serveCustomer", "claimTip", "claimQuest", "claimQuestBonus", "rerollQuest", "claimOffline",
	"buyDecor", "placeDecor", "removeDecor", "buyCafeTier", "useProduct", "claimGroupGift", "careCat", "claimDaily", "tutorialAck", "tutorialSkip",
	"sellCats", "setAutoSell", "moveDecor", "equipBest",
	"allocateNode", "refundNode", "resetTree", "buyAccessory", "equipAccessory", "unequipAccessory", -- S5
	"equipPet", "claimServerGift", "visitCafe", "setShowcase", -- S5.5
	"claimPlaytime", -- S5.6
	"setCafeTheme", -- Café Themes pass'i (Mac, 2026-09-29)
	"setDevice", -- oyun başı cihaz seçimi: telefon / bilgisayar (Mac, 2026-09-29)
	"tipSeen", "hideTips", -- özellik ipuçları (Mac, 2026-09-30)
}
-- Red nedenleri (altın liste).
GameActions.REASONS = {
	"unknown_action", "bad_action", "unknown_box", "locked", "cooldown", "not_enough_cash", "storage_full",
	"not_ready", "max_level", "unknown_upgrade", "cannot_learn", "not_found", "already_in_cafe",
	"already_in_storage", "cafe_full", "last_cat", "no_cafe", "no_customer", "already_served", "no_tip",
	"already_tipped", "nothing", "locked_tier", "locked_rebirth", "max_count", "not_owned", "bounds",
	"reserved", "overlap", "wall", "front_blocked", "blocks_path", "max_tier", "locked_index",
	"not_in_group", "already_claimed", "no_request", "already_done",
	"not_adjacent", "not_enough_diamonds", "disconnected", "wrong_slot", -- S5
	"not_reached", "max_visits",
}

GameActions.EPS = 1e-6
GameActions.SATISFACTION_WINDOW = 200 -- memnuniyet ortalaması son ~200 müşteri (kayan ortalama)

export type Session = {
	opens: { number }, -- son kutu açılış zamanları (cezbetme / kutu yeri)
	petted: { [string]: number }, -- uid → sevme zamanı (başkası sevdiyse de; IncomeTick)
	served: { [string]: number }, -- ziyaret kimliği → servis zamanı
	tipped: { [string]: boolean },
	cared: { [string]: boolean }?, -- "uid:pencere" → bakım yapıldı (S2.3)
	offlinePending: number?,
	cafe: CafeCustomers.Cafe?, -- müşteri çizelgesi (sunucu kurar: tohum, oturum başlangıcı, koltuklar)
	combo: Hooks.Combo?, -- S5.5 kutu serisi
	joinedAt: number?, -- S5.6 oturum başlangıcı (sunucu)
	playtimeClaimed: { [number]: boolean }?, -- S5.6 bu oturumda alınan basamaklar
}
export type PassEffects = { pet: string?, luck: number?, incomeBonus: number?, incomeMult: number?, lureBonus: number?, storage: number?, tipMult: number?, autoBox: boolean?, themes: boolean? } -- Passes.effects
export type Context = {
	now: number,
	random: () -> number,
	session: Session,
	userId: number?,
	passes: PassEffects?,
	inGroup: boolean?, -- claimGroupGift: sunucu IsInGroup ile doğrular
	event: { luck: number?, incomeMult: number? }?,
	friends: number?,
	decorBonus: number?,
	star: number?, -- kafe yıldızı (görev profili, müşteri)
	serverBoxes: number?, -- S5.5 sunucu hedefi: bu saat sunucuda açılan toplam kutu (sunucu sayar)
	visitedUserId: number?, -- S5.5 visitCafe: sunucu arkadaşlığı ve ziyareti doğrular
	claimUnique: (() -> boolean)?, -- sunucu küresel Unique talebi (başarısızsa yeniden zar)
	target: { data: CafeSave.Data, session: Session }?, -- petCat: başkasının kafesi
}
export type Event = { [string]: any }

function GameActions.newSession(): Session
	return { opens = {}, petted = {}, served = {}, tipped = {}, cared = {} }
end

local COZY_PLUS = { cozy = true, fancy = true, royal = true, cosmic = true }
local RANK: { [string]: number } = {}
for i, tier in CatCatalog.TIERS do
	RANK[tier.id] = i
end

-- Yardımcılar -------------------------------------------------------------------------------------

local function effects(data: CafeSave.Data): Progression.Effects
	return IncomeTick.effects(data)
end

local function upgradeLevel(data: CafeSave.Data, id: string): number
	return data.progression.upgrades[id] or 0
end

local function slotsOf(data: CafeSave.Data, e: Progression.Effects): number
	return Progression.catSlots(upgradeLevel(data, "cat_slots"), e)
end

local function capacityOf(data: CafeSave.Data, e: Progression.Effects, ctx: Context): number
	local extra = if ctx.passes and type(ctx.passes.storage) == "number" then math.max(0, ctx.passes.storage) else 0
	return math.min(Progression.storageSlots(upgradeLevel(data, "storage"), e) + extra, CafeSave.STORAGE_HARD_CAP)
end

-- Cezbetme süresi (Fast Paws −0.3 sn; en hızlı sınırı aynı: Boxes.LURE_FASTEST) ve kutu yeri.
function GameActions.lure(data: CafeSave.Data, ctx: Context, e: Progression.Effects?): (number, number)
	local fx = e or effects(data)
	local time = Boxes.lureTime(upgradeLevel(data, "lure_speed"), fx.lureNodes, fx.zoomies)
	local bonus = if ctx.passes and type(ctx.passes.lureBonus) == "number" then math.clamp(ctx.passes.lureBonus, 0, Passes.MAX_LURE_BONUS) else 0
	if bonus > 0 then
		time = math.max(time - bonus, math.min(time, Boxes.LURE_FASTEST))
	end
	return time, Boxes.spots(Progression.boxSpotLevel(upgradeLevel(data, "box_spots"), fx))
end

-- Kafedeki kedilerin aksesuarlarından luck ve bahşiş (S5.3; tavanlı).
local function accessoryBonuses(data: CafeSave.Data): (number, number)
	if next(data.accessories.worn) == nil then
		return 0, 0
	end
	local cafe = {}
	for _, cat in data.cats do
		if cat.slot ~= nil then
			cafe[cat.uid] = true
		end
	end
	return Accessories.cafeBonuses(data.accessories :: any, cafe)
end

-- S5.5 sunucu duyurusu: eşik ve üstü nadirlikte olay (sunucu herkese yayınlar: "X found a Divine cat!").
local function announce(events: { Event }, what: string, id: string, tier: string)
	local threshold = if what == "pet" then Hooks.ANNOUNCE_PET_TIER else Hooks.ANNOUNCE_CAT_TIER
	if (RANK[tier] or 0) >= RANK[threshold] then
		table.insert(events, { kind = "announce", what = what, id = id, tier = tier })
	end
end

local function level(data: CafeSave.Data): number
	return Progression.levelFor(data.progression.xp)
end

local function addCash(data: CafeSave.Data, amount: number)
	if amount > 0 then
		data.cash = Economy.add(data.cash, amount) or data.cash
	end
end

-- Otomatik satış süpürmesi: depodaki (kafede olmayan), seçili nadirlikteki, mutasyonsuz ve birleştirilmemiş kediler
-- satılır; vitrin kedileri ve son kedi korunur. Açılıştaki satışı tamamlar: yeni kedi kafeye girince depoya inen
-- zayıf kedi ve ayar açılmadan önce biriken depo da temizlenir (kullanıcı 2026-09-30: "auto sell çalışmıyor").
local function sweepAutoSell(data: CafeSave.Data, events: { any }): number
	local tiers = data.settings.autoSell
	if type(tiers) ~= "table" or #tiers == 0 then
		return 0
	end
	local showcase = if type(data.social) == "table" and type(data.social.showcase) == "table" then data.social.showcase else {}
	local total, count = 0, 0
	local i = 1
	while i <= #data.cats do
		local cat = data.cats[i]
		local def = CatCatalog.get(cat.catId)
		if #data.cats > 1 and cat.slot == nil and def and table.find(tiers, def.tier)
			and (cat.mutation == nil or cat.mutation == "none") and (cat.fuseLevel or 1) <= 1
			and not table.find(showcase, cat.uid) then
			total += math.max(1, math.floor(Roster.value(cat) * Roster.SELL_SECONDS))
			count += 1
			table.remove(data.cats, i)
		else
			i += 1
		end
	end
	if count > 0 then
		addCash(data, total)
		table.insert(events, { kind = "auto_sold", count = count, price = total })
	end
	return count
end

-- Elmas (S5.1): tam sayı, olay diamonds_changed { diamonds, delta, source }.
local function addDiamonds(data: CafeSave.Data, delta: number, source: string, events: { Event })
	if delta == 0 then
		return
	end
	local before = data.diamonds
	data.diamonds = Diamonds.add(before, delta)
	if data.diamonds ~= before then
		table.insert(events, { kind = "diamonds_changed", diamonds = data.diamonds, delta = data.diamonds - before, source = source })
	end
end

local function addTreats(data: CafeSave.Data, amount: number)
	data.boxState.starTreats = math.min(data.boxState.starTreats + math.max(0, math.floor(amount)), Boxes.MAX_STAR_TREATS)
end

local function addXp(data: CafeSave.Data, amount: number, events: { Event })
	local before = level(data)
	data.progression.xp = math.min(data.progression.xp + amount, CafeSave.MAX_INT)
	local after = level(data)
	if after > before then
		for n = before + 1, after do
			table.insert(events, { kind = "level_up", notable = "level_up", level = n })
		end
		local treats = Progression.levelUpStarTreats(before, after)
		if treats > 0 then
			addTreats(data, treats)
		end
		addDiamonds(data, Diamonds.forLevels(before, after), "level", events) -- S5.4 seviye hediyesi
	end
end

-- Ödüller (hiçbiri Cash değil): mama → buffs, Star Treat → kutu durumu, dekor → olay (S2.2 depoya alır).
local function grant(data: CafeSave.Data, rewards: { string }, now: number, events: { Event })
	for _, id in rewards do
		local reward = Quests.reward(id)
		if reward then
			if reward.kind == "food" then
				data.buffs = Quests.applyBuff(data.buffs, id, now) :: any
			elseif reward.kind == "star_treats" then
				addTreats(data, reward.amount or 0)
			elseif reward.kind == "decor" then
				-- katalog sırasıyla kilidi açık ve tavanı dolmamış ilk parça depoya
				local cafe = data.cafe
				for _, item in Decor.ITEMS do
					if item.id ~= Decor.COUNTER_ID and Decor.canBuy(item.id, cafe.layout, cafe.stored, cafe.tier, data.progression.rebirths, cafe.counterLevel) then
						table.insert(cafe.stored, item.id)
						table.insert(events, { kind = "decor_gift", item = item.id })
						break
					end
				end
			end
			table.insert(events, { kind = "reward", id = id })
		end
	end
end

local function questEvent(data: CafeSave.Data, eventId: string, amount: number?, detail: any?, events: { Event })
	IncomeTick.questEvent(data, eventId, amount, detail, events)
end

local function checkAchievements(data: CafeSave.Data, now: number, events: { Event })
	local unlocked = CafeSave.toMap(data.achievements)
	local found = Achievements.check(Achievements.stats(data), unlocked)
	if #found == 0 then
		return
	end
	for _, a in found do
		unlocked[a.id] = true
		table.insert(events, { kind = "badge", notable = "badge", id = a.id, robloxBadge = a.badge == true })
		addXp(data, Progression.XP.achievement, events)
		if a.reward then
			grant(data, a.reward, now, events)
		end
	end
	data.achievements = CafeSave.toList(unlocked)
end

local function onboardingState(data: CafeSave.Data): Onboarding.State
	local ob = data.onboarding
	return { boxes = ob.boxes, consumed = CafeSave.toMap(ob.consumed), firstCatId = ob.firstCatId, firstTier = ob.firstTier, bestRank = ob.bestRank }
end

local function saveOnboarding(data: CafeSave.Data, state: Onboarding.State)
	data.onboarding = {
		boxes = state.boxes,
		consumed = CafeSave.toList(state.consumed),
		firstCatId = state.firstCatId,
		firstTier = state.firstTier,
		bestRank = state.bestRank,
	}
end

-- Kutu yeri/kapasite değişiminden sonra: taşanlar askıya, askıdakiler geri, boş yuvalar dolar.
local function refit(data: CafeSave.Data, ctx: Context, events: { Event })
	local e = effects(data)
	local out, back = Roster.fit(data, slotsOf(data, e), capacityOf(data, e, ctx), ctx.now, data.settings.autoPlace)
	if out > 0 or back > 0 then
		table.insert(events, { kind = "spa_changed", napping = #data.quarantine, out = out, back = back })
	end
end

-- Eylemler ----------------------------------------------------------------------------------------

type Handler = (data: CafeSave.Data, action: any, ctx: Context, events: { Event }) -> string?
local handlers: { [string]: Handler } = {}

-- Giriş: görev setleri (gün/hafta), giriş zinciri ödülü, bekleyen çevrimdışı kazanç.
handlers.login = function(data, _action, ctx, events)
	local now = ctx.now
	local today = Quests.dayNumber(now)
	local profile: Quests.Profile = {
		star = ctx.star or 1,
		cozyUnlocked = COZY_PLUS[data.boxState.lastBox or ""] == true,
		catCount = #data.cats,
		sawEpic = data.onboarding.bestRank >= RANK.Epic,
	}
	local userId = ctx.userId or 0
	-- S5.2: eski seviye ağacı düğümleri elmas olarak iade (puan başına 1)
	local kept, refund = PawTree.migrateLegacy(data.progression.nodes)
	if refund > 0 then
		data.progression.nodes = kept
		addDiamonds(data, refund, "legacy", events)
		refit(data, ctx, events)
	end
	local cafe = data.cafe
	if data.onboarding.boxes == 0 and #cafe.layout == 0 and #cafe.stored == 0 and cafe.counterLevel == 0 then
		cafe.layout = CafeSave.copy(Decor.DEFAULT_LAYOUT) -- başlangıç kafesi (bedava)
	end
	if not data.quests.starter then
		data.quests.starter = Quests.generateStarter()
	end
	if not data.quests.daily or data.quests.daily.period ~= today then
		data.quests.daily = Quests.generateDaily(userId, today, profile)
	end
	local week = Quests.weekNumber(now)
	if not data.quests.weekly or data.quests.weekly.period ~= week then
		data.quests.weekly = Quests.generateWeekly(userId, week, profile)
	end
	-- giriş ödülü artık DailyReward (claimDaily); burada yalnızca hatırlatma olayı
	local daily = DailyReward.status(data.daily, now)
	if daily.canClaim then
		table.insert(events, { kind = "daily_ready", day = daily.day, streak = daily.streak, grace = daily.grace, reset = daily.reset })
	end
	local offline = if data.lastSeen < now then IncomeTick.offline(data, now, ctx :: any) else 0
	ctx.session.offlinePending = if offline > 0 then offline else nil
	-- S5.5 çevrimdışı sürpriz: "sen yokken nadir bir müşteri hediye bıraktı"
	local surprise = if data.onboarding.boxes > 0 then Hooks.offlineSurprise(now - data.lastSeen, ctx.random()) else nil
	if surprise then
		for boxId, count in surprise.boxes or {} do
			data.giftBoxes[boxId] = (data.giftBoxes[boxId] or 0) + count
		end
		addDiamonds(data, surprise.diamonds or 0, "surprise", events)
		table.insert(events, { kind = "offline_surprise", boxes = surprise.boxes, diamonds = surprise.diamonds })
	end
	data.lastSeen = now
	if offline > 0 then
		table.insert(events, { kind = "offline_ready", amount = offline })
	end
	return nil
end

handlers.openBox = function(data, action, ctx, events)
	local id = action.box
	local box = if type(id) == "string" then Boxes.box(id) else nil
	if not box then
		return "unknown_box"
	end
	local now = ctx.now
	local e = effects(data)
	local session = ctx.session
	local price = 0
	local free = false
	if box.wish then
		if not Boxes.canOpenWish(data.boxState :: any, now) then
			return "not_ready"
		end
	else
		if box.minRebirth and data.progression.rebirths < box.minRebirth then
			return "locked"
		end
		free = (data.onboarding.boxes == 0 and id == "basic") -- ücretsiz başlangıç kutusu
			or (data.giftBoxes[id] or 0) > 0 -- hediye kutusu (grup ödülü): bedava, cezbetme yok
		if not free then
			price = Boxes.price(id) :: number
			local lure, spots = GameActions.lure(data, ctx, e)
			local recent = 0
			for _, t in session.opens do
				if t > now - lure + GameActions.EPS then
					recent += 1
				end
			end
			if recent >= spots then
				return "cooldown"
			end
			if data.cash < price then
				return "not_enough_cash"
			end
		end
	end
	local slots, capacity = slotsOf(data, e), capacityOf(data, e, ctx)
	if not Roster.hasRoom(data, slots, capacity) then
		return "storage_full"
	end

	-- yazma
	local cashBefore = data.cash
	if price > 0 then
		data.cash = Economy.spend(data.cash, price) :: number
	end
	local gift = free and data.onboarding.boxes > 0
	if gift then
		data.giftBoxes[id] -= 1
		if data.giftBoxes[id] <= 0 then
			data.giftBoxes[id] = nil
		end
	end
	if not box.wish and not free then
		table.insert(session.opens, now)
		while #session.opens > Boxes.MAX_SPOTS do
			table.remove(session.opens, 1)
		end
	end
	local combo = Hooks.comboAfter(session.combo, now, (GameActions.lure(data, ctx, e)))
	session.combo = combo
	local ob = onboardingState(data)
	local options = Onboarding.boxOptions(ob)
	local lucky: string? = nil
	if not options.minTier and not options.exactTier then -- Wish de (sayaç her kutuda artar)
		lucky = Onboarding.luckyMoment(ob.consumed, data.playSeconds) -- S5.4 Şanslı Pati anı
		if lucky then
			options.minTier, options.guarantee = Onboarding.LUCKY_TIER, lucky
		else
			local rhythm = Onboarding.rhythmTier(data.onboarding.boxes, data.playSeconds) -- S5.4 ritim
			if rhythm then
				options.minTier, options.guarantee = rhythm, "rhythm"
			end
		end
	end
	local rb = Progression.rebirthBonuses(data.progression.rebirths)
	local input: Boxes.LuckInput = {
		beginner = Onboarding.beginnerLuck(data.playSeconds),
		skill = e.luckSkill + accessoryBonuses(data) + (if Pets.active(data) then (Pets.active(data) :: Pets.Pet).luck else 0), -- S5.4 pet
		rebirth = rb.luck,
		luckyEvery = e.luckyEvery,
		food = Quests.foodLuck(data.buffs :: any, now),
		event = (if ctx.event and ctx.event.luck then ctx.event.luck else 0) + Hooks.comboLuck(combo.count), -- S5.5 kombo
		pass = if ctx.passes then ctx.passes.luck else nil,
	}
	local oldState = data.boxState :: any
	local result, nextState = Boxes.open(id, input, oldState, CatCatalog.TIERS, ctx.random, e.mutationSource, now, options :: any)
	if result.needsClaim and not (ctx.claimUnique and ctx.claimUnique()) then
		result, nextState = Boxes.rerollWithoutUnique(id, input, oldState, CatCatalog.TIERS, ctx.random, e.mutationSource, now, options :: any)
	end
	data.boxState = nextState :: any
	local newCat = Roster.catFromResult(result, ctx.random, e.sizeBoost, options.forceCatId)
	local bestBefore = data.onboarding.bestRank
	local obAfter = Onboarding.afterOpen(ob, result.tier, newCat.catId)
	if lucky then
		obAfter.consumed[lucky] = true
	end
	saveOnboarding(data, obAfter)
	-- S5.4 pet düşmesi (Wish dışı; sıra sabit, ilki FIRST_BOX. kutuda garanti; oyuncu equipPet ile takar)
	if not box.wish then
		local pet = Pets.rollDrop(data.pets, data.onboarding.boxes, ctx.random())
		if pet then
			local owned = data.pets.owned
			table.insert(owned, pet.id)
			table.sort(owned)
			-- otomatik takılmaz (kullanıcı: "kendileri taksınlar"); arayüz "Equip!" düğmesiyle kutlar
			table.insert(events, { kind = "pet_found", notable = "new_species", id = pet.id, rarity = pet.rarity, hype = 3 })
			announce(events, "pet", pet.id, pet.rarity)
		end
		local season = Hooks.seasonAt(now, #Pets.SEASONAL)
		local seasonal = Pets.rollSeasonal(data.pets, season, ctx.random(), Hooks.SEASON_ONE_IN) -- S5.5
		if seasonal then
			table.insert(data.pets.owned, seasonal.id)
			table.sort(data.pets.owned)
			table.insert(events, { kind = "pet_found", notable = "new_species", id = seasonal.id, rarity = seasonal.rarity, seasonal = true, hype = 3 })
			announce(events, "pet", seasonal.id, seasonal.rarity)
		end
	end
	data.stats.boxesOpened += 1
	if box.wish then
		data.stats.wishes += 1
	end

	addXp(data, Progression.XP.box, events)
	questEvent(data, "box_opened", 1, id, events)
	questEvent(data, "tier_obtained", 1, result.tier, events)
	if box.wish then
		questEvent(data, "wish_opened", 1, nil, events)
	end
	-- otomatik satış (oyuncu seçer): türü zaten Index'te olan, mutasyonsuz ve seçili nadirlikteki kedi
	-- saklanmadan satılır (Mythic+ asla; CafeSave.AUTO_SELL_TIERS)
	local autoSell = data.settings.autoSell or {}
	if table.find(autoSell, result.tier) and newCat.mutation == "none" and table.find(data.index, newCat.catId) then
		local sold: CafeSave.Cat = {
			uid = "",
			catId = newCat.catId,
			size = math.floor(newCat.size * 100 + 0.5) / 100,
			mutation = newCat.mutation,
			fuseLevel = 1,
			friendshipXp = 0,
			slot = nil,
		}
		local soldFor = math.max(1, math.floor(Roster.value(sold) * Roster.SELL_SECONDS))
		addCash(data, soldFor)
		table.insert(events, {
			kind = "box_opened",
			box = id,
			result = result,
			cat = sold,
			placed = "sold",
			autoSold = true,
			soldFor = soldFor,
			fused = {},
			newSpecies = false,
			guarantee = options.guarantee,
			lucky = not box.wish and data.boxState.opened % math.max(2, e.luckyEvery) == 0,
		})
		checkAchievements(data, now, events)
		table.insert(events, { kind = "cash_changed", cash = data.cash, delta = data.cash - cashBefore })
		return nil
	end
	local _, added = Roster.add(data, newCat, {
		slots = slots,
		capacity = capacity,
		now = now,
		random = ctx.random,
		fuseBonusChance = e.fuseBonusChance,
		autoPlace = data.settings.autoPlace,
	})
	table.insert(events, {
		kind = "box_opened",
		box = id,
		result = result,
		cat = added.cat,
		placed = added.placed,
		fused = added.fused,
		newSpecies = added.newSpecies,
		guarantee = options.guarantee,
		combo = combo.count, -- S5.5 seri sayacı (arayüz: "x12 COMBO")
		-- S5.4 kutlama düzeyi (arayüz: 0 sade, 1 parıltı, 2 büyük kutlama, 3 ekran dolusu "LUCKY!"):
		-- Legendary+ ya da Şanslı Pati anı 3, nadirlik rekoru ya da Epic 2, yeni tür ya da Rare 1.
		hype = if RANK[result.tier] >= RANK.Legendary or (options.guarantee and string.sub(options.guarantee, 1, 6) == "lucky_") then 3
			elseif data.onboarding.bestRank > bestBefore or RANK[result.tier] >= RANK.Epic then 2
			elseif added.newSpecies or RANK[result.tier] >= RANK.Rare then 1
			else 0,
		lucky = not box.wish and data.boxState.opened % math.max(2, e.luckyEvery) == 0,
	})
	if added.newSpecies then
		table.insert(events, { kind = "new_species", notable = "new_species", catId = newCat.catId })
		addDiamonds(data, Diamonds.forSpecies(result.tier), "species", events)
		addDiamonds(data, Diamonds.forIndex(#data.index - 1, #data.index), "index", events)
		addXp(data, Progression.XP.new_species, events)
		questEvent(data, "new_species", 1, nil, events)
	end
	if data.onboarding.bestRank > bestBefore then
		table.insert(events, { kind = "rarity_record", notable = "rarity_record", tier = result.tier })
	end
	announce(events, "cat", newCat.catId, result.tier) -- S5.5 sunucu duyurusu (Mythic+)
	for _, f in added.fused do
		data.stats.fuses += 1
		data.stats.maxFuseLevel = math.max(data.stats.maxFuseLevel, f.level)
		table.insert(events, { kind = "fused", notable = "first_fuse", uid = f.uid, level = f.level })
		addXp(data, Progression.XP.fuse, events)
		questEvent(data, "cat_fused", 1, nil, events)
	end
	sweepAutoSell(data, events) -- yeni kedi kafeye girip depoya inen kedi de satılsın
	checkAchievements(data, now, events)
	if data.cash ~= cashBefore then
		table.insert(events, { kind = "cash_changed", cash = data.cash, delta = data.cash - cashBefore })
	end
	return nil
end

handlers.buyUpgrade = function(data, action, ctx, events)
	local id = action.id
	if type(id) ~= "string" or Progression.upgradeCost(id, 0) == nil then
		return "unknown_upgrade"
	end
	local current = upgradeLevel(data, id)
	local cost = Progression.upgradeCost(id, current)
	if not cost then
		return "max_level"
	end
	if level(data) < Progression.upgradeMinLevel(id) then
		return "locked"
	end
	local after = Economy.spend(data.cash, cost)
	if not after then
		return "not_enough_cash"
	end
	data.cash = after
	data.progression.upgrades[id] = current + 1
	table.insert(events, { kind = "upgrade_bought", notable = "first_upgrade", id = id, level = current + 1, cost = cost })
	table.insert(events, { kind = "cash_changed", cash = data.cash, delta = -cost })
	questEvent(data, "upgrade_bought", 1, id, events)
	if id == "cat_slots" or id == "storage" then
		refit(data, ctx, events)
	end
	return nil
end

-- Rebirth: Cash ve Cash yükseltmeleri sıfırlanır; kediler, Index, yetenekler, seviye, dekor kalır.
-- Küçülen yuva/depoya sığmayan kediler askıya (silinmez), yükseltmeler geri gelince döner.
handlers.rebirth = function(data, _action, ctx, events)
	local state = Progression.rebirth({ cash = data.cash, rebirths = data.progression.rebirths, upgrades = data.progression.upgrades })
	if not state then
		return "not_enough_cash"
	end
	local before = data.cash
	data.cash = 0
	data.carry = 0
	data.progression.rebirths = state.rebirths
	data.progression.upgrades = {}
	ctx.session.opens = {}
	table.insert(events, { kind = "rebirth", count = state.rebirths, unlocks = Progression.unlocks(state.rebirths) })
	addDiamonds(data, Diamonds.forRebirth(state.rebirths), "rebirth", events)
	table.insert(events, { kind = "cash_changed", cash = 0, delta = -before })
	refit(data, ctx, events)
	checkAchievements(data, ctx.now, events)
	return nil
end

-- Depo taşmadan bu düğüm kümesine geçilebilir mi (DENETIM S2.1: sığmayan kedi olursa reddedilir).
local function fitsWith(data: CafeSave.Data, ctx: Context, nodes: { [string]: boolean }): boolean
	local after = PawTree.effects(nodes)
	local slots, capacity = slotsOf(data, after), capacityOf(data, after, ctx)
	local stored = 0
	for _, cat in data.cats do
		if cat.slot == nil or cat.slot > slots then
			stored += 1
		end
	end
	return stored <= capacity
end

-- Pati Ağacı toplu sıfırlama (S5.2): elmaslar geri gelir; bedel 10 dk'lık gelir (ilki bedava).
handlers.resetTree = function(data, _action, ctx, events)
	local nodes = CafeSave.toMap(data.progression.nodes)
	local refund = PawTree.spent(nodes)
	if refund == 0 then
		return "nothing"
	end
	local cost = Progression.respecCost(IncomeTick.rate(data, ctx :: any), data.progression.respecs)
	if cost > data.cash then
		return "not_enough_cash"
	end
	if not fitsWith(data, ctx, {}) then
		return "storage_full"
	end
	if cost > 0 then
		data.cash = Economy.spend(data.cash, cost) :: number
		table.insert(events, { kind = "cash_changed", cash = data.cash, delta = -cost })
	end
	data.progression.nodes = {}
	data.progression.respecs += 1
	addDiamonds(data, refund, "refund", events)
	table.insert(events, { kind = "tree_reset", cost = cost, refund = refund })
	refit(data, ctx, events)
	return nil
end
-- Eski "respec" eylemi artık Pati Ağacı sıfırlaması (eski ağaç öğrenilemez).
handlers.respec = handlers.resetTree

-- Eski seviye ağacı (Progression.SKILLS) artık öğrenilemez (S5.2).
handlers.buyNode = function(_data, _action, _ctx, _events)
	return "cannot_learn"
end

-- Pati Ağacı düğümü (S5.2): alınmış bir komşu + seviye kapısı + elmas.
handlers.allocateNode = function(data, action, ctx, events)
	local id = action.id
	if type(id) ~= "string" or not PawTree.node(id) then
		return "not_found"
	end
	local nodes = CafeSave.toMap(data.progression.nodes)
	local ok, why = PawTree.canAllocate(nodes, id, data.diamonds, level(data))
	if not ok then
		return if why == "owned" then "already_done"
			elseif why == "not_adjacent" then "not_adjacent"
			elseif why == "locked" then "locked"
			elseif why == "not_enough_diamonds" then "not_enough_diamonds"
			else "not_found"
	end
	local node = PawTree.node(id) :: PawTree.Node
	local price = PawTree.costFor(nodes, id)
	nodes[id] = true
	data.progression.nodes = CafeSave.toList(nodes) -- yeni liste (IncomeTick önbelleği)
	addDiamonds(data, -price, "spend", events)
	table.insert(events, { kind = "node_allocated", id = id, nodeKind = node.kind })
	refit(data, ctx, events)
	return nil
end

-- Tek düğüm iadesi (S5.2, PoE2 gibi): ağaç kopmuyorsa; elmas geri, bedel Cash (gelirle ölçekli).
handlers.refundNode = function(data, action, ctx, events)
	local id = action.id
	local node = PawTree.node(id)
	if not node or node.kind == "start" then
		return "not_found"
	end
	local nodes = CafeSave.toMap(data.progression.nodes)
	if not nodes[id] then
		return "not_owned"
	end
	if not PawTree.canRefund(nodes, id) then
		return "disconnected"
	end
	local cost = PawTree.refundCost(IncomeTick.rate(data, ctx :: any), id)
	if cost > data.cash then
		return "not_enough_cash"
	end
	local back = PawTree.costFor(nodes, id) -- bu düğümün son alınmış olsaydı ödenecek fiyatı
	nodes[id] = nil
	if not fitsWith(data, ctx, nodes) then
		return "storage_full"
	end
	if cost > 0 then
		data.cash = Economy.spend(data.cash, cost) :: number
		table.insert(events, { kind = "cash_changed", cash = data.cash, delta = -cost })
	end
	data.progression.nodes = CafeSave.toList(nodes)
	addDiamonds(data, back, "refund", events)
	table.insert(events, { kind = "node_refunded", id = id, cost = cost })
	refit(data, ctx, events)
	return nil
end

-- Aksesuarlar (S5.3): yalnızca elmasla.
handlers.buyAccessory = function(data, action, _ctx, events)
	local cost = Accessories.cost(action.id)
	if not cost then
		return "not_found"
	end
	local owned = data.accessories.owned
	if (owned[action.id] or 0) >= Accessories.MAX_OWNED then
		return "max_count"
	end
	if data.diamonds < cost then
		return "not_enough_diamonds"
	end
	owned[action.id] = (owned[action.id] or 0) + 1
	addDiamonds(data, -cost, "spend", events)
	table.insert(events, { kind = "accessory_bought", id = action.id, count = owned[action.id] })
	return nil
end

local function findCat(data: CafeSave.Data, uid: any): CafeSave.Cat?
	for _, cat in data.cats do
		if cat.uid == uid then
			return cat
		end
	end
	return nil
end

-- Giydir: yuvadaki eski aksesuar envantere döner; başka kedideyse oradan alınır (taşınır).
handlers.equipAccessory = function(data, action, _ctx, events)
	local item = Accessories.item(action.id)
	if not item then
		return "not_found"
	end
	if action.slot ~= item.slot then
		return "wrong_slot"
	end
	if not findCat(data, action.uid) then
		return "not_found"
	end
	local save = data.accessories
	if (save.owned[item.id] or 0) <= 0 then
		return "not_owned"
	end
	local slots = save.worn[action.uid]
	if slots and slots[item.slot] == item.id then
		return "already_done"
	end
	if Accessories.available(save :: any, item.id) <= 0 then
		-- hepsi giyiliyor: başka bir kediden taşı (deterministik: en küçük uid)
		local from: string? = nil
		for uid, worn in save.worn do
			if worn[item.slot] == item.id and uid ~= action.uid and (from == nil or uid < from) then
				from = uid
			end
		end
		if not from then
			return "not_owned"
		end
		save.worn[from][item.slot] = nil
		if next(save.worn[from]) == nil then
			save.worn[from] = nil
		end
	end
	slots = save.worn[action.uid] or {}
	slots[item.slot] = item.id
	save.worn[action.uid] = slots
	table.insert(events, { kind = "accessory_equipped", id = item.id, uid = action.uid, slot = item.slot })
	return nil
end

handlers.equipPet = function(data, action, _ctx, events)
	if not Pets.get(action.id) or not table.find(data.pets.owned, action.id) then
		return "not_owned"
	end
	if data.pets.equipped == action.id then
		return "already_done"
	end
	data.pets.equipped = action.id
	table.insert(events, { kind = "pet_equipped", id = action.id })
	return nil
end

-- S5.5 sunucu hedefi: ctx.serverBoxes (bu saat sunucudaki toplam kutu) eşiği geçtiyse, saat başına bir kez.
handlers.claimServerGift = function(data, action, ctx, events)
	local goal = Hooks.SERVER_GOALS[action.tier]
	if not goal then
		return "not_found"
	end
	if (ctx.serverBoxes or 0) < goal.boxes then
		return "not_reached"
	end
	local hour = math.floor(ctx.now / 3600)
	local social = data.social
	if social.goalHour ~= hour then
		social.goalHour, social.goalTiers = hour, {}
	end
	if table.find(social.goalTiers, action.tier) then
		return "already_claimed"
	end
	table.insert(social.goalTiers, action.tier)
	for boxId, count in goal.gift do
		data.giftBoxes[boxId] = (data.giftBoxes[boxId] or 0) + count
	end
	addDiamonds(data, goal.diamonds or 0, "server", events)
	table.insert(events, { kind = "server_gift", tier = action.tier, boxes = goal.gift, diamonds = goal.diamonds })
	return nil
end

-- S5.5 kafe ziyareti (sunucu çağırır; arkadaşlık ve ziyaret ctx.visitedUserId ile doğrulanmış): günde 5 hediye.
handlers.visitCafe = function(data, action, ctx, events)
	local friend = ctx.visitedUserId
	if type(friend) ~= "number" or friend ~= action.userId then
		return "bad_action"
	end
	local social = data.social
	local today = math.floor(ctx.now / 86400)
	if social.visitDay ~= today then
		social.visitDay, social.visited = today, {}
	end
	if table.find(social.visited, friend) then
		return "already_claimed"
	end
	if #social.visited >= Hooks.VISITS_PER_DAY then
		return "max_visits"
	end
	table.insert(social.visited, friend)
	for boxId, count in Hooks.VISIT_GIFT do
		data.giftBoxes[boxId] = (data.giftBoxes[boxId] or 0) + count
	end
	table.insert(events, { kind = "visit_gift", userId = friend, boxes = Hooks.VISIT_GIFT })
	return nil
end

-- S5.5 vitrin: ziyaretçilere öne çıkan en fazla 3 kedi.
handlers.setShowcase = function(data, action, _ctx, events)
	if type(action.uids) ~= "table" or #action.uids > Hooks.SHOWCASE_MAX then
		return "bad_action"
	end
	local clean = {}
	for _, uid in action.uids do
		if not findCat(data, uid) or table.find(clean, uid) then
			return "not_found"
		end
		table.insert(clean, uid)
	end
	data.social.showcase = clean
	table.insert(events, { kind = "showcase_set", uids = clean })
	return nil
end

-- S5.6 oynama süresi ödülü: süre sunucu belleğinden (ctx.session.joinedAt); 30. dakikada ilk kez AUTO kalıcı.
handlers.claimPlaytime = function(data, action, ctx, events)
	local session = ctx.session
	local joined = session.joinedAt
	if type(joined) ~= "number" then
		return "not_ready"
	end
	session.playtimeClaimed = session.playtimeClaimed or {}
	-- günün alınmış basamakları kayıtta: çıkıp girince aynı ödül yeniden alınmaz (yayın denetimi 2026-09-28)
	local today = math.floor(ctx.now / 86400)
	if data.playtime.day ~= today then
		data.playtime = { day = today, steps = {} }
	end
	local autoUnlocked = table.find(data.claims, PlaytimeRewards.AUTO_CLAIM) ~= nil
	-- AUTO açıkken 30. dakikanın büyük hediyesi (REPEAT_FINAL) her uzun oturumda yeniden alınır: oturumluk
	local repeatable = PlaytimeRewards.reward(action.step, autoUnlocked) == PlaytimeRewards.REPEAT_FINAL
	local claimed = if repeatable
		then session.playtimeClaimed
		else PlaytimeRewards.claimedToday(data.playtime, ctx.now, session.playtimeClaimed)
	local ok, why = PlaytimeRewards.canClaim(action.step, ctx.now - joined, claimed)
	if not ok then
		return why
	end
	if not repeatable then
		table.insert(data.playtime.steps, action.step)
	end
	local reward = PlaytimeRewards.reward(action.step, autoUnlocked) :: PlaytimeRewards.Step
	session.playtimeClaimed[action.step] = true
	if reward.rewards then
		grant(data, reward.rewards, ctx.now, events)
	end
	for boxId, count in reward.boxes or {} do
		data.giftBoxes[boxId] = (data.giftBoxes[boxId] or 0) + count
	end
	addDiamonds(data, reward.diamonds or 0, "playtime", events)
	local unlocked = reward.auto == true and not autoUnlocked
	if unlocked then
		table.insert(data.claims, PlaytimeRewards.AUTO_CLAIM)
		table.sort(data.claims)
	end
	table.insert(events, { kind = "playtime_claimed", step = action.step, minutes = reward.minutes, boxes = reward.boxes, diamonds = reward.diamonds, autoUnlocked = unlocked })
	return nil
end

handlers.unequipAccessory = function(data, action, _ctx, events)
	local slots = data.accessories.worn[action.uid]
	if type(action.slot) ~= "string" or not slots or not slots[action.slot] then
		return "nothing"
	end
	local id = slots[action.slot]
	slots[action.slot] = nil
	if next(slots) == nil then
		data.accessories.worn[action.uid] = nil
	end
	table.insert(events, { kind = "accessory_unequipped", id = id, uid = action.uid, slot = action.slot })
	return nil
end

handlers.moveCat = function(data, action, ctx, events)
	local e = effects(data)
	local result, reason
	if action.to == "cafe" then
		result, reason = Roster.toCafe(data, action.uid, slotsOf(data, e))
	elseif action.to == "storage" then
		result, reason = Roster.toStorage(data, action.uid, capacityOf(data, e, ctx))
	else
		return "bad_action"
	end
	if not result then
		return reason
	end
	table.insert(events, { kind = "cat_moved", uid = action.uid, to = action.to })
	return nil
end

handlers.sellCat = function(data, action, _ctx, events)
	if type(action.uid) ~= "string" then
		return "bad_action"
	end
	local price, reason = Roster.sell(data, action.uid)
	if not price then
		return reason
	end
	addCash(data, price)
	table.insert(events, { kind = "cat_sold", uid = action.uid, price = price })
	table.insert(events, { kind = "cash_changed", cash = data.cash, delta = price })
	return nil
end

-- Toplu satış (Cats paneli çoklu seçim): bulunamayanlar atlanır, son kedi satılmaz.
handlers.sellCats = function(data, action, _ctx, events)
	if type(action.uids) ~= "table" then
		return "bad_action"
	end
	local total, count = 0, 0
	for _, uid in action.uids do
		if type(uid) == "string" then
			local price, reason = Roster.sell(data, uid)
			if price then
				total += price
				count += 1
				table.insert(events, { kind = "cat_sold", uid = uid, price = price })
			elseif reason == "last_cat" then
				break
			end
		end
	end
	if count == 0 then
		return if #data.cats <= 1 then "last_cat" else "not_found"
	end
	addCash(data, total)
	table.insert(events, { kind = "cats_sold", count = count, price = total })
	table.insert(events, { kind = "cash_changed", cash = data.cash, delta = total })
	return nil
end

-- Equip Best: kafe yuvalarına en değerli kediler (yerinde olanlar eşitlikte kalır), gerisi depoya.
handlers.equipBest = function(data, _action, ctx, events)
	local e = effects(data)
	local before = {}
	for _, cat in data.cats do
		before[cat.uid] = cat.slot
	end
	local out, back = Roster.fit(data, slotsOf(data, e), capacityOf(data, e, ctx), ctx.now, true)
	local moved = 0
	for _, cat in data.cats do
		if before[cat.uid] ~= cat.slot then
			moved += 1
		end
	end
	table.insert(events, { kind = "cats_equipped", moved = moved })
	if out > 0 or back > 0 then
		table.insert(events, { kind = "spa_changed", napping = #data.quarantine, out = out, back = back })
	end
	return nil
end

-- Otomatik satış ayarı: seçili nadirlikler (yalnızca CafeSave.AUTO_SELL_TIERS).
-- Café Themes pass'i: kafenin görünümü 10 temadan biri (yalnızca görsel; basamağın müşteri/koltuk etkisi aynı).
handlers.setCafeTheme = function(data, action, ctx, events)
	if not (ctx.passes and ctx.passes.themes) then
		return "not_owned"
	end
	local theme = action.theme
	if type(theme) ~= "number" or theme ~= math.floor(theme) or theme < 0 or theme > CafeSave.THEME_COUNT then
		return "bad_action"
	end
	data.settings.cafeTheme = theme
	table.insert(events, { kind = "cafe_theme_changed", theme = theme })
	return nil
end

-- Cihaz profili (oyun başı seçimi): yalnızca istemcinin grafik ayarını seçer; ekonomiye etkisi yok.
handlers.setDevice = function(data, action, _ctx, events)
	local device = action.device
	if type(device) ~= "string" or not CafeSave.DEVICES[device] then
		return "bad_action"
	end
	data.settings.device = device
	table.insert(events, { kind = "device_changed", device = device })
	return nil
end

handlers.setAutoSell = function(data, action, _ctx, events)
	if type(action.tiers) ~= "table" then
		return "bad_action"
	end
	local clean = {}
	for _, tier in action.tiers do
		if type(tier) == "string" and table.find(CafeSave.AUTO_SELL_TIERS, tier) and not table.find(clean, tier) then
			table.insert(clean, tier)
		end
	end
	data.settings.autoSell = clean
	table.insert(events, { kind = "auto_sell_changed", tiers = table.clone(clean) })
	local cashBefore = data.cash
	if sweepAutoSell(data, events) > 0 then -- açılan nadirlik depoda biriktiyse hemen satılır
		table.insert(events, { kind = "cash_changed", cash = data.cash, delta = data.cash - cashBefore })
	end
	return nil
end

-- Sevme: kafedeki bir kedi (kendi ya da ctx.target ile başkasının), 30 sn gelir ×1.2 sahibine.
handlers.petCat = function(data, action, ctx, events)
	local target = ctx.target or { data = data, session = ctx.session }
	local found = false
	for _, cat in target.data.cats do
		if cat.uid == action.uid and cat.slot ~= nil then
			found = true
			break
		end
	end
	if not found then
		return "not_found"
	end
	local at = target.session.petted[action.uid]
	if at and ctx.now - at < Income.PET_SECONDS then
		return "cooldown"
	end
	target.session.petted[action.uid] = ctx.now
	for _, cat in target.data.cats do
		if cat.uid == action.uid then
			cat.friendshipXp = math.min(cat.friendshipXp + CatCare.XP_PER_PET, CafeSave.MAX_INT) -- S2.3
		end
	end
	table.insert(events, { kind = "cat_petted", uid = action.uid, own = ctx.target == nil })
	questEvent(data, "cat_petted", 1, nil, events)
	return nil
end

handlers.serveCustomer = function(data, action, ctx, events)
	local cafe = ctx.session.cafe
	if not cafe then
		return "no_cafe"
	end
	local visit = CafeCustomers.waitingAt(cafe, action.seatId, ctx.now)
	if not visit then
		return "no_customer"
	end
	if ctx.session.served[visit.id] then
		return "already_served"
	end
	ctx.session.served[visit.id] = ctx.now
	data.stats.customersServed += 1
	table.insert(events, { kind = "customer_served", seatId = action.seatId, visit = visit.id })
	addXp(data, Progression.XP.serve, events)
	questEvent(data, "customer_served", 1, nil, events)
	checkAchievements(data, ctx.now, events)
	return nil
end

handlers.claimTip = function(data, action, ctx, events)
	local cafe = ctx.session.cafe
	if not cafe then
		return "no_cafe"
	end
	local visit = CafeCustomers.visitAt(cafe, action.seatId, ctx.now)
	if not visit or ctx.now < visit.payAt then
		return "no_tip"
	end
	if ctx.session.tipped[visit.id] then
		return "already_tipped"
	end
	local servedAt = ctx.session.served[visit.id]
	local regular = if visit.regularId then data.regulars[visit.regularId] else nil
	local hearts = if regular then CafeCustomers.heartsFor(regular.points) else 0
	local tipMult = if ctx.passes and type(ctx.passes.tipMult) == "number" then math.clamp(ctx.passes.tipMult, 1, Passes.MAX_TIP_MULT) else 1
	local _, accTip = accessoryBonuses(data)
	local treeTip = math.min(effects(data).tipBonus + accTip, PawTree.MAX_TIP_BONUS) -- S5.2/S5.3
	local amount = math.floor(CafeCustomers.tip(visit, servedAt, cafe, IncomeTick.rate(data, ctx :: any), hearts) * tipMult * (1 + treeTip))
	ctx.session.tipped[visit.id] = true
	addCash(data, amount)
	data.stats.tips += 1
	-- memnuniyet: kayan ortalama (Kafe Yıldızı girdisi)
	local s = CafeCustomers.satisfaction(visit, servedAt, cafe)
	local n = math.min(data.cafe.satisfactionCount, GameActions.SATISFACTION_WINDOW)
	data.cafe.satisfactionAvg = math.clamp((data.cafe.satisfactionAvg * n + s) / (n + 1), CafeSave.SATISFACTION_MIN, CafeSave.SATISFACTION_MAX)
	data.cafe.satisfactionCount += 1
	table.insert(events, { kind = "tip", notable = "tip", seatId = action.seatId, amount = amount, satisfaction = s })
	table.insert(events, { kind = "cash_changed", cash = data.cash, delta = amount })
	questEvent(data, "tip_earned", 1, nil, events)
	if visit.regularId then
		local points = CafeCustomers.heartPoints(visit, servedAt, nil)
		if points > 0 then
			local entry = data.regulars[visit.regularId] or { points = 0, giftClaimed = false }
			local heartsBefore = CafeCustomers.heartsFor(entry.points)
			entry.points += points
			data.regulars[visit.regularId] = entry
			local heartsAfter = CafeCustomers.heartsFor(entry.points)
			data.stats.regularMaxHearts = math.max(data.stats.regularMaxHearts, heartsAfter)
			questEvent(data, "regular_heart", points, nil, events)
			if heartsAfter > heartsBefore then
				table.insert(events, { kind = "regular_heart", id = visit.regularId, hearts = heartsAfter })
			end
			checkAchievements(data, ctx.now, events)
		end
	end
	return nil
end

local QUEST_SETS = { starter = true, daily = true, weekly = true }

handlers.claimQuest = function(data, action, ctx, events)
	if not QUEST_SETS[action.set] or type(action.index) ~= "number" then
		return "bad_action"
	end
	local set = (data.quests :: any)[action.set]
	if not set then
		return "not_ready"
	end
	local claimed, rewards = Quests.claim(set, action.index)
	if not claimed then
		return "not_ready"
	end
	(data.quests :: any)[action.set] = claimed
	table.insert(events, { kind = "quest_complete", notable = "quest_complete", set = action.set, index = action.index, rewards = rewards })
	addXp(data, Progression.XP.quest, events)
	grant(data, rewards :: { string }, ctx.now, events)
	return nil
end

handlers.claimQuestBonus = function(data, action, ctx, events)
	local set = if action.set == "daily" or action.set == "weekly" then (data.quests :: any)[action.set] else nil
	if not set then
		return "bad_action"
	end
	local claimed, rewards = Quests.claimBonus(set)
	if not claimed then
		return "not_ready"
	end
	(data.quests :: any)[action.set] = claimed
	table.insert(events, { kind = "quest_bonus", set = action.set, rewards = rewards })
	grant(data, rewards :: { string }, ctx.now, events)
	return nil
end

handlers.rerollQuest = function(data, action, _ctx, events)
	local set = data.quests.daily
	if not set or type(action.index) ~= "number" then
		return "bad_action"
	end
	local rerolled = Quests.reroll(set, action.index)
	if not rerolled then
		return "not_ready"
	end
	data.quests.daily = rerolled
	table.insert(events, { kind = "quest_rerolled", index = action.index })
	return nil
end

handlers.claimOffline = function(data, _action, ctx, events)
	local amount = ctx.session.offlinePending
	if not amount or amount <= 0 then
		return "nothing"
	end
	ctx.session.offlinePending = nil
	addCash(data, amount)
	table.insert(events, { kind = "offline_claimed", amount = amount })
	table.insert(events, { kind = "cash_changed", cash = data.cash, delta = amount })
	return nil
end

-- Dekor (S2.2): satın alınan parça depoya düşer; tezgâh yükseltmesi doğrudan seviyedir.
handlers.buyDecor = function(data, action, ctx, events)
	local cafe = data.cafe
	local id = action.item
	if type(id) ~= "string" then
		return "bad_action"
	end
	local ok, reason = Decor.canBuy(id, cafe.layout, cafe.stored, cafe.tier, data.progression.rebirths, cafe.counterLevel)
	if not ok then
		return if reason == "unknown" then "not_found" else reason
	end
	local price = Decor.price(id, cafe.counterLevel) :: number
	local after = Economy.spend(data.cash, price)
	if not after then
		return "not_enough_cash"
	end
	data.cash = after
	if id == Decor.COUNTER_ID then
		cafe.counterLevel += 1
	else
		table.insert(cafe.stored, id)
	end
	table.insert(events, { kind = "decor_bought", item = id, price = price, counterLevel = cafe.counterLevel })
	table.insert(events, { kind = "cash_changed", cash = data.cash, delta = -price })
	questEvent(data, "decor_bought", 1, id, events)
	return nil
end

handlers.placeDecor = function(data, action, _ctx, events)
	local cafe = data.cafe
	local at = if type(action.item) == "string" then table.find(cafe.stored, action.item) else nil
	if not at then
		return "not_owned"
	end
	local layout, reason = Decor.place(cafe.layout :: any, action.item, action.x, action.z, action.rot or 0)
	if not layout then
		return if reason == "unknown" then "not_found" else reason
	end
	table.remove(cafe.stored, at)
	cafe.layout = layout :: any
	table.insert(events, { kind = "decor_placed", item = action.item, index = #layout })
	return nil
end

handlers.removeDecor = function(data, action, _ctx, events)
	local cafe = data.cafe
	local layout, item = Decor.remove(cafe.layout :: any, action.index)
	if not layout or not item then
		return "not_found"
	end
	cafe.layout = layout :: any
	table.insert(cafe.stored, item)
	table.insert(events, { kind = "decor_removed", item = item })
	return nil
end

-- Taşıma (yerleştirme modu): parça yerinden kaldırılıp yeni hücreye/yöne konur; geçersizse yerinde kalır.
handlers.moveDecor = function(data, action, _ctx, events)
	local cafe = data.cafe
	local without, item = Decor.remove(cafe.layout :: any, action.index)
	if not without or not item then
		return "not_found"
	end
	local layout, reason = Decor.place(without, item, action.x, action.z, action.rot or 0)
	if not layout then
		return if reason == "unknown" then "not_found" else reason
	end
	cafe.layout = layout :: any
	table.insert(events, { kind = "decor_placed", item = item, index = #layout, moved = true })
	return nil
end

-- Kafe basamağı (S2.5): Cash ile, rebirth'te korunur. Oturumdaki müşteri çizelgesine yeni basamak
-- kaydı eklenir (tür, menü, koltuk o andan itibaren basamağa göre).
handlers.buyCafeTier = function(data, _action, ctx, events)
	local cafe = data.cafe
	local ok, reason = CafeTier.canUpgrade(data.cash, cafe.tier, data.progression.rebirths, #data.index)
	if not ok then
		return reason
	end
	local cost = CafeTier.cost(cafe.tier + 1)
	if cost > 0 then
		data.cash = Economy.spend(data.cash, cost) :: number
	end
	cafe.tier += 1
	local schedule = ctx.session.cafe
	if schedule then
		local last = schedule.history[#schedule.history]
		table.insert(schedule.history, {
			t = math.max(ctx.now, if last then last.t else ctx.now),
			star = if last then last.star else (ctx.star or 1),
			seatCount = if last then last.seatCount else nil,
			tier = cafe.tier,
		})
	end
	local tier = CafeTier.get(cafe.tier)
	table.insert(events, { kind = "tier_up", tier = cafe.tier, id = tier.id, rarity = tier.rarity, cost = cost, newSpecies = CafeTier.newSpecies(cafe.tier), seats = CafeTier.seats(cafe.tier) })
	table.insert(events, { kind = "cash_changed", cash = data.cash, delta = -cost })
	checkAchievements(data, ctx.now, events)
	return nil
end

-- Geliştirici ürünü (S3.3): sunucu ProcessReceipt'ten sonra çağırır. Mama → süreli luck; müşteri
-- çağırma → olay (sunucu sıradaki müşteriyi öne alır).
handlers.useProduct = function(data, action, ctx, events)
	local item = Passes.item(action.id)
	if not item or item.kind ~= "product" then
		return "not_found"
	end
	if item.buff then
		grant(data, { item.buff }, ctx.now, events)
	else
		table.insert(events, { kind = "customer_call" })
	end
	table.insert(events, { kind = "product_used", id = item.id })
	return nil
end

-- Grup ödülü: yalnızca gruba katılınca (ctx.inGroup), bir kez. 3 Fancy hediye kutusu (+ Group Kitty:
-- katalog kimliği bekleniyor, SORULAR). Like/favori için ödül yok.
handlers.claimGroupGift = function(data, _action, ctx, events)
	if ctx.inGroup ~= true then
		return "not_in_group"
	end
	if table.find(data.claims, "group_gift") then
		return "already_claimed"
	end
	local gift = Passes.item("group_gift") :: Passes.Item
	for box, count in gift.boxes or {} do
		data.giftBoxes[box] = (data.giftBoxes[box] or 0) + count
	end
	local claims = CafeSave.toMap(data.claims)
	claims.group_gift = true
	data.claims = CafeSave.toList(claims)
	table.insert(events, { kind = "group_gift", boxes = gift.boxes, cat = gift.cat })
	return nil
end

-- Kedi bakımı (S2.3): açık istek balonu (mama/fırça/oyuncak) yerine getirilir → dostluk XP'si.
handlers.careCat = function(data, action, ctx, events)
	local cafeUids = {}
	local target: CafeSave.Cat? = nil
	for _, cat in data.cats do
		if cat.slot then
			table.insert(cafeUids, cat.uid)
			if cat.uid == action.uid then
				target = cat
			end
		end
	end
	if not target then
		return "not_found"
	end
	local request = nil
	for _, r in CatCare.activeAt(cafeUids, ctx.now) do
		if r.uid == action.uid and r.kind == action.care then
			request = r
		end
	end
	if not request then
		return "no_request"
	end
	local cared = ctx.session.cared or {}
	ctx.session.cared = cared
	local k = request.uid .. ":" .. request.window
	if cared[k] then
		return "already_done"
	end
	cared[k] = true
	local before = CatCare.level(target.friendshipXp)
	target.friendshipXp = math.min(target.friendshipXp + CatCare.XP_PER_CARE, CafeSave.MAX_INT)
	local after = CatCare.level(target.friendshipXp)
	table.insert(events, { kind = "cat_cared", uid = target.uid, care = request.kind, level = after, levelUp = after > before })
	return nil
end

-- Günlük giriş takvimi (S4.3): yalnızca sunucu zamanı; Grace Paw ile bir gün tolerans.
handlers.claimDaily = function(data, _action, ctx, events)
	local status = DailyReward.status(data.daily, ctx.now)
	local state, reward = DailyReward.claim(data.daily, ctx.now)
	if not state or not reward then
		return "not_ready"
	end
	data.daily = state :: any
	if reward.rewards then
		grant(data, reward.rewards, ctx.now, events)
	end
	for box, count in reward.boxes or {} do
		data.giftBoxes[box] = (data.giftBoxes[box] or 0) + count
	end
	addDiamonds(data, reward.diamonds or 0, "daily", events)
	if reward.cosmetic then
		local set = CafeSave.toMap(data.cosmetics)
		set[reward.cosmetic] = true
		data.cosmetics = CafeSave.toList(set)
	end
	table.insert(events, { kind = "daily_claimed", day = status.day, streak = state.streak, grace = status.grace, reset = status.reset, boxes = reward.boxes, cosmetic = reward.cosmetic, diamonds = reward.diamonds })
	return nil
end

handlers.tutorialAck = function(data, action, ctx, events)
	local tut = Tutorial.ack(data.tutorial :: any, action.step, ctx.now)
	if not tut then
		return "not_ready"
	end
	data.tutorial = tut :: any
	table.insert(events, { kind = "tutorial_step", id = action.step, next = Tutorial.hint(tut) })
	return nil
end

-- Özellik ipuçları (FeatureTips): görüldü işaretle / hepsini kapat.
handlers.tipSeen = function(data, action, _ctx, events)
	local id = action.id
	if type(id) ~= "string" or not FeatureTips.IDS[id] then
		return "bad_action"
	end
	local seen = data.settings.tipsSeen or {}
	if not table.find(seen, id) then
		table.insert(seen, id)
	end
	data.settings.tipsSeen = seen
	table.insert(events, { kind = "tip_seen", id = id })
	return nil
end

handlers.hideTips = function(data, _action, _ctx, events)
	data.settings.showTips = false
	table.insert(events, { kind = "tips_hidden" })
	return nil
end

handlers.tutorialSkip = function(data, _action, _ctx, events)
	if Tutorial.done(data.tutorial :: any) then
		return "nothing"
	end
	data.tutorial = Tutorial.skip(data.tutorial :: any) :: any
	table.insert(events, { kind = "tutorial_skipped" })
	return nil
end

-- Giriş noktası ------------------------------------------------------------------------------------

function GameActions.apply(data: CafeSave.Data, action: any, ctx: Context): (boolean, string?, { Event })
	local events: { Event } = {}
	if type(action) ~= "table" or type(action.kind) ~= "string" then
		return false, "bad_action", events
	end
	local handler = handlers[action.kind]
	if not handler then
		return false, "unknown_action", events
	end
	local reason = handler(data, action, ctx, events)
	if reason then
		return false, reason, {}
	end
	-- S5.6 Starter Paws peti: pass sahibine bir kez verilir ve takılır
	local passPet = ctx.passes and ctx.passes.pet
	if type(passPet) == "string" and Pets.get(passPet) and not table.find(data.pets.owned, passPet) then
		table.insert(data.pets.owned, passPet)
		table.sort(data.pets.owned)
		data.pets.equipped = passPet
		local pet = Pets.get(passPet) :: Pets.Pet
		table.insert(events, { kind = "pet_found", id = passPet, rarity = pet.rarity, pass = true, equipped = true, hype = 3 })
	end
	-- S5.3: satılan/birleşen kedinin aksesuarları envantere döner
	if next(data.accessories.worn) ~= nil then
		local uids = {}
		for _, cat in data.cats do
			uids[cat.uid] = true
		end
		Accessories.prune(data.accessories :: any, uids)
	end
	-- haftalık Café Points (S4.6): emek olaylarından, saatlik tavanlı
	local weekly, added = Leaderboard.fromEvents(data.weekly :: any, events, ctx.now)
	data.weekly = weekly :: any
	if added > 0 then
		table.insert(events, { kind = "cafe_points", added = added, total = weekly.points })
	end
	-- ilk oturum rehberi (S4.7)
	if not Tutorial.done(data.tutorial :: any) then
		local tut, completed = Tutorial.onEvents(data.tutorial :: any, events, ctx.now)
		data.tutorial = tut :: any
		for _, id in completed do
			table.insert(events, { kind = "tutorial_step", id = id, next = Tutorial.hint(tut) })
		end
	end
	return true, nil, events
end

return GameActions
