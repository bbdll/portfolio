-- S3.4 HudModel: arayüz verisi tam ve metinler Strings'ten; kutular, garanti, görevler, Starter teklifi,
-- askı, basamak; Index sayfaları ve depo sıralaması.
local Boxes = require("../src/shared/Boxes")
local CafeSave = require("../src/shared/CafeSave")
local CatCatalog = require("../src/shared/CatCatalog")
local GameActions = require("../src/shared/GameActions")
local HudModel = require("../src/shared/HudModel")

local NOW = 1_790_000_000

local function started()
	local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
	local ctx = { now = NOW, random = function()
		return 0.37
	end, session = GameActions.newSession(), userId = 9 }
	GameActions.apply(data, { kind = "login" }, ctx)
	GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx)
	return data, ctx
end

return function(t)
	t.test("build: HUD alanları dolu, metinler string, kutular sırasıyla ve Wish en sonda", function()
		local data, ctx = started()
		local hud = HudModel.build(data, ctx)
		for _, key in { "cashText", "rateText", "levelText" } do
			t.eq(type(hud[key]), "string", key)
		end
		t.ok(hud.xpFrac >= 0 and hud.xpFrac <= 1, "xp oranı")
		t.eq(#hud.boxes, #Boxes.BOXES, "kutu kartları")
		t.eq(hud.boxes[1].id, "basic", "ilk kutu")
		t.eq(hud.boxes[1].name, "Basic Box", "ad")
		t.ok(hud.boxes[5].locked and type(hud.boxes[5].lockText) == "string", "Cosmic kilitli")
		t.ok(hud.boxes[#hud.boxes].wish, "Wish en sonda")
		t.ok(hud.boxes[1].luck >= 1, "luck")
		t.ok(not hud.boxes[1].affordable, "para yok")
		t.eq(hud.upgradeReady, false, "yükseltmeye para yok")
		data.cash = 1e12
		t.eq(HudModel.build(data, ctx).upgradeReady, true, "para yetince yükseltme rozeti")
		data.cash = 0
		t.eq(type(hud.nextGuarantee), "table", "garanti var (5. kutu Rare)")
		t.ok(string.find(hud.nextGuarantee.text, "Rare") ~= nil, "garanti metni")
		t.ok(#hud.quests >= 4, "başlangıç + günlük + haftalık görevler")
		for _, q in hud.quests do
			t.eq(type(q.text), "string", "görev metni")
		end
		t.eq(type(hud.starterOffer), "table", "Starter teklifi")
		t.eq(hud.starterOffer.secondsLeft, 48 * 3600, "48 sa")
		t.eq(hud.spaText, nil, "askı yok")
		t.eq(hud.tier.name, "Corner Café", "basamak adı")
		t.eq(hud.decor.score, 3, "başlangıç dekoru")
	end)

	t.test("build: Starter sahibi ya da süre dolunca teklif yok; askı metni; hediye kutusu alınabilir", function()
		local data, ctx = started()
		ctx.owned = { starter_paws = true }
		t.eq(HudModel.build(data, ctx).starterOffer, nil, "sahip")
		ctx.owned = nil
		ctx.now = NOW + 49 * 3600
		t.eq(HudModel.build(data, ctx).starterOffer, nil, "süre doldu")
		table.insert(data.quarantine, { raw = { catId = "x" }, reason = "unknown_cat", at = NOW })
		table.insert(data.quarantine, { raw = { catId = "y" }, reason = "unknown_cat", at = NOW })
		t.eq(HudModel.build(data, ctx).spaText, "2 cats are napping at the Cat Spa", "askı")
		data.giftBoxes.fancy = 1
		local fancy = HudModel.build(data, ctx).boxes[3]
		t.ok(fancy.affordable and fancy.gifts == 1, "hediye kutusu")
	end)

	t.test("index: sayfalar, görülmeyen ??? ve sınırlar", function()
		local data = started()
		local first = HudModel.index(data, 1)
		t.eq(first.total, #CatCatalog.CATS, "toplam")
		t.eq(#first.entries, HudModel.INDEX_PAGE_SIZE, "sayfa boyu")
		local seenOne = false
		for _, e in first.entries do
			if e.seen then
				seenOne = true
				t.ok(e.name ~= "???", "görülen adıyla")
			else
				t.eq(e.name, "???", "görülmeyen")
			end
		end
		t.ok(seenOne or first.owned >= 1, "başlangıç kedisi Index'te")
		t.eq(HudModel.index(data, 999).page, first.pages, "son sayfaya kırpılır")
		t.eq(HudModel.index(data, -5).page, 1, "ilk sayfaya kırpılır")
	end)

	t.test("storage: sıralamalar ve kafe bayrağı", function()
		local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
		table.insert(data.cats, { uid = "c1", catId = "tabby_orange", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
		table.insert(data.cats, { uid = "c2", catId = "prince_persian", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0 })
		table.insert(data.cats, { uid = "c3", catId = "persian_white", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0 })
		local byValue = HudModel.storage(data, "value")
		t.eq(byValue[1].catId, "prince_persian", "değer")
		t.eq(HudModel.storage(data, "newest")[1].uid, "c3", "en yeni")
		t.eq(HudModel.storage(data, "tier")[1].tier, "Legendary", "basamak")
		t.eq(HudModel.storage(data, "bogus")[1].catId, "prince_persian", "bilinmeyen → değer")
		local cafe = 0
		for _, e in byValue do
			if e.inCafe then
				cafe += 1
			end
			t.eq(type(e.name), "string", "ad")
		end
		t.eq(cafe, 1, "kafe bayrağı")
	end)
end
