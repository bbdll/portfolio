-- S3.2 IncomeTick: oran, adım (kesir taşıma, oynama süresi, dakika görevi), çevrimdışı, çarpan tavanları.
local CafeSave = require("../src/shared/CafeSave")
local Income = require("../src/shared/Income")
local IncomeTick = require("../src/shared/IncomeTick")
local Quests = require("../src/shared/Quests")

local NOW = 1_790_000_000

local function setup()
	local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
	table.insert(data.cats, { uid = "c1", catId = "tabby_orange", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
	table.insert(data.cats, { uid = "c2", catId = "persian_white", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 2 })
	table.insert(data.cats, { uid = "c3", catId = "prince_persian", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0 }) -- depoda
	return data, { now = NOW, session = { petted = {} } }
end

return function(t)
	t.test("rate: yalnızca kafe kedileri; rebirth, dekor, arkadaş bonusları; pass ×2 tavanı", function()
		local data, ctx = setup()
		t.eq(IncomeTick.rate(data, ctx), 11, "1 + 10 (depodaki sayılmaz)")
		data.progression.rebirths = 2
		t.ok(math.abs(IncomeTick.rate(data, ctx) - 11 * 1.2) < 1e-9, "rebirth +%20")
		data.progression.rebirths = 0
		ctx.decorBonus = 5 -- tavan 0.60
		t.ok(math.abs(IncomeTick.rate(data, ctx) - 11 * 1.6) < 1e-9, "dekor tavanı")
		ctx.decorBonus = nil
		ctx.friends = 10
		t.ok(math.abs(IncomeTick.rate(data, ctx) - 11 * 1.3) < 1e-9, "arkadaş tavanı")
		ctx.friends = nil
		ctx.passes = { incomeMult = 2 }
		t.eq(IncomeTick.rate(data, ctx), 22, "2× Cash: gerçek ×2 (zincirin dışında)")
		ctx.passes = { incomeMult = 50 }
		t.ok(math.abs(IncomeTick.rate(data, ctx) - 11 * IncomeTick.MAX_PASS_MULT) < 1e-9, "pass çarpanı en fazla ×2")
		ctx.passes = { incomeBonus = 50 }
		t.ok(math.abs(IncomeTick.rate(data, ctx) - 11 * 1.1) < 1e-9, "pass bonusu en fazla +0.1 (tabana eklenir)")
	end)

	t.test("step: tam sayı ödeme + kesir taşıma, oynama süresi, dakikalık görev", function()
		local data, ctx = setup()
		data.quests.daily = Quests.generateDaily(1, 0, { star = 1 })
		local total = 0
		for _ = 1, 10 do
			total += IncomeTick.step(data, 0.25, ctx)
		end
		t.eq(total, math.floor(11 * 2.5), "2.5 sn")
		t.eq(data.cash, total, "Cash")
		t.ok(data.carry >= 0 and data.carry < 1, "kesir")
		local _, events = IncomeTick.step(data, 60, ctx)
		t.eq(data.playSeconds, 62.5, "oynama süresi")
		data.quests.daily.quests[1] = { id = "play_minutes", target = 1, progress = 0, claimed = false }
		local _, more = IncomeTick.step(data, 60, ctx)
		t.eq(data.quests.daily.quests[1].progress, 1, "dakika görevi")
		t.eq(more[1] and more[1].kind, "quest_ready", "görev hazır olayı")
		t.ok(#events >= 0, "olay listesi")
		t.eq(select(1, IncomeTick.step(data, -5, ctx)), 0, "negatif dt")
		local cash = data.cash
		IncomeTick.step(data, 1e9, ctx)
		t.ok(data.cash - cash <= 11 * IncomeTick.MAX_STEP + 1, "tek adım en fazla 60 sn")
	end)

	t.test("offline: lastSeen'den, %50, en fazla 2 sa (yetenekle 4); sevme ve arkadaş yok", function()
		local data, ctx = setup()
		data.lastSeen = NOW - 3600
		ctx.friends = 3
		ctx.session.petted.c2 = NOW
		t.eq(IncomeTick.offline(data, NOW, ctx), math.floor(11 * 3600 * Income.OFFLINE_RATE), "1 sa")
		data.lastSeen = NOW - 10 * 3600
		t.eq(IncomeTick.offline(data, NOW, ctx), math.floor(11 * 2 * 3600 * Income.OFFLINE_RATE), "2 sa tavanı")
		data.lastSeen = NOW + 50
		t.eq(IncomeTick.offline(data, NOW, ctx), 0, "gelecek lastSeen")
	end)

	t.test("B1: çok büyük gelirde ödeme sonlu ve MAX_MONEY altında", function()
		local data, ctx = setup()
		data.cats[1].catId = "unique_pawsocks"
		data.cats[1].fuseLevel = 5
		data.cats[1].mutation = "galaxy"
		data.cash = 1e299
		for _ = 1, 5 do
			IncomeTick.step(data, 60, ctx)
		end
		t.ok(data.cash == data.cash and data.cash <= CafeSave.MAX_MONEY, "sonlu")
	end)
end
