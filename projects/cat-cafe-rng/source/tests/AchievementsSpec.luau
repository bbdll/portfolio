-- S4.4 Achievements: altın liste (Quests kimlikleri önce, sıra korunur), istatistikler, tetikleme,
-- GameActions entegrasyonu (rebirth, basamak, Index), adlar Strings'te.
local Achievements = require("../src/shared/Achievements")
local CafeSave = require("../src/shared/CafeSave")
local CatCatalog = require("../src/shared/CatCatalog")
local GameActions = require("../src/shared/GameActions")
local Progression = require("../src/shared/Progression")
local Quests = require("../src/shared/Quests")
local Strings = require("../src/shared/Strings")

local NOW = 1_790_000_000

return function(t)
	t.test("altın liste: Quests başarımları önce ve aynı sırada; kimlikler tekil; adlar Strings'te", function()
		for i, a in Quests.ACHIEVEMENTS do
			t.eq(Achievements.LIST[i].id, a.id, "sıra " .. i)
		end
		local seen = {}
		for _, a in Achievements.LIST do
			t.ok(not seen[a.id], "tekil " .. a.id)
			seen[a.id] = true
			t.ok(Strings.TEXT["achievement_" .. a.id] ~= nil, "ad " .. a.id)
		end
		for _, id in { "boxes_10", "index_25", "index_100", "first_rebirth", "tier_10" } do
			t.ok(seen[id], "yeni " .. id)
		end
		t.ok(Achievements.get("first_rebirth").badge, "rozet adayı")
	end)

	t.test("stats + check: Index yüzdesi Unique hariç; açılmışlar tekrar gelmez", function()
		local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
		local quarter = math.ceil(Achievements.INDEX_TOTAL / 4)
		local n = 0
		for _, cat in CatCatalog.CATS do
			if cat.tier ~= "Unique" and n < quarter then
				table.insert(data.index, cat.id)
				n += 1
			end
		end
		local stats = Achievements.stats(data)
		t.eq(stats.indexPct, 25, "%25")
		local found = Achievements.check(stats, {})
		local ids = {}
		for _, a in found do
			ids[a.id] = true
		end
		t.ok(ids.index_25 and ids.species_10 and ids.species_50, "Index ve tür başarımları")
		t.ok(not ids.index_50, "%50 değil")
		t.eq(#Achievements.check(stats, ids), 0, "tekrar yok")
	end)

	t.test("GameActions: rebirth ve basamak başarımları tetiklenir, ödül ve rozet olayı", function()
		local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
		local ctx = { now = NOW, random = function()
			return 0.5
		end, session = GameActions.newSession() }
		data.cash = Progression.rebirthCost(0)
		local _, _, events = GameActions.apply(data, { kind = "rebirth" }, ctx)
		local badge
		for _, e in events do
			if e.kind == "badge" and e.id == "first_rebirth" then
				badge = e
			end
		end
		t.ok(badge and badge.robloxBadge, "first_rebirth rozeti")
		t.ok(table.find(data.achievements, "first_rebirth") ~= nil, "kayıtta")
		t.eq(data.boxState.starTreats, 250, "ödül")
		data.cash = 1e9
		GameActions.apply(data, { kind = "buyCafeTier" }, ctx)
		GameActions.apply(data, { kind = "buyCafeTier" }, ctx)
		t.ok(table.find(data.achievements, "tier_3") ~= nil, "tier_3")
	end)
end
