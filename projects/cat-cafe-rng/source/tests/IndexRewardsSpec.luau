-- S4.5 IndexRewards: basamak tamamlama bonusu, tavan, önbellek güncelliği, gelir entegrasyonu.
local CafeSave = require("../src/shared/CafeSave")
local CatCatalog = require("../src/shared/CatCatalog")
local IncomeTick = require("../src/shared/IncomeTick")
local IndexRewards = require("../src/shared/IndexRewards")

local NOW = 1_790_000_000

return function(t)
	t.test("basamak ilerlemesi ve tamamlama bonusu; Unique ödülsüz; toplam küçük", function()
		local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
		t.eq(IndexRewards.bonus(data), 0, "boş")
		local commons = CatCatalog.ofTier("Common")
		for i = 1, #commons - 1 do
			table.insert(data.index, commons[i].id)
		end
		table.sort(data.index)
		t.eq(IndexRewards.bonus(data), 0, "bir eksik")
		t.eq(IndexRewards.tierProgress(data)[1].owned, #commons - 1, "ilerleme")
		table.insert(data.index, commons[#commons].id) -- aynı liste büyür: önbellek yenilenmeli
		t.eq(IndexRewards.bonus(data), 0.01, "Common tamam")
		t.ok(IndexRewards.tierProgress(data)[1].complete, "tamam bayrağı")
		local total = 0
		for tier, b in IndexRewards.TIER_BONUS do
			t.ok(tier ~= "Unique", "Unique yok")
			total += b
		end
		t.ok(total <= 0.25, "toplam küçük")
	end)

	t.test("gelir: Index bonusu + basamak bonusu Index tavanını (0.50) aşmaz", function()
		local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
		table.insert(data.cats, { uid = "c1", catId = "persian_white", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
		for _, cat in CatCatalog.CATS do
			table.insert(data.index, cat.id)
		end
		table.sort(data.index)
		local ctx = { now = NOW }
		local b = IncomeTick.bonuses(data, ctx)
		t.eq(b.index, 0.5, "tavan")
		data.index = {}
		for _, cat in CatCatalog.ofTier("Common") do
			table.insert(data.index, cat.id)
		end
		table.sort(data.index)
		local b2 = IncomeTick.bonuses(data, ctx)
		local expected = 0.5 * #data.index / #CatCatalog.CATS + 0.01
		t.ok(math.abs(b2.index - expected) < 1e-9, "oran + %1")
	end)
end
