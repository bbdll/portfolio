--!strict
-- S3.2 Gelir adımı: kafe kedilerinden saniyelik gelir, HUD oranı ve çevrimdışı kazanç.
-- Sunucu step'i saniyede bir çağırır. Birleştirici modül (S3): kardeş saf modülleri require eder.
-- Bonuslar: Index, yetenek, rebirth, dekor (Decor.bonus; ctx.decorBonus verilirse o), arkadaş, sevme;
-- pass ve etkinlik çarpanları (×2 Cash) B ≤ 3.0 zincirinin dışında, en son (S3.3).

local CafeSave = require("./CafeSave")
local CatCatalog = require("./CatCatalog")
local Decor = require("./Decor")
local Economy = require("./Economy")
local Income = require("./Income")
local IndexRewards = require("./IndexRewards")
local PawTree = require("./PawTree")
local Pets = require("./Pets")
local Progression = require("./Progression")
local Quests = require("./Quests")
local Roster = require("./Roster")

local IncomeTick = {}

IncomeTick.MAX_STEP = 60 -- tek adımda en fazla bu kadar saniye (sunucu takılırsa telafi sınırı)
IncomeTick.MAX_PASS_MULT = 2 -- 2× Cash (Passes.MAX_INCOME_MULT): gerçek ×2, B zincirinin dışında
IncomeTick.MAX_EVENT_MULT = 2

export type Context = {
	now: number,
	friends: number?,
	decorBonus: number?,
	passes: { incomeBonus: number?, incomeMult: number? }?,
	event: { incomeMult: number? }?,
	session: { petted: { [string]: number }? }?,
}

local TOTAL_CATS = #CatCatalog.CATS

local function safe(value: any): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value < 0 then
		return 0
	end
	return value
end

-- Yetenek etkileri, düğüm listesinin kimliğiyle önbellekli (liste her değişimde yenisiyle değişir:
-- buyNode/respec/reconcile; yerinde değiştirilmez). Zayıf anahtar: eski listeler toplanır.
local effectsCache: { [any]: Progression.Effects } = setmetatable({}, { __mode = "k" }) :: any
function IncomeTick.effects(data: CafeSave.Data): Progression.Effects
	local nodes = data.progression.nodes
	local cached = effectsCache[nodes]
	if cached then
		return cached
	end
	local e = PawTree.effects(CafeSave.toMap(nodes)) -- S5.2 Pati Ağacı (eski ağaç düğümleri yok sayılır)
	table.freeze(e)
	effectsCache[nodes] = e
	return e
end

function IncomeTick.bonuses(data: CafeSave.Data, ctx: Context, effects: Progression.Effects?): Income.Bonuses
	local e = effects or IncomeTick.effects(data)
	local pet = Pets.active(data)
	return {
		-- Index oranı + basamak tamamlama (S4.5), birlikte Index tavanı içinde
		index = math.min(Income.indexBonus(#data.index, TOTAL_CATS, e.indexCap) + IndexRewards.bonus(data), math.clamp(e.indexCap, 0, 0.75)),
		skill = e.incomeSkill + (if pet then pet.income else 0), -- S5.4 başlangıç peti
		rebirth = Income.rebirthBonus(data.progression.rebirths),
		decor = if ctx.decorBonus ~= nil then safe(ctx.decorBonus) else select(2, Decor.bonus(data.cafe.layout :: any, data.cafe.counterLevel)),
		friends = Income.friendBonus(safe(ctx.friends)),
		petBonus = e.petBonus,
		pass = if ctx.passes and ctx.passes.incomeBonus then safe(ctx.passes.incomeBonus) else 0,
	}
end

-- Son PET_SECONDS içinde sevilen kediler (sunucu belleği: uid → sevme zamanı).
function IncomeTick.petted(ctx: Context): { [string]: boolean }
	local result = {}
	local petted = ctx.session and ctx.session.petted
	if petted then
		for uid, at in petted do
			if ctx.now - at < Income.PET_SECONDS then
				result[uid] = true
			end
		end
	end
	return result
end

local function multiplier(ctx: Context): number
	local pass = math.clamp(if ctx.passes and ctx.passes.incomeMult then safe(ctx.passes.incomeMult) else 1, 1, IncomeTick.MAX_PASS_MULT)
	local event = math.clamp(if ctx.event and ctx.event.incomeMult then safe(ctx.event.incomeMult) else 1, 1, IncomeTick.MAX_EVENT_MULT)
	return pass * event
end

-- HUD'daki "+X/s" (sevme dahil, o anki durum).
function IncomeTick.rate(data: CafeSave.Data, ctx: Context, effects: Progression.Effects?): number
	local b = IncomeTick.bonuses(data, ctx, effects)
	local total = Income.passive(Roster.cafeIncomeInputs(data, IncomeTick.petted(ctx)), b)
	return math.min(total * multiplier(ctx), Economy.MAX_MONEY)
end

-- Görev ilerlemesi (günlük, haftalık, başlangıç). GameActions da kullanır. Hedefe yeni ulaşan
-- görevler için { kind = "quest_ready", set, index } olayı.
function IncomeTick.questEvent(data: CafeSave.Data, eventId: string, amount: number?, detail: any?, events: { any })
	for _, kind in { "starter", "daily", "weekly" } do
		local set = (data.quests :: any)[kind]
		if set then
			local before = {}
			for i, q in set.quests do
				before[i] = q.progress >= q.target
			end
			local updated = Quests.onEvent(set, eventId, amount, detail)
			for i, q in updated.quests do
				if not before[i] and q.progress >= q.target and not q.claimed then
					table.insert(events, { kind = "quest_ready", set = kind, index = i, id = q.id })
				end
			end
			(data.quests :: any)[kind] = updated
		end
	end
end

-- Bir gelir adımı: ödeme (tam sayı + kesir taşıma), oynama süresi, dakikalık görev olayı.
-- Dönüş: (ödenen, olaylar).
function IncomeTick.step(data: CafeSave.Data, dt: number, ctx: Context): (number, { any })
	local events = {}
	local seconds = math.clamp(safe(dt), 0, IncomeTick.MAX_STEP)
	if seconds <= 0 then
		return 0, events
	end
	local amount, carry = Income.payout(IncomeTick.rate(data, ctx), seconds, data.carry)
	data.carry = carry
	if amount > 0 then
		data.cash = Economy.add(data.cash, amount) or data.cash
	end
	local before = math.floor(data.playSeconds / 60)
	data.playSeconds = math.min(data.playSeconds + seconds, CafeSave.MAX_INT)
	local minutes = math.floor(data.playSeconds / 60) - before
	if minutes > 0 then
		IncomeTick.questEvent(data, "play_minute", minutes, nil, events)
	end
	return amount, events
end

-- Çevrimdışı kazanç: lastSeen'den bu yana, gelirin %50'si, en fazla offlineHours (yetenekle 4 sa).
-- Sevme ve arkadaş yok (oyuncu yokken); pass çarpanı (×2 Cash) var.
function IncomeTick.offline(data: CafeSave.Data, now: number, ctx: Context): number
	local e = IncomeTick.effects(data)
	local quiet: Context = { now = now, decorBonus = ctx.decorBonus, passes = ctx.passes }
	local rate = IncomeTick.rate(data, quiet, e)
	return Income.offline(rate, math.max(0, now - data.lastSeen), e.offlineHours)
end

return IncomeTick
