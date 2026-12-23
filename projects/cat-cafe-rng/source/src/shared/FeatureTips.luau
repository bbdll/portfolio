--!strict
-- Özellik ipuçları (2026-09-30): ilk oturum rehberi (Tutorial) bitince, oyunun diğer bölümleri tam işe yarayacakları
-- anda bir kez tanıtılır. Aynı anda tek ipucu; görülen `settings.tipsSeen`'e yazılır, `settings.showTips` kapalıysa
-- hiçbiri gösterilmez. Saf modül: koşullar yalnızca kayıttan ve HudModel'in verdiği bağlamdan.

local FeatureTips = {}

export type Ctx = { canTier: boolean, dailyReady: boolean }
export type Tip = { id: string, text: string, target: string }

-- Sıra = öncelik. target: "menu:<sol menü adı>" ya da "decorate" (sol alt Decorate düğmesi).
FeatureTips.TIPS = {
	{ id = "daily", text = "tip_daily", target = "menu:Daily" },
	{ id = "cafe_tier", text = "tip_cafe_tier", target = "menu:My Café" },
	{ id = "auto_sell", text = "tip_auto_sell", target = "menu:My Cats" },
	{ id = "pets", text = "tip_pets", target = "menu:Pets" },
	{ id = "decorate", text = "tip_decorate", target = "decorate" },
	{ id = "paw_tree", text = "tip_paw_tree", target = "menu:Paw Tree" },
	{ id = "dress", text = "tip_dress", target = "menu:My Cats" },
	{ id = "travel", text = "tip_travel", target = "menu:Travel" },
} :: { Tip }

FeatureTips.IDS = {} :: { [string]: boolean }
for _, t in FeatureTips.TIPS do
	FeatureTips.IDS[t.id] = true
end

local function storageCount(data: any): number
	local n = 0
	for _, cat in data.cats do
		if cat.slot == nil then
			n += 1
		end
	end
	return n
end

local CONDITIONS: { [string]: (any, Ctx) -> boolean } = {
	daily = function(_data, ctx)
		return ctx.dailyReady
	end,
	cafe_tier = function(_data, ctx)
		return ctx.canTier
	end,
	auto_sell = function(data, _ctx)
		return storageCount(data) >= 20 and #(data.settings.autoSell or {}) == 0
	end,
	pets = function(data, _ctx)
		return #data.pets.owned >= 1 and data.pets.equipped == nil
	end,
	decorate = function(data, _ctx)
		return data.onboarding.boxes >= 12
	end,
	paw_tree = function(data, _ctx)
		return data.diamonds >= 3 and #data.progression.nodes == 0
	end,
	dress = function(data, _ctx)
		return data.onboarding.boxes >= 35
	end,
	travel = function(data, _ctx)
		return data.playSeconds >= 600
	end,
}

-- Şu an gösterilecek ipucu (yoksa nil). Rehber sürerken çağrılmaz (HudModel).
function FeatureTips.next(data: any, ctx: Ctx): Tip?
	if data.settings.showTips == false then
		return nil
	end
	local seen = data.settings.tipsSeen or {}
	for _, tip in FeatureTips.TIPS do
		if not table.find(seen, tip.id) then
			local ok = CONDITIONS[tip.id]
			if ok and ok(data, ctx) then
				return tip
			end
		end
	end
	return nil
end

return FeatureTips
