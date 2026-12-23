--!strict
-- Katalog kedisi → CatRig görünümü (Look): ırka göre şekil ölçekleri, kulak tipi, kuyruk ve desen
-- kabukları; tüy rengine göre renkler. Aynı kimlik her zaman aynı görünür (CatLook hash'i).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CatLook = require(ReplicatedStorage.Shared.CatLook)
local CatRig = require(script.Parent.CatRig)

local CatAppearance = {}

local function rgb(t: { number }?, fallback: Color3): Color3
	if t == nil then
		return fallback
	end
	return Color3.fromRGB(t[1], t[2], t[3])
end

local WHITE = Color3.fromRGB(255, 250, 245)
local PINK = Color3.fromRGB(255, 170, 190)
local NOSE = Color3.fromRGB(240, 120, 145)
local DARK = Color3.fromRGB(48, 44, 56)

-- Irk tanımları. shells: { kabuk adı, renk rolü } — roller: fur, accent, chest, white, dark, patch
type Style = {
	head: Vector3?,
	torso: Vector3?,
	legs: Vector3?,
	ears: string?,
	tail: number?, -- kalınlık
	segments: number?,
	base: string?, -- gövde taban rengi rolü (varsayılan fur)
	points: boolean?, -- kulak, kuyruk ve bacak alt kısmı accent (siyam)
	tipRole: string?,
	ringRole: string?, -- kuyruk halkası
	shells: { { string } },
	eyes: { number }?,
	coat: string, -- temalı kedilerde (tüy rengi yok) kullanılacak varsayılan tüy
}

local SLIM = Vector3.new(0.9, 0.96, 1.05)
local CHUBBY = Vector3.new(1.14, 1.06, 1.0)

CatAppearance.STYLES = {
	Tabby = {
		coat = "orange",
		ringRole = "accent",
		shells = {
			{ "cat_head_tabby", "accent" },
			{ "cat_head_muzzle", "chest" },
			{ "cat_torso_stripes", "accent" },
			{ "cat_torso_bib", "chest" },
			{ "cat_torso_belly", "chest" },
			{ "cat_leg_front_stripes", "accent" },
			{ "cat_leg_hind_stripes", "accent" },
			{ "cat_leg_front_mitt", "chest" },
			{ "cat_leg_hind_mitt", "chest" },
		},
	},
	Tuxedo = {
		coat = "black",
		tipRole = "white",
		shells = {
			{ "cat_head_blaze", "white" },
			{ "cat_torso_bib", "white" },
			{ "cat_torso_belly", "white" },
			{ "cat_leg_front_mitt", "white" },
			{ "cat_leg_hind_mitt", "white" },
		},
	},
	Shorthair = { coat = "gray", shells = { { "cat_head_muzzle", "chest" } } },
	Bicolor = {
		coat = "orange",
		tipRole = "white",
		shells = {
			{ "cat_head_blaze", "white" },
			{ "cat_torso_lower", "white" },
			{ "cat_torso_bib", "white" },
			{ "cat_leg_front_sock", "white" },
			{ "cat_leg_hind_sock", "white" },
		},
	},
	Calico = {
		coat = "orange",
		base = "white",
		tipRole = "patch",
		shells = {
			{ "cat_head_patch_a", "fur" },
			{ "cat_head_patch_b", "patch" },
			{ "cat_torso_patch_a", "fur" },
			{ "cat_torso_patch_b", "patch" },
		},
	},
	Tortie = {
		coat = "orange",
		base = "patch",
		shells = {
			{ "cat_head_patch_a", "fur" },
			{ "cat_torso_patch_a", "fur" },
			{ "cat_torso_patch_b", "fur" },
			{ "cat_head_muzzle", "accent" },
		},
	},
	RussianBlue = { coat = "blue", torso = SLIM, ears = "big", eyes = { 90, 210, 120 }, shells = {} },
	ScottishFold = {
		coat = "gray",
		head = Vector3.new(1.08, 0.97, 1.0),
		torso = CHUBBY,
		ears = "fold",
		shells = { { "cat_head_muzzle", "chest" } },
	},
	Siamese = {
		coat = "cream",
		base = "chest",
		points = true,
		torso = SLIM,
		eyes = { 90, 170, 255 },
		shells = {
			{ "cat_head_mask", "accent" },
			{ "cat_leg_front_sock", "accent" },
			{ "cat_leg_hind_sock", "accent" },
		},
	},
	TurkishVan = { coat = "orange", base = "white", ringRole = "accent", shells = { { "cat_head_cap", "fur" } } },
	Munchkin = {
		coat = "orange",
		torso = CHUBBY,
		legs = Vector3.new(1.05, 0.62, 1.05),
		ears = "normal",
		shells = { { "cat_head_muzzle", "chest" } },
	},
	Persian = {
		coat = "white",
		head = Vector3.new(1.1, 0.95, 0.96),
		torso = CHUBBY,
		ears = "small",
		tail = 1.4,
		shells = {
			{ "cat_head_muzzle", "chest" },
			{ "cat_torso_bib", "chest" },
		},
	},
	MaineCoon = {
		coat = "brown",
		torso = Vector3.new(1.06, 1.05, 1.1),
		ears = "tuft",
		tail = 1.45,
		ringRole = "accent",
		shells = {
			{ "cat_head_tabby", "accent" },
			{ "cat_head_muzzle", "chest" },
			{ "cat_torso_stripes", "accent" },
			{ "cat_torso_bib", "chest" },
			{ "cat_leg_front_mitt", "chest" },
			{ "cat_leg_hind_mitt", "chest" },
		},
	},
	Bengal = {
		coat = "golden",
		torso = SLIM,
		eyes = { 110, 190, 90 },
		ringRole = "accent",
		shells = {
			{ "cat_torso_spots", "accent" },
			{ "cat_head_tabby", "accent" },
			{ "cat_head_muzzle", "chest" },
			{ "cat_torso_belly", "chest" },
		},
	},
	Sphynx = { coat = "cream", torso = SLIM, ears = "big", tail = 0.7, shells = {} },
	Ragdoll = {
		coat = "blue",
		base = "chest",
		points = true,
		tail = 1.35,
		eyes = { 90, 170, 255 },
		shells = {
			{ "cat_head_mask", "accent" },
			{ "cat_torso_bib", "white" },
			{ "cat_leg_front_mitt", "white" },
			{ "cat_leg_hind_mitt", "white" },
		},
	},
	Abyssinian = { coat = "cinnamon", torso = SLIM, ears = "big", shells = { { "cat_head_muzzle", "chest" } } },
	TurkishAngora = { coat = "white", torso = SLIM, tail = 1.4, eyes = { 90, 170, 255 }, shells = {} },
	NorwegianForest = {
		coat = "brown",
		torso = CHUBBY,
		ears = "tuft",
		tail = 1.45,
		ringRole = "accent",
		shells = {
			{ "cat_head_tabby", "accent" },
			{ "cat_head_muzzle", "chest" },
			{ "cat_torso_bib", "chest" },
			{ "cat_torso_belly", "chest" },
		},
	},
	Toyger = {
		coat = "orange",
		ringRole = "accent",
		shells = {
			{ "cat_head_tabby", "accent" },
			{ "cat_torso_stripes", "accent" },
			{ "cat_leg_front_stripes", "accent" },
			{ "cat_leg_hind_stripes", "accent" },
			{ "cat_head_muzzle", "chest" },
		},
	},
	Savannah = {
		coat = "golden",
		torso = SLIM,
		legs = Vector3.new(0.95, 1.12, 0.95),
		ears = "big",
		ringRole = "accent",
		shells = {
			{ "cat_torso_spots", "accent" },
			{ "cat_head_muzzle", "chest" },
		},
	},
} :: { [string]: Style }

-- Katalogdaki COATS tablosu ile aynı değerler (temalı kediler için varsayılan tüy)
local CatCatalog = require(ReplicatedStorage.Shared.CatCatalog)

local IRISES = { { 200, 140, 50 }, { 80, 170, 110 }, { 230, 190, 60 }, { 150, 95, 40 } }

-- cat: CatCatalog.Cat; size: CatSize (0.8–1.6)
function CatAppearance.look(cat: any, size: number?): CatRig.Look
	local visual = cat.visual
	local style = CatAppearance.STYLES[visual.breed] or CatAppearance.STYLES.Shorthair
	local coat = CatCatalog.COATS[style.coat]
	local fur = rgb(visual.fur or coat.fur, Color3.fromRGB(200, 200, 200))
	local accent = rgb(visual.accent or coat.accent, fur:Lerp(Color3.new(0, 0, 0), 0.35))
	local chest = rgb(visual.chest or coat.chest, fur:Lerp(Color3.new(1, 1, 1), 0.6))
	local patch = accent:Lerp(Color3.fromRGB(35, 30, 40), 0.55)
	local roles: { [string]: Color3 } =
		{ fur = fur, accent = accent, chest = chest, white = WHITE, dark = DARK, patch = patch }
	local base = roles[style.base or "fur"]
	local shells = {}
	for _, entry in style.shells do
		table.insert(shells, { name = entry[1], color = roles[entry[2]] })
	end
	local segments = 4
	local tailColors = {}
	for i = 1, segments do
		tailColors[i] = if style.points
			then accent
			elseif style.ringRole and i % 2 == 0 then roles[style.ringRole]
			else base
	end
	if style.ringRole == "accent" and style.base == "white" then
		-- van: kuyruk tamamen renkli
		for i = 1, segments do
			tailColors[i] = fur
		end
	end
	local irisValue = visual.eyes or style.eyes
	local iris = if irisValue
		then rgb(irisValue, Color3.new(1, 1, 1))
		else rgb(IRISES[CatLook.hash(cat.id .. ":iris") % #IRISES + 1], Color3.new(1, 1, 1))
	local outline = base:Lerp(Color3.fromRGB(40, 25, 30), 0.78)
	return {
		size = size or 1,
		headScale = style.head or Vector3.one,
		torsoScale = style.torso or Vector3.one,
		legScale = style.legs or Vector3.one,
		ears = style.ears or "normal",
		tailSegments = style.segments or segments,
		tailThickness = style.tail or 1,
		fur = base,
		earColor = if style.points then accent else nil,
		earInner = PINK,
		nose = NOSE,
		iris = iris,
		outline = outline,
		material = Enum.Material.SmoothPlastic,
		shells = shells,
		tailColors = tailColors,
		tipColor = if style.tipRole then roles[style.tipRole] elseif style.points then accent else nil,
	}
end

return CatAppearance
