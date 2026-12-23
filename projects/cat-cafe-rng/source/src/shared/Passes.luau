--!strict
-- S3.3 Gamepass, geliştirici ürünü ve grup ödülü etkileri (CLAUDE.md "Monetizasyon", taslak v2 §4).
-- Kurallar: Robux'la rastgele sonuç ve Cash satılmaz; tavanlar aynı (luck ×25, pass luck'ı +0.75
-- kategorisinde). Like ve favori için ödül YOK.
-- Gerçek Roblox kimlikleri Mac tarafında eşleme tablosunda; burada
-- yalnızca kimlik ve etki. Saf modül: Roblox API'si ve require yok.

-- KULLANICI KARARI (sabit, değiştirilemez): pass'ler nerflenmez. Etkileri TABANA eklenir, ayrı
-- çarpan olmaz: gelir taban × (1 + B + pass), luck 1 + yetenek + pass. Tek istisna 2× Cash: adı neyse
-- o, geliri her zaman tam ×2 yapar (en son çarpan; kullanıcı 2026-09-27, toplamsal hâlde 1. gün yalnızca
-- ×1.09 veriyordu). Ekonomi ayarı gerekirse pass değerlerine ve bu kurala dokunulmaz, başka kaldıraçlar kullanılır.

local Passes = {}

Passes.STARTER_WINDOW = 48 * 3600 -- Starter Paws yalnızca firstJoin'den itibaren 48 saat (gerçek sayaç)
Passes.MAX_LUCK = 0.75 -- Boxes.LUCK_CAPS.pass ile aynı; yetenek luck'ıyla aynı toplama eklenir (ayrı çarpan değil)
Passes.MAX_INCOME_BONUS = 0.1 -- Starter peti (+0.10); gelir bonus toplamına eklenir (Income.MAX_PASS_BONUS)
Passes.MAX_INCOME_MULT = 2 -- 2× Cash: gerçek ×2, en son çarpan (IncomeTick.MAX_PASS_MULT)
Passes.MAX_LURE_BONUS = 0.3
Passes.MAX_TIP_MULT = 1.10

export type Effects = {
	luck: number, -- Boxes LuckInput.pass
	incomeBonus: number, -- Income bonus toplamına eklenir (taban × (1 + B + pass))
	incomeMult: number, -- 2× Cash: IncomeTick son çarpanı (tam ×2)
	lureBonus: number, -- cezbetme −sn (en hızlı sınırı aynı)
	storage: number, -- ek depo (mutlak tavan 200)
	tipMult: number, -- bahşiş çarpanı (VIP)
	autoBox: boolean,
	themes: boolean,
	vip: boolean,
	pet: string?, -- özel pet (görsel: Mac)
}
export type Item = {
	id: string,
	kind: string, -- "pass" | "product" | "gift"
	robux: number?,
	effects: { [string]: any }?,
	buff: string?, -- ürün: Quests ödül kimliği (mama)
	boxes: { [string]: number }?, -- hediye kutuları
	cat: string?,
	offsale: boolean?, -- etkisi hazır değil: satılmaz, mağazada görünmez
}

-- Kimlikler altın liste (silinmez, yeniden adlandırılmaz, sadece sona eklenir).
Passes.ITEMS = {
	{ id = "starter_paws", kind = "pass", robux = 29, effects = { luck = 0.25, incomeBonus = 0.10, autoBox = true, pet = "scarf_kitten" } }, -- pet: S5.6 yalnızca bu pakete özel Scarf Kitten (gelir +%40, luck +0.35; Pets.PASS_PETS)
	{ id = "lucky_paws", kind = "pass", robux = 129, effects = { luck = 0.5 } },
	{ id = "fast_paws", kind = "pass", robux = 79, effects = { lureBonus = 0.3 } },
	{ id = "big_storage", kind = "pass", robux = 79, effects = { storage = 50 } },
	{ id = "vip", kind = "pass", robux = 199, effects = { tipMult = 1.10, vip = true } },
	{ id = "cafe_themes", kind = "pass", robux = 49, effects = { themes = true } }, -- My Café'de 10 tema (setCafeTheme)
	{ id = "double_cash", kind = "pass", robux = 149, effects = { incomeMult = 2 } },
	{ id = "treat_snack", kind = "product", robux = 15, buff = "treat_snack" },
	{ id = "treat_potion", kind = "product", robux = 39, buff = "luck_potion" },
	{ id = "customer_call", kind = "product", robux = 25, offsale = true },
	{ id = "group_gift", kind = "gift", boxes = { fancy = 3 }, cat = "group_kitty" },
} :: { Item }

local BY_ID: { [string]: Item } = {}
for _, item in Passes.ITEMS do
	BY_ID[item.id] = item
end

function Passes.item(id: any): Item?
	return if type(id) == "string" then BY_ID[id] else nil
end

-- Sahip olunan pass'lerin toplam etkisi. owned: { [id] = true } (sunucu MarketplaceService'ten).
function Passes.effects(owned: { [string]: boolean }?): Effects
	local e: Effects = { luck = 0, incomeBonus = 0, incomeMult = 1, lureBonus = 0, storage = 0, tipMult = 1, autoBox = false, themes = false, vip = false, pet = nil }
	for id, has in owned or {} do
		local item = BY_ID[id]
		if has == true and item and item.kind == "pass" and item.effects then
			local fx = item.effects
			e.luck += fx.luck or 0
			e.incomeBonus += fx.incomeBonus or 0
			e.incomeMult *= fx.incomeMult or 1
			e.lureBonus += fx.lureBonus or 0
			e.storage += fx.storage or 0
			e.tipMult *= fx.tipMult or 1
			e.autoBox = e.autoBox or fx.autoBox == true
			e.themes = e.themes or fx.themes == true
			e.vip = e.vip or fx.vip == true
			e.pet = e.pet or fx.pet
		end
	end
	e.luck = math.min(e.luck, Passes.MAX_LUCK)
	e.incomeBonus = math.min(e.incomeBonus, Passes.MAX_INCOME_BONUS)
	e.incomeMult = math.min(e.incomeMult, Passes.MAX_INCOME_MULT)
	e.lureBonus = math.min(e.lureBonus, Passes.MAX_LURE_BONUS)
	e.tipMult = math.min(e.tipMult, Passes.MAX_TIP_MULT)
	return e
end

-- Starter Paws teklifinin kalan süresi (sn). Gerçek sayaç: firstJoin + 48 sa; sıfırlama yok.
function Passes.starterRemaining(data: { firstJoin: number }, now: number): number
	return math.max(0, data.firstJoin + Passes.STARTER_WINDOW - now)
end

-- Satın alınabilir mi? reason: "unknown" | "owned" | "expired" | "not_for_sale".
function Passes.canBuy(id: string, data: { firstJoin: number }, now: number, owned: { [string]: boolean }?): (boolean, string?)
	local item = BY_ID[id]
	if not item then
		return false, "unknown"
	end
	if item.kind == "gift" or item.offsale then
		return false, "not_for_sale"
	end
	if item.kind == "pass" and owned and owned[id] then
		return false, "owned"
	end
	if id == "starter_paws" and Passes.starterRemaining(data, now) <= 0 then
		return false, "expired"
	end
	return true, nil
end

return Passes
