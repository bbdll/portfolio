-- S3.3 Passes: altın liste, 48 saat penceresi, çarpan tavanları, GameActions bağlantıları
-- (pass luck'ı, Fast Paws, Big Storage, VIP bahşişi, ürün, grup ödülü).
local Boxes = require("../src/shared/Boxes")
local CafeSave = require("../src/shared/CafeSave")
local GameActions = require("../src/shared/GameActions")
local Income = require("../src/shared/Income")
local IncomeTick = require("../src/shared/IncomeTick")
local Passes = require("../src/shared/Passes")

local NOW = 1_790_000_000
local ALL = {
	starter_paws = true, lucky_paws = true, fast_paws = true, big_storage = true, vip = true, cafe_themes = true, double_cash = true,
}

local function setup()
	local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
	local ctx = { now = NOW, random = function()
		return 0.5
	end, session = GameActions.newSession() }
	return data, ctx
end

return function(t)
	t.test("altın liste: kimlikler ve fiyatlar; tavan sabitleri modüllerle aynı", function()
		local golden = { "starter_paws", "lucky_paws", "fast_paws", "big_storage", "vip", "cafe_themes", "double_cash", "treat_snack", "treat_potion", "customer_call", "group_gift" }
		for i, id in golden do
			t.eq(Passes.ITEMS[i].id, id, "kimlik " .. i)
		end
		t.eq(Passes.item("starter_paws").robux, 29, "Starter 29 R$")
		t.eq(Passes.item("double_cash").robux, 149, "2× Cash 149 R$")
		t.eq(Passes.item("group_gift").robux, nil, "grup ödülü satılmaz")
		t.eq(Passes.MAX_LUCK, Boxes.LUCK_CAPS.pass, "luck tavanı Boxes ile aynı")
		t.eq(Passes.MAX_INCOME_MULT, IncomeTick.MAX_PASS_MULT, "2× Cash çarpanı IncomeTick ile aynı")
		t.eq(Passes.MAX_INCOME_BONUS, Income.MAX_PASS_BONUS, "gelir bonusu tavanı Income ile aynı")
	end)

	t.test("Starter Paws: yalnızca ilk 48 saat, gerçek sayaç; sahip olunan pass tekrar alınmaz", function()
		local data = { firstJoin = NOW }
		t.eq(Passes.starterRemaining(data, NOW), 48 * 3600, "başta 48 sa")
		t.eq(Passes.starterRemaining(data, NOW + 47 * 3600), 3600, "1 sa kaldı")
		t.ok(Passes.canBuy("starter_paws", data, NOW + 47 * 3600), "47. saatte alınır")
		t.eq(select(2, Passes.canBuy("starter_paws", data, NOW + 48 * 3600)), "expired", "48 sa sonra yok")
		t.eq(Passes.starterRemaining(data, NOW + 100 * 3600), 0, "negatif değil")
		t.eq(select(2, Passes.canBuy("vip", data, NOW, { vip = true })), "owned", "tekrar yok")
		t.ok(Passes.canBuy("treat_potion", data, NOW, {}), "ürün tekrar alınır")
		t.eq(select(2, Passes.canBuy("group_gift", data, NOW, {})), "not_for_sale", "satılmaz")
		t.eq(select(2, Passes.canBuy("like_reward", data, NOW, {})), "unknown", "like ödülü yok")
	end)

	t.test("etkiler ve tavanlar: tüm pass'ler luck +0.75, gelir bonusu +0.10, 2× Cash tam ×2, lure −0.3, bahşiş ×1.1; luck ve Starter tabana eklenir", function()
		local e = Passes.effects(ALL)
		t.eq(e.luck, 0.75, "luck")
		t.ok(math.abs(e.incomeBonus - 0.1) < 1e-9, "gelir bonusu")
		t.eq(e.incomeMult, 2, "2× Cash")
		t.eq(e.lureBonus, 0.3, "lure")
		t.eq(e.storage, 50, "depo")
		t.ok(math.abs(e.tipMult - 1.1) < 1e-9, "bahşiş")
		t.ok(e.autoBox and e.vip and e.themes, "bayraklar")
		t.eq(e.pet, "scarf_kitten", "pet")
		local none = Passes.effects({})
		t.eq(none.luck + none.lureBonus + none.storage, 0, "passsız")
		t.eq(none.incomeBonus, 0, "passsız gelir")
		t.eq(none.incomeMult, 1, "passsız çarpan")
		-- gelir: taban × (1 + B + 0.1) × 2; bonussuz kafede ×2.2, rebirth +0.5 ile (1.5 + 0.1) / 1.5 × 2
		local data, ctx = setup()
		table.insert(data.cats, { uid = "c1", catId = "persian_white", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
		local base = IncomeTick.rate(data, ctx)
		ctx.passes = e
		t.ok(math.abs(IncomeTick.rate(data, ctx) - base * 2.2) < 1e-9, "×2.2")
		data.progression.rebirths = 5
		ctx.passes = nil
		local reborn = IncomeTick.rate(data, ctx)
		ctx.passes = e
		t.ok(math.abs(IncomeTick.rate(data, ctx) - reborn * 1.6 / 1.5 * 2) < 1e-9, "Starter toplamsal, 2× Cash her zaman ×2")
		-- luck: pass kategorisi etkin luck'ı ×25 tavanında tutar
		local luck = Boxes.effectiveLuck("cosmic", { skill = 1, food = 2, event = 2, rebirth = 0.5, pass = e.luck }, Boxes.newState())
		t.ok(luck <= Boxes.MAX_LUCK, "×25 tavanı")
		-- luck toplamsal: yetenek 0.5 + pass 0.75 → basic ×2.25 (çarpım olsaydı ×2.625)
		t.ok(math.abs(Boxes.effectiveLuck("basic", { skill = 0.5, pass = 0.75 }, Boxes.newState()) - 2.25) < 1e-9, "luck tabana eklenir")
	end)

	t.test("GameActions: Fast Paws cezbetmeyi kısaltır (en hızlı sınırı aynı), Big Storage depoyu büyütür", function()
		local data, ctx = setup()
		local slow = GameActions.lure(data, ctx)
		ctx.passes = Passes.effects({ fast_paws = true })
		t.ok(math.abs(GameActions.lure(data, ctx) - (slow - 0.3)) < 1e-9, "−0.3 sn")
		data.progression.upgrades.lure_speed = 6
		data.progression.nodes = {}
		t.ok(GameActions.lure(data, ctx) >= Boxes.LURE_FASTEST, "en hızlı sınırı")
		ctx.passes = Passes.effects({ big_storage = true })
		for i = 1, 8 + 50 do
			table.insert(data.cats, { uid = "c" .. i, catId = "persian_white", size = 1, mutation = "none", fuseLevel = 5, friendshipXp = 0, slot = if i <= 8 then i else nil })
		end
		data.onboarding.boxes = 50
		data.cash = 100
		t.ok((GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx)), "ek depoyla açılır")
	end)

	t.test("GameActions: ürün mama verir; grup ödülü gruba üyelikle bir kez 3 Fancy hediye kutusu", function()
		local data, ctx = setup()
		t.ok((GameActions.apply(data, { kind = "useProduct", id = "treat_potion" }, ctx)), "ürün")
		t.eq(data.buffs.food.luck, 1, "mama luck'ı")
		local _, r0 = GameActions.apply(data, { kind = "useProduct", id = "vip" }, ctx)
		t.eq(r0, "not_found", "pass ürün değil")
		local _, r1 = GameActions.apply(data, { kind = "claimGroupGift" }, ctx)
		t.eq(r1, "not_in_group", "grup şartı")
		ctx.inGroup = true
		t.ok((GameActions.apply(data, { kind = "claimGroupGift" }, ctx)), "ödül")
		t.eq(data.giftBoxes.fancy, 3, "3 Fancy")
		local _, r2 = GameActions.apply(data, { kind = "claimGroupGift" }, ctx)
		t.eq(r2, "already_claimed", "bir kez")
		-- hediye kutusu bedava ve cezbetmesiz
		GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx) -- başlangıç kutusu
		for _ = 1, 3 do
			t.ok((GameActions.apply(data, { kind = "openBox", box = "fancy" }, ctx)), "hediye kutusu")
		end
		t.eq(data.giftBoxes.fancy, nil, "bitti")
		t.eq(data.cash, 0, "para harcanmadı")
		local _, r3 = GameActions.apply(data, { kind = "openBox", box = "fancy" }, ctx)
		t.eq(r3, "not_enough_cash", "hediye bitince ücretli")
	end)
end
