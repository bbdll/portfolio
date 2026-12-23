-- Oyuncu modeli (S1.5–S1.7 simülasyonu, S3.1'den beri GameActions üzerinden): oyun durumu CafeSave
-- verisi, her karar bir eylem (openBox, buyUpgrade, rebirth, buyNode, serveCustomer, claimTip,
-- claimQuest …), gelir IncomeTick.step. Test yardımcısı, oyun kodu değil.
-- Tipik oyuncu:
--   * her cezbetmede her kutu yeri için, o sürede kazandığı paraya sığan en iyi kutuyu açar;
--   * Cash yükseltmelerini (lure_speed, cat_slots, box_spots, storage) bedeli 60 sn'lik gelirden azsa
--     alır (ilk 3'ü başlangıçta ≤ 30 sn'lik gelir, dopamin kuralı 5);
--   * elmasları (S5) Pati Ağacına öncelik sırasıyla harcar: önce kümelerin çekirdeği (omurga + ilk
--     notable), sonra öncelikli kümenin keystone yolu, sonra kollar, en son diğer keystone'lar; ağaç
--     bitince elmasla aksesuar alıp en değerli kafe kedisine giydirir;
--   * rebirth bedeli birikince hemen rebirth yapar;
--   * birleşme ve kafe yerleşimi Roster'da (otomatik); depo dolunca en değersiz depo kedisini satar;
--   * kafe basamağını alınabildiği anda alır; dekor parçasını (en ucuz, ≤ 60 sn'lik gelir) alıp
--     ilk uygun hücreye yerleştirir;
--   * tamamlanan görevleri hemen alır; ilk 15 dk müşterilere servis eder ve bahşişi alır, sonrası
--     bahşiş payı (TIP_SHARE) olarak eklenir.
-- S1.6: başlangıç garantileri, Yeni Kedi Sever, başlangıç görev zinciri, ilk müşteriler ve kayda değer
-- olay kaydı (player.notable).
local Boxes = require("../../src/shared/Boxes")
local CafeCustomers = require("../../src/shared/CafeCustomers")
local CafeSave = require("../../src/shared/CafeSave")
local CafeTier = require("../../src/shared/CafeTier")
local CatCatalog = require("../../src/shared/CatCatalog")
local Decor = require("../../src/shared/Decor")
local Economy = require("../../src/shared/Economy")
local GameActions = require("../../src/shared/GameActions")
local Income = require("../../src/shared/Income")
local IncomeTick = require("../../src/shared/IncomeTick")
local Onboarding = require("../../src/shared/Onboarding")
local Accessories = require("../../src/shared/Accessories")
local Passes = require("../../src/shared/Passes")
local PlaytimeRewards = require("../../src/shared/PlaytimeRewards")
local PawTree = require("../../src/shared/PawTree")
local Progression = require("../../src/shared/Progression")
local Quests = require("../../src/shared/Quests")
local Roster = require("../../src/shared/Roster")

local PlayerModel = {}

PlayerModel.TIP_SHARE = 0.17 -- CafeCustomers tipik bahşiş payı (S1.2 simülasyonu)
PlayerModel.TIP_PROXY_FROM = 900 -- bu andan sonra bahşiş gerçek servis yerine pay olarak
PlayerModel.STARTER_OPEN_AT = 3 -- başlangıç kutusu açılışı (≤ 3 sn)
PlayerModel.PET_AT = 30
PlayerModel.SERVE_DELAY = 3
PlayerModel.UPGRADE_SECONDS = 60 -- yükseltme bedeli en fazla bu kadar saniyelik gelir
PlayerModel.UPGRADE_ORDER = { "lure_speed", "cat_slots", "box_spots", "storage" }
PlayerModel.PRIORITY_WEALTH = { "wealth", "luck", "speed", "care", "customers", "fusion", "mutation", "index" } -- denetim cevabı 4 (varsayılan)
PlayerModel.PRIORITY_LUCK = { "luck", "wealth", "speed", "care", "customers", "fusion", "mutation", "index" } -- karşılaştırma
-- S5.4 ödül olayları (ilk 3 saat ritmi): "bir şey oldu" sayılanlar.
PlayerModel.REWARD_EVENTS = {
	new_species = true, rarity_record = true, level_up = true, quest_complete = true, fused = true,
	upgrade_bought = true, tier_up = true, node_allocated = true, accessory_bought = true, tip = true,
	diamonds_changed = true, decor_bought = true, reward = true, pet_found = true,
}
PlayerModel.REWARD_LOG_UNTIL = 6 * 3600
-- Görev, giriş ve başarım ödülleri (mama luck'ı, Star Treat). Kalibrasyon (S1.5–S1.7 hedefleri)
-- ödülsüz yapıldı: varsayılan kapalı, simülasyon ödül etkisini geri alır. Açık hâl ayrı raporlanır.
PlayerModel.REWARDS = true -- gerçek oyunda ödüller hep açık (Mac, 2026-09-27)
PlayerModel.DECOR_SECONDS = 60 -- dekor parçası en fazla bu kadar saniyelik gelir (Decor.md §7)

function PlayerModel.random(seed: number): () -> number
	local state = seed
	return function(): number
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state / 4294967296
	end
end

local RANK = {}
for i, tier in CatCatalog.TIERS do
	RANK[tier.id] = i
end
PlayerModel.RANK = RANK

-- Pati Ağacı alım sırası (öncelik listesinden): çekirdekler, öncelikli kümenin keystone yolu, kollar,
-- diğer keystone yolları.
local CORE = { "s1", "s2", "s3", "s4", "n1" }
local ARMS = { "a1", "a2", "a3", "n2", "b1", "b2", "b3", "n3", "c1", "c2", "c3", "n4" }
local OUTER = { "o1", "o2", "o3", "k1" }
local function skillOrder(priority: { string }): { string }
	local order = {}
	local function push(cluster: string, parts: { string })
		for _, part in parts do
			table.insert(order, cluster .. "_" .. part)
		end
	end
	for _, cluster in priority do
		push(cluster, CORE)
	end
	push(priority[1], OUTER)
	for _, cluster in priority do
		push(cluster, ARMS)
	end
	for i = 2, #priority do
		push(priority[i], OUTER)
	end
	for _, cluster in priority do
		table.insert(order, "bridge_" .. cluster)
	end
	return order
end

local function income(player): number
	return IncomeTick.rate(player.data, player.ctx)
end

local function logEvent(player, eventId: string)
	player.eventCounts[eventId] = (player.eventCounts[eventId] or 0) + 1
	if player.time <= 3600 and Onboarding.isNotable(eventId, player.eventCounts[eventId]) then
		table.insert(player.notable, { t = player.time, id = eventId })
	end
end

local learnSkills
local buyAccessories
local ALL_NODES = {}
for _, node in PawTree.NODES do
	ALL_NODES[node.id] = true
end

-- Eylem + olay kaydı (istatistikler testler için).
local function act(player, action): (boolean, string?)
	player.ctx.now = player.time
	local buffs = player.data.buffs
	local ok, reason, events = GameActions.apply(player.data, action, player.ctx)
	if not ok then
		return false, reason
	end
	if not (player.rewards or PlayerModel.REWARDS) then
		for _, e in events do
			if e.kind == "reward" then
				local reward = Quests.reward(e.id)
				if reward and reward.kind == "food" then
					player.data.buffs = buffs
				elseif reward and reward.kind == "star_treats" then
					local box = player.data.boxState
					box.starTreats = math.max(0, box.starTreats - (reward.amount or 0))
				end
			end
		end
	end
	local leveled = false
	for _, e in events do
		if e.notable then
			logEvent(player, e.notable)
		end
		local kind = e.kind
		if player.time <= PlayerModel.REWARD_LOG_UNTIL and (PlayerModel.REWARD_EVENTS[kind] or (kind == "box_opened" and RANK[e.result.tier] >= RANK.Rare)) then
			local log = player.rewardLog
			if log[#log] ~= player.time then
				table.insert(log, player.time)
			end
		end
		if kind == "box_opened" then
			local result = e.result
			player.boxes += 1
			if e.box == "wish" then
				player.maxWishLuck = math.max(player.maxWishLuck, result.luck)
			else
				player.maxLuck = math.max(player.maxLuck, result.luck)
			end
			player.tiers[result.tier] = (player.tiers[result.tier] or 0) + 1
			player.firstTier[result.tier] = player.firstTier[result.tier] or player.time
		elseif kind == "level_up" then
			player.levelTimes[e.level] = player.levelTimes[e.level] or player.time
			leveled = true
		elseif kind == "diamonds_changed" and e.delta > 0 then
			player.diamondsEarned += e.delta
			player.firstDiamond = player.firstDiamond or player.time
			leveled = true
		elseif kind == "rebirth" then
			player.rebirthTimes[e.count] = player.time
		elseif kind == "upgrade_bought" then
			player.maxUpgrades[e.id] = math.max(player.maxUpgrades[e.id] or 0, e.level)
			local key = e.id .. ":" .. e.level
			player.upgradeTimes[key] = player.upgradeTimes[key] or player.time
			player.upgradesBought += 1
			if #player.upgradeLog < 3 then
				table.insert(player.upgradeLog, { id = e.id, cost = e.cost, rate = player.lastRate, t = player.time })
			end
		elseif kind == "pet_found" then
			player.petFound = e.id -- oyuncu yeni peti takar (hepsi bir öncekinden güçlü)
		elseif kind == "quest_ready" then
			player.questsReady = true
		elseif kind == "tier_up" then
			player.tierTimes[e.tier] = player.time
		end
	end
	if leveled then
		learnSkills(player)
	end
	if player.petFound then
		local id = player.petFound
		player.petFound = nil
		act(player, { kind = "equipPet", id = id })
	end
	return true, nil
end

local function sync(player)
	local data = player.data
	player.money = data.cash
	player.rebirths = data.progression.rebirths
	player.nodes = CafeSave.toMap(data.progression.nodes)
	player.state = data.boxState
	player.level = Progression.levelFor(data.progression.xp)
	player.slots = Progression.catSlots(data.progression.upgrades.cat_slots or 0, IncomeTick.effects(data))
	player.upgrades = data.progression.upgrades
	player.tier = data.cafe.tier
	player.decorScore, player.decorBonus = Decor.bonus(data.cafe.layout :: any, data.cafe.counterLevel)
end

function learnSkills(player)
	local data = player.data
	for _, id in player.skillOrder do
		local nodes = CafeSave.toMap(data.progression.nodes)
		if not nodes[id] then
			local ok, why = PawTree.canAllocate(nodes, id, data.diamonds, Progression.levelFor(data.progression.xp))
			if not ok then
				if why == "not_enough_diamonds" then
					return -- öncelik sırasıyla biriktir
				end
				continue -- seviye kapısı ya da komşu yok: sıradakine geç
			end
			act(player, { kind = "allocateNode", id = id })
			local node = PawTree.node(id) :: any
			if node.kind == "keystone" and not player.firstCapstone then
				player.firstCapstone = player.time
			end
		end
	end
	if not player.treeDone and PawTree.spent(CafeSave.toMap(data.progression.nodes)) >= PawTree.spent(ALL_NODES) then
		player.treeDone = player.time
	end
	if player.treeDone then
		buyAccessories(player)
	end
end

-- Ağaç bitince: en pahalı aksesuarı al, en değerli kafe kedisinin boş yuvasına giydir.
function buyAccessories(player)
	local data = player.data
	local best = nil
	for _, cat in CafeSave.cafeCats(data) do
		if Accessories.catBonus(data.accessories.worn[cat.uid]) < Accessories.MAX_CAT_BONUS and (not best or Roster.value(cat) > Roster.value(best)) then
			best = cat
		end
	end
	if not best then
		return
	end
	local worn = data.accessories.worn[best.uid] or {}
	for i = #Accessories.ITEMS, 1, -1 do
		local item = Accessories.ITEMS[i]
		if item.rarity == "Legendary" and not worn[item.slot] then
			if act(player, { kind = "buyAccessory", id = item.id }) then
				act(player, { kind = "equipAccessory", id = item.id, uid = best.uid, slot = item.slot })
			end
			return
		end
	end
end

-- Tamamlanan görevleri al (başlangıç zinciri sırayla, günlük, haftalık; sonra bonuslar).
local function claimQuests(player)
	if not player.questsReady then
		return
	end
	player.questsReady = false
	local quests = player.data.quests
	for _, set in { "starter", "daily", "weekly" } do
		local progressed = true
		while progressed do
			progressed = false
			local s = (quests :: any)[set]
			if s then
				for index, q in s.quests do
					if not q.claimed and q.progress >= q.target and act(player, { kind = "claimQuest", set = set, index = index }) then
						progressed = true
						s = (quests :: any)[set]
					end
				end
			end
		end
	end
	act(player, { kind = "claimQuestBonus", set = "daily" })
	act(player, { kind = "claimQuestBonus", set = "weekly" })
end

-- Depo doluysa en değersiz depo kedisini sat (kutu açılabilsin).
local function makeRoom(player)
	local data = player.data
	local e = IncomeTick.effects(data)
	local slots = Progression.catSlots(data.progression.upgrades.cat_slots or 0, e)
	local capacity = math.min(Progression.storageSlots(data.progression.upgrades.storage or 0, e), CafeSave.STORAGE_HARD_CAP)
	if Roster.hasRoom(data, slots, capacity) then
		return
	end
	local worst, worstValue = nil, math.huge
	for _, cat in data.cats do
		if cat.slot == nil then
			local v = Roster.value(cat)
			if v < worstValue then
				worst, worstValue = cat, v
			end
		end
	end
	if worst then
		act(player, { kind = "sellCat", uid = worst.uid })
	end
end

local function openBox(player, boxId: string): boolean
	makeRoom(player)
	local ok = act(player, { kind = "openBox", box = boxId })
	return ok
end

function PlayerModel.new(seed: number, priority: { string }?, rewards: boolean?, owned: { [string]: boolean }?)
	local data = CafeSave.default(0, { startingCash = 0 } :: any)
	local session = GameActions.newSession()
	local player = {
		seed = seed,
		rewards = rewards == true,
		random = PlayerModel.random(seed),
		data = data,
		session = session,
		time = 0,
		tipCarry = 0,
		lastRate = 0,
		questsReady = false,
		boxes = 0,
		wishes = 0,
		firstWish = nil,
		tiers = {},
		firstTier = {},
		firstBox = {}, -- kutu türü → ilk satın alma zamanı (sn)
		maxLuck = 0,
		maxWishLuck = 0,
		levelTimes = {},
		skillOrder = skillOrder(priority or PlayerModel.PRIORITY_WEALTH),
		firstCapstone = nil,
		treeDone = nil,
		diamondsEarned = 0,
		firstDiamond = nil,
		rewardLog = {}, -- S5.4: ödül olay zamanları (ilk 3 saat, sn)
		maxUpgrades = {}, -- her yükseltmenin ulaşılan en üst seviyesi (ulaşılabilirlik testi)
		upgradeTimes = {}, -- "id:seviye" → ilk alım zamanı
		upgradesBought = 0,
		upgradeLog = {},
		rebirthTimes = {},
		tierTimes = { [1] = 0 },
		notable = {},
		eventCounts = {},
		petted = false,
		scheduled = {},
	}
	session.joinedAt = 0 -- S5.6 oynama süresi ödülleri
	player.ctx = { now = 0, random = player.random, session = session, userId = seed, star = 1, passes = if owned then Passes.effects(owned) else nil }
	act(player, { kind = "login" })
	-- İlk müşteriler (S1.2): servis ve bahşiş anları (oturum 0, 4 koltuk, 1★).
	local cafe = { seed = seed, sessionStart = 0, seats = {}, history = { { t = 0, star = 1, seatCount = 4 } } }
	for i = 1, 4 do
		table.insert(cafe.seats, { id = "s" .. i, x = i, z = 0 })
	end
	session.cafe = cafe :: any
	for _, visit in CafeCustomers.visitsBetween(cafe :: any, 0, PlayerModel.TIP_PROXY_FROM) do
		table.insert(player.scheduled, { t = visit.windowStart + PlayerModel.SERVE_DELAY, kind = "serve", seatId = visit.seatId })
		table.insert(player.scheduled, { t = visit.payAt, kind = "tip", seatId = visit.seatId })
	end
	table.sort(player.scheduled, function(a, b)
		return a.t < b.t
	end)
	-- Ücretsiz başlangıç kutusu: garantili Uncommon (Onboarding first_uncommon), ~3. saniyede.
	player.time = PlayerModel.STARTER_OPEN_AT
	openBox(player, "basic")
	claimQuests(player)
	sync(player)
	player.startIncome = income(player)
	return player
end

local function processScheduled(player)
	while player.scheduled[1] and player.scheduled[1].t <= player.time do
		local item = table.remove(player.scheduled, 1)
		if item.kind == "serve" then
			act(player, { kind = "serveCustomer", seatId = item.seatId })
		else
			act(player, { kind = "claimTip", seatId = item.seatId })
		end
	end
	if not player.petted and player.time >= PlayerModel.PET_AT then
		player.petted = true
		local first = CafeSave.cafeCats(player.data)[1]
		if first then
			act(player, { kind = "petCat", uid = first.uid })
		end
	end
end

local function buyUpgrades(player, rate: number)
	local limit = math.max(PlayerModel.UPGRADE_SECONDS * rate, 30 * player.startIncome)
	local upgrades = player.data.progression.upgrades
	for _, id in PlayerModel.UPGRADE_ORDER do
		local cost = Progression.upgradeCost(id, upgrades[id] or 0)
		if cost and cost <= player.data.cash and cost <= limit and Progression.levelFor(player.data.progression.xp) >= Progression.upgradeMinLevel(id) then
			act(player, { kind = "buyUpgrade", id = id })
			return
		end
	end
end

-- Kafe basamağı: alınabildiği anda (rebirth'ten sonra, yükseltmelerden önce).
local function buyTier(player)
	local data = player.data
	while CafeTier.canUpgrade(data.cash, data.cafe.tier, data.progression.rebirths, #data.index) do
		if not act(player, { kind = "buyCafeTier" }) then
			return
		end
	end
end

-- Dekor: kilidi açık en ucuz parça, fiyatı ≤ DECOR_SECONDS'lik gelirse; ilk uygun hücreye yerleşir.
local function buyDecor(player, rate: number)
	local data = player.data
	local cafe = data.cafe
	local best, bestPrice = nil, math.huge
	for _, item in Decor.ITEMS do
		local price = Decor.price(item.id, cafe.counterLevel)
		-- yalnızca puan veren parçalar (süs eşyaları ekonomiyi etkilemez; simülasyon onları almaz)
		if item.score > 0 and price and price < bestPrice and Decor.canBuy(item.id, cafe.layout, cafe.stored, cafe.tier, data.progression.rebirths, cafe.counterLevel) then
			best, bestPrice = item.id, price
		end
	end
	if not best or bestPrice > data.cash or bestPrice > PlayerModel.DECOR_SECONDS * rate then
		return
	end
	if not act(player, { kind = "buyDecor", item = best }) or best == Decor.COUNTER_ID then
		return
	end
	local placed = Decor.autoPlace(cafe.layout :: any, best)
	if placed then
		local entry = placed[#placed]
		act(player, { kind = "placeDecor", item = best, x = entry.x, z = entry.z, rot = entry.rot })
	end
end

function PlayerModel.run(player, untilTime: number)
	local data = player.data
	while player.time < untilTime do
		player.ctx.now = player.time
		local dt, spots = GameActions.lure(data, player.ctx)
		local rate = income(player)
		player.lastRate = rate * (1 + PlayerModel.TIP_SHARE)
		player.time += dt
		player.ctx.now = player.time
		IncomeTick.step(data, dt, player.ctx)
		if player.time > PlayerModel.TIP_PROXY_FROM then
			local tip, carry = Income.payout(rate * PlayerModel.TIP_SHARE, dt, player.tipCarry)
			player.tipCarry = carry
			if tip > 0 then
				data.cash = Economy.add(data.cash, tip) or data.cash
			end
		end
		processScheduled(player)
		-- Rebirth (bedel birikince): Cash ve Cash yükseltmeleri sıfırlanır; kediler, seviye, yetenekler kalır.
		if Progression.canRebirth(data.cash, data.progression.rebirths) then
			act(player, { kind = "rebirth" })
		end
		buyTier(player)
		buyUpgrades(player, player.lastRate)
		buyDecor(player, player.lastRate)
		-- Her kutu yeri için sürdürülebilir en iyi kutu (fiyatı bir cezbetmedeki gelirin payından az).
		for _ = 1, spots do
			local choice = nil
			for _, box in Boxes.BOXES do
				local price = Boxes.price(box.id)
				local allowed = not box.minRebirth or data.progression.rebirths >= box.minRebirth
				if price and allowed and price <= data.cash and price <= math.max(player.lastRate * dt / spots, Boxes.PRICES.basic) then
					choice = box.id
				end
			end
			if not choice then
				break
			end
			if not openBox(player, choice) then
				break
			end
			player.firstBox[choice] = player.firstBox[choice] or player.time
		end
		if Boxes.canOpenWish(data.boxState :: any, player.time) and openBox(player, "wish") then
			player.wishes += 1
			player.firstWish = player.firstWish or player.time
		end
		claimQuests(player)
		if player.time <= 1800 + 60 then -- S5.6 oynama süresi ödülleri (tek oturum)
			for step = 1, #PlaytimeRewards.STEPS do
				act(player, { kind = "claimPlaytime", step = step })
			end
		end
	end
	sync(player)
	return player
end

function PlayerModel.income(player): number
	return income(player)
end

return PlayerModel
