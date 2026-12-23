--!strict
-- Kedi kataloğu: 9 nadirlik basamağı ve 300+ kedi. Saf veri (Roblox API'si yok), birim testli.
--
-- KİMLİK KURALI: Her kimlik açık, okunur bileşenlerden kurulur ("tabby_orange", "chef_siamese", "gem_ruby").
-- Sıradan ya da dizinden türetilmez. Kimlik oyuncu kayıtlarında saklanır: bir kimliği asla silme ya da
-- yeniden adlandırma, sadece ekle. tests/CatIdsGolden.luau bu kuralı zorlar.
-- Görünen adlar Strings'ten gelir (Strings.catName); burada sadece kimlik, basamak ve görsel tarif var.
-- Renkler RGB dizileridir (Color3 değil) ki modül saf kalsın.

local CatCatalog = {}

export type Tier = { id: string, oneIn: number?, unique: boolean? } -- oneIn nil: kalan olasılık (Common)
-- unique: bu basamaktaki her kediden oyunun TAMAMINDA yalnızca bir tane olabilir (küresel kayıtla sahiplenilir).

-- Sıralı kontrol en naditen başlar (Odds.rollTier). oneIn taban orandır; luck Rare ve üstünü böler.
CatCatalog.TIERS = {
	{ id = "Common" },
	{ id = "Uncommon", oneIn = 4 },
	{ id = "Rare", oneIn = 20 },
	{ id = "Epic", oneIn = 100 },
	{ id = "Legendary", oneIn = 1250 },
	{ id = "Mythic", oneIn = 10000 },
	{ id = "Secret", oneIn = 100000 },
	{ id = "Divine", oneIn = 1000000 },
	{ id = "Celestial", oneIn = 10000000 },
	{ id = "Unique", oneIn = 5000000000, unique = true }, -- 1/5G (H1); luck'tan etkilenmez: Boxes ayrı zarla dener
} :: { Tier }

export type Visual = {
	breed: string, -- CatModels.BREEDS anahtarı (gövde, desen, kulak vb.)
	fur: { number }?,
	accent: { number }?,
	chest: { number }?,
	eyes: { number }?,
	accessory: string?, -- CatModels.ACCESSORIES anahtarı
	accessoryColor: { number }?,
	special: string?, -- CatModels özel eki
	material: string?, -- "Neon" | "Glass" | "Metal" | "Foil"
}

export type Cat = {
	id: string,
	tier: string,
	nameKey: string, -- Strings anahtarı ya da biçimi
	nameParams: { [string]: string }?, -- biçimli adlar için Strings anahtarları (coat/breed/theme)
	income: number, -- 1. seviye, mutasyonsuz saniyelik gelir
	visual: Visual,
}

-- ── Tüy renkleri (gerçek ırklar için) ─────────────────────────────────

local COATS: { [string]: { fur: { number }, accent: { number }?, chest: { number }?, eyes: { number }? } } = {
	orange = { fur = { 245, 170, 90 }, accent = { 205, 115, 50 }, chest = { 255, 236, 210 } },
	cream = { fur = { 250, 225, 180 }, accent = { 220, 180, 130 }, chest = { 255, 245, 225 } },
	gray = { fur = { 170, 170, 180 }, accent = { 95, 95, 105 }, chest = { 240, 240, 245 } },
	silver = { fur = { 215, 218, 225 }, accent = { 120, 125, 135 }, chest = { 250, 250, 252 } },
	brown = { fur = { 150, 105, 75 }, accent = { 90, 60, 45 }, chest = { 240, 222, 200 } },
	black = { fur = { 42, 38, 48 }, accent = { 20, 18, 24 }, chest = { 42, 38, 48 }, eyes = { 255, 210, 60 } },
	white = { fur = { 255, 252, 248 }, accent = { 230, 225, 225 }, chest = { 255, 252, 248 }, eyes = { 90, 170, 255 } },
	blue = { fur = { 140, 155, 175 }, accent = { 100, 112, 130 }, chest = { 165, 178, 195 }, eyes = { 90, 210, 120 } },
	chocolate = { fur = { 110, 70, 50 }, accent = { 70, 45, 32 }, chest = { 160, 115, 90 } },
	lilac = { fur = { 205, 190, 205 }, accent = { 160, 140, 165 }, chest = { 240, 232, 240 } },
	cinnamon = { fur = { 190, 110, 65 }, accent = { 140, 75, 40 }, chest = { 240, 200, 160 } },
	golden = { fur = { 240, 200, 110 }, accent = { 175, 125, 50 }, chest = { 255, 240, 205 } },
	red = { fur = { 225, 120, 70 }, accent = { 175, 75, 40 }, chest = { 250, 215, 190 } },
	smoke = { fur = { 95, 95, 105 }, accent = { 55, 55, 62 }, chest = { 140, 140, 150 } },
}

-- Gerçek ırklar ve hangi tüy renklerinde bulundukları (kimlik: ırk_renk).
local BREED_COATS = {
	{ breed = "Tabby", tier = "Common", income = 1, coats = { "orange", "gray", "brown", "silver", "cream", "red", "golden", "cinnamon" } },
	{ breed = "Tuxedo", tier = "Common", income = 1, coats = { "black", "gray", "brown", "blue", "chocolate", "lilac" } },
	{ breed = "Shorthair", tier = "Common", income = 1, coats = { "black", "white", "cream", "gray", "orange", "blue", "chocolate", "smoke", "silver", "lilac", "golden", "red" } },
	{ breed = "Bicolor", tier = "Common", income = 1, coats = { "orange", "black", "gray", "brown", "blue", "cream", "lilac", "red", "smoke" } },
	{ breed = "Calico", tier = "Common", income = 1, coats = { "orange", "cream", "brown", "silver", "lilac" } },
	{ breed = "Tortie", tier = "Uncommon", income = 3, coats = { "orange", "cream", "cinnamon", "chocolate", "smoke" } },
	{ breed = "RussianBlue", tier = "Uncommon", income = 3, coats = { "blue", "silver" } },
	{ breed = "ScottishFold", tier = "Uncommon", income = 3, coats = { "gray", "cream", "orange", "white", "lilac", "blue", "silver" } },
	{ breed = "Siamese", tier = "Uncommon", income = 3, coats = { "cream", "lilac", "chocolate", "blue", "red" } },
	{ breed = "TurkishVan", tier = "Uncommon", income = 3, coats = { "orange", "black", "cream", "cinnamon", "red" } },
	{ breed = "Munchkin", tier = "Uncommon", income = 3, coats = { "orange", "gray", "white", "golden", "black", "cream", "lilac" } },
	{ breed = "Persian", tier = "Rare", income = 10, coats = { "white", "cream", "gray", "golden", "chocolate", "smoke", "black", "lilac" } },
	{ breed = "MaineCoon", tier = "Rare", income = 10, coats = { "brown", "silver", "red", "black", "cream", "smoke" } },
	{ breed = "Bengal", tier = "Rare", income = 10, coats = { "golden", "silver", "cinnamon", "brown", "smoke" } },
	{ breed = "Sphynx", tier = "Rare", income = 10, coats = { "cream", "gray", "lilac", "white", "chocolate" } },
	{ breed = "Ragdoll", tier = "Rare", income = 10, coats = { "blue", "lilac", "chocolate", "cream", "silver" } },
	{ breed = "Abyssinian", tier = "Rare", income = 10, coats = { "cinnamon", "red", "blue", "golden" } },
	{ breed = "TurkishAngora", tier = "Rare", income = 10, coats = { "white", "cream", "silver" } },
	{ breed = "NorwegianForest", tier = "Rare", income = 10, coats = { "brown", "silver", "red" } },
	{ breed = "Toyger", tier = "Epic", income = 40, coats = { "orange", "golden", "silver", "red" } },
	{ breed = "Savannah", tier = "Epic", income = 40, coats = { "golden", "silver", "smoke", "brown" } },
}

-- ── Temalı kediler (kimlik: tema_taban) ───────────────────────────────

-- Şapka/meslek kedileri: her aksesuar birkaç tabanla (kimlik: aksesuar_taban)
local HAT_CATS = {
	{ theme = "chef", tier = "Rare", income = 12, accessory = "chefHat", bases = { "Tabby", "Siamese", "Tuxedo", "Persian" } },
	{ theme = "pirate", tier = "Rare", income = 12, accessory = "pirateHat", bases = { "Tabby", "Shorthair", "Calico", "Tuxedo" } },
	{ theme = "wizard", tier = "Epic", income = 45, accessory = "wizardHat", bases = { "Tuxedo", "Persian", "RussianBlue" } },
	{ theme = "witch", tier = "Epic", income = 45, accessory = "witchHat", bases = { "Shorthair", "Calico", "Tortie" } },
	{ theme = "party", tier = "Rare", income = 12, accessory = "partyHat", bases = { "Tabby", "Bicolor", "ScottishFold", "Siamese" } },
	{ theme = "gentleman", tier = "Rare", income = 12, accessory = "topHat", bases = { "Tuxedo", "RussianBlue", "Persian", "Bengal" } },
	{ theme = "artist", tier = "Rare", income = 12, accessory = "beret", bases = { "Tabby", "Siamese", "Calico", "Bicolor" } },
	{ theme = "farmer", tier = "Rare", income = 12, accessory = "strawHat", bases = { "Tabby", "Bicolor", "Munchkin", "Calico" } },
	{ theme = "sporty", tier = "Rare", income = 12, accessory = "cap", bases = { "Shorthair", "Tabby", "Bengal", "Siamese" } },
	{ theme = "knight", tier = "Epic", income = 45, accessory = "knightHelmet", bases = { "Tabby", "MaineCoon", "RussianBlue" } },
	{ theme = "astronaut", tier = "Epic", income = 45, accessory = "spaceHelmet", bases = { "Siamese", "Shorthair", "Tuxedo" } },
	{ theme = "ninja", tier = "Epic", income = 45, accessory = "ninjaBand", bases = { "Shorthair", "Tuxedo", "Bengal" } },
	{ theme = "detective", tier = "Rare", income = 12, accessory = "detectiveHat", bases = { "Tabby", "Siamese", "ScottishFold", "Tuxedo" } },
	{ theme = "dj", tier = "Epic", income = 45, accessory = "headphones", bases = { "Shorthair", "Sphynx", "Bengal" } },
	{ theme = "cool", tier = "Rare", income = 12, accessory = "sunglasses", bases = { "Tabby", "Tuxedo", "Sphynx", "Bengal" } },
	{ theme = "scholar", tier = "Rare", income = 12, accessory = "roundGlasses", bases = { "ScottishFold", "Persian", "Siamese", "RussianBlue" } },
	{ theme = "cozy", tier = "Uncommon", income = 3, accessory = "beanie", bases = { "Tabby", "Calico", "Munchkin", "Siamese" } },
	{ theme = "santa", tier = "Epic", income = 45, accessory = "santaHat", bases = { "Tabby", "Persian", "Bicolor" } },
	{ theme = "bow", tier = "Uncommon", income = 3, accessory = "bigBow", bases = { "Calico", "ScottishFold", "Persian", "Ragdoll", "Munchkin" } },
	{ theme = "flowercrown", tier = "Epic", income = 45, accessory = "flowerCrown", bases = { "Ragdoll", "TurkishAngora", "Persian" } },
	{ theme = "sprout", tier = "Uncommon", income = 3, accessory = "sprout", bases = { "Tabby", "Munchkin", "Bicolor", "Calico" } },
	{ theme = "scarf", tier = "Uncommon", income = 3, accessory = "scarf", bases = { "Tabby", "Shorthair", "RussianBlue", "Persian" } },
	{ theme = "prince", tier = "Legendary", income = 400, accessory = "tiara", bases = { "Persian", "TurkishAngora", "Ragdoll" } },
}

-- Kostümlü kediler (kimlik: kostüm_taban)
local COSTUME_CATS = {
	{ theme = "frog", tier = "Epic", income = 45, accessory = "frogHood", bases = { "Tabby", "Shorthair", "Munchkin" } },
	{ theme = "bunny", tier = "Epic", income = 45, accessory = "bunnyHood", bases = { "Ragdoll", "Persian", "ScottishFold" } },
	{ theme = "bear", tier = "Epic", income = 45, accessory = "bearHood", bases = { "Tabby", "Siamese", "Munchkin" } },
	{ theme = "shark", tier = "Epic", income = 45, accessory = "sharkHood", bases = { "Tuxedo", "Shorthair", "Siamese" } },
	{ theme = "dino", tier = "Epic", income = 45, accessory = "dinoHood", bases = { "Tabby", "Bengal", "Munchkin" } },
	{ theme = "duck", tier = "Epic", income = 45, accessory = "duckHood", bases = { "Calico", "ScottishFold", "Tabby" } },
	{ theme = "panda", tier = "Epic", income = 45, accessory = "pandaHood", bases = { "Shorthair", "Persian", "ScottishFold" } },
	{ theme = "penguin", tier = "Epic", income = 45, accessory = "penguinHood", bases = { "Tuxedo", "Munchkin", "Siamese" } },
	{ theme = "fox", tier = "Epic", income = 45, accessory = "foxHood", bases = { "Tabby", "Abyssinian", "Siamese" } },
	{ theme = "lion", tier = "Legendary", income = 400, accessory = "lionMane", bases = { "Tabby", "MaineCoon" } },
	{ theme = "sheep", tier = "Epic", income = 45, accessory = "sheepHood", bases = { "Shorthair", "ScottishFold", "Munchkin" } },
	{ theme = "cow", tier = "Epic", income = 45, accessory = "cowHood", bases = { "Bicolor", "Munchkin", "ScottishFold" } },
	{ theme = "chick", tier = "Epic", income = 45, accessory = "eggHat", bases = { "Munchkin", "ScottishFold", "Tabby" } },
	{ theme = "bee", tier = "Legendary", income = 400, accessory = "beeSet", bases = { "Tabby", "Munchkin" } },
}

-- Tek kimlikli temalı kediler: yiyecek, çiçek, mücevher, element, uzay, mitolojik, göksel
local UNIQUE_CATS = {
	-- Yiyecek (Legendary)
	{ id = "food_strawberry", tier = "Legendary", income = 420, breed = "Shorthair", fur = { 255, 205, 215 }, accessory = "fruitHat", accessoryColor = { 240, 60, 80 } },
	{ id = "food_blueberry", tier = "Legendary", income = 420, breed = "Shorthair", fur = { 200, 205, 255 }, accessory = "fruitHat", accessoryColor = { 90, 100, 220 } },
	{ id = "food_peach", tier = "Legendary", income = 420, breed = "Persian", fur = { 255, 215, 190 }, accessory = "fruitHat", accessoryColor = { 255, 170, 130 } },
	{ id = "food_lemon", tier = "Legendary", income = 420, breed = "Shorthair", fur = { 255, 245, 190 }, accessory = "fruitHat", accessoryColor = { 255, 225, 70 } },
	{ id = "food_cherry", tier = "Legendary", income = 420, breed = "ScottishFold", fur = { 255, 230, 235 }, accessory = "cherries" },
	{ id = "food_matcha", tier = "Legendary", income = 420, breed = "Persian", fur = { 190, 225, 170 }, accessory = "sprout" },
	{ id = "food_mochi", tier = "Legendary", income = 420, breed = "Munchkin", fur = { 255, 240, 245 }, special = "mochi" },
	{ id = "food_donut", tier = "Legendary", income = 420, breed = "Shorthair", fur = { 225, 175, 120 }, accessory = "donut" },
	{ id = "food_cupcake", tier = "Legendary", income = 420, breed = "Ragdoll", fur = { 255, 225, 235 }, accessory = "cupcake" },
	{ id = "food_boba", tier = "Legendary", income = 420, breed = "Siamese", fur = { 230, 200, 170 }, accessory = "boba" },
	{ id = "food_pudding", tier = "Legendary", income = 420, breed = "Munchkin", fur = { 255, 230, 160 }, accessory = "pudding" },
	{ id = "food_cookie", tier = "Legendary", income = 420, breed = "Tabby", fur = { 215, 165, 110 }, accessory = "cookie" },
	{ id = "food_sushi", tier = "Legendary", income = 420, breed = "Bicolor", fur = { 255, 250, 245 }, accessory = "sushi" },
	{ id = "food_cotton_candy", tier = "Legendary", income = 420, breed = "Persian", fur = { 255, 200, 230 }, special = "cloud" },
	{ id = "food_watermelon", tier = "Legendary", income = 420, breed = "Munchkin", fur = { 255, 215, 220 }, accessory = "fruitHat", accessoryColor = { 80, 190, 90 } },
	{ id = "food_grape", tier = "Legendary", income = 420, breed = "ScottishFold", fur = { 235, 215, 250 }, accessory = "fruitHat", accessoryColor = { 150, 80, 200 } },
	{ id = "food_orange", tier = "Legendary", income = 420, breed = "Tabby", fur = { 255, 220, 170 }, accessory = "fruitHat", accessoryColor = { 255, 150, 40 } },
	{ id = "flower_hibiscus", tier = "Legendary", income = 430, breed = "Bicolor", fur = { 255, 225, 215 }, accessory = "bigFlower", accessoryColor = { 240, 70, 110 } },
	{ id = "flower_orchid", tier = "Legendary", income = 430, breed = "Siamese", fur = { 250, 240, 255 }, accessory = "bigFlower", accessoryColor = { 210, 140, 240 } },
	{ id = "gem_jade", tier = "Mythic", income = 4000, breed = "Shorthair", fur = { 110, 200, 150 }, material = "Glass", special = "crystal" },
	{ id = "gem_onyx", tier = "Mythic", income = 4000, breed = "Shorthair", fur = { 40, 35, 50 }, material = "Glass", special = "crystal" },
	{ id = "gem_rose_quartz", tier = "Mythic", income = 4000, breed = "Persian", fur = { 255, 190, 210 }, material = "Glass", special = "crystal" },
	-- Çiçek (Legendary)
	{ id = "flower_sakura", tier = "Legendary", income = 430, breed = "Ragdoll", fur = { 255, 220, 235 }, special = "sakura" },
	{ id = "flower_sunflower", tier = "Legendary", income = 430, breed = "Tabby", fur = { 250, 215, 120 }, accessory = "bigFlower", accessoryColor = { 255, 210, 50 } },
	{ id = "flower_rose", tier = "Legendary", income = 430, breed = "Persian", fur = { 255, 235, 235 }, accessory = "bigFlower", accessoryColor = { 225, 50, 80 } },
	{ id = "flower_lavender", tier = "Legendary", income = 430, breed = "ScottishFold", fur = { 225, 210, 245 }, accessory = "bigFlower", accessoryColor = { 170, 120, 230 } },
	{ id = "flower_tulip", tier = "Legendary", income = 430, breed = "Siamese", fur = { 255, 240, 230 }, accessory = "bigFlower", accessoryColor = { 255, 120, 160 } },
	{ id = "flower_daisy", tier = "Legendary", income = 430, breed = "Munchkin", fur = { 255, 252, 240 }, accessory = "flowerCrown" },
	{ id = "flower_lotus", tier = "Legendary", income = 430, breed = "TurkishAngora", fur = { 255, 240, 250 }, accessory = "bigFlower", accessoryColor = { 255, 170, 210 } },
	{ id = "flower_clover", tier = "Legendary", income = 430, breed = "Shorthair", fur = { 215, 245, 205 }, accessory = "sprout" },
	-- Mücevher (Mythic)
	{ id = "gem_ruby", tier = "Mythic", income = 4000, breed = "Shorthair", fur = { 235, 60, 90 }, material = "Glass", special = "crystal" },
	{ id = "gem_sapphire", tier = "Mythic", income = 4000, breed = "Shorthair", fur = { 70, 110, 235 }, material = "Glass", special = "crystal" },
	{ id = "gem_emerald", tier = "Mythic", income = 4000, breed = "Shorthair", fur = { 60, 200, 120 }, material = "Glass", special = "crystal" },
	{ id = "gem_amethyst", tier = "Mythic", income = 4000, breed = "Shorthair", fur = { 170, 90, 230 }, material = "Glass", special = "crystal" },
	{ id = "gem_topaz", tier = "Mythic", income = 4000, breed = "Shorthair", fur = { 255, 190, 70 }, material = "Glass", special = "crystal" },
	{ id = "gem_diamond", tier = "Mythic", income = 4000, breed = "Persian", fur = { 220, 245, 255 }, material = "Glass", special = "crystal" },
	{ id = "gem_opal", tier = "Mythic", income = 4000, breed = "Persian", fur = { 245, 235, 255 }, material = "Glass", special = "rainbow" },
	{ id = "gem_pearl", tier = "Mythic", income = 4000, breed = "Ragdoll", fur = { 255, 250, 245 }, material = "Foil", accessory = "tiara" },
	-- Element (Mythic)
	{ id = "element_lava", tier = "Mythic", income = 4200, breed = "Shorthair", fur = { 55, 35, 35 }, special = "lava" },
	{ id = "element_frost", tier = "Mythic", income = 4200, breed = "Persian", fur = { 215, 240, 255 }, special = "ice" },
	{ id = "element_storm", tier = "Mythic", income = 4200, breed = "MaineCoon", fur = { 120, 130, 160 }, special = "storm" },
	{ id = "element_forest", tier = "Mythic", income = 4200, breed = "NorwegianForest", fur = { 120, 170, 100 }, accessory = "flowerCrown", special = "leaves" },
	{ id = "element_ocean", tier = "Mythic", income = 4200, breed = "Ragdoll", fur = { 120, 200, 235 }, special = "bubbles" },
	{ id = "element_sand", tier = "Mythic", income = 4200, breed = "Abyssinian", fur = { 235, 205, 150 }, special = "sand" },
	{ id = "element_shadow", tier = "Mythic", income = 4200, breed = "Shorthair", fur = { 30, 25, 40 }, special = "ghost" },
	{ id = "element_light", tier = "Mythic", income = 4200, breed = "TurkishAngora", fur = { 255, 250, 225 }, material = "Neon" },
	-- Uzay (Secret)
	{ id = "space_galaxy", tier = "Secret", income = 40000, breed = "Persian", fur = { 80, 50, 150 }, material = "Neon", special = "galaxy" },
	{ id = "space_nebula", tier = "Secret", income = 40000, breed = "Ragdoll", fur = { 200, 110, 200 }, material = "Neon", special = "galaxy" },
	{ id = "space_moon", tier = "Secret", income = 40000, breed = "TurkishAngora", fur = { 230, 235, 250 }, accessory = "moonHalo" },
	{ id = "space_sun", tier = "Secret", income = 40000, breed = "MaineCoon", fur = { 255, 200, 90 }, material = "Neon", accessory = "lionMane" },
	{ id = "space_comet", tier = "Secret", income = 40000, breed = "Savannah", fur = { 170, 220, 255 }, special = "comet" },
	{ id = "space_aurora", tier = "Secret", income = 40000, breed = "NorwegianForest", fur = { 150, 240, 210 }, special = "rainbow" },
	{ id = "space_astro_king", tier = "Secret", income = 40000, breed = "Tuxedo", accessory = "spaceHelmet", special = "galaxy" },
	-- Mitolojik (Secret / Divine)
	{ id = "myth_angel", tier = "Secret", income = 42000, breed = "TurkishAngora", fur = { 255, 252, 248 }, accessory = "angelWings" },
	{ id = "myth_devil", tier = "Secret", income = 42000, breed = "Shorthair", fur = { 60, 30, 45 }, special = "devil" },
	{ id = "myth_unicorn", tier = "Secret", income = 42000, breed = "Persian", fur = { 255, 245, 252 }, accessory = "unicornHorn", special = "rainbow" },
	{ id = "myth_fairy", tier = "Secret", income = 42000, breed = "ScottishFold", fur = { 225, 245, 230 }, accessory = "fairyWings" },
	{ id = "myth_mermaid", tier = "Secret", income = 42000, breed = "Ragdoll", fur = { 170, 225, 240 }, accessory = "fishTail" },
	{ id = "myth_vampire", tier = "Secret", income = 42000, breed = "Tuxedo", accessory = "vampireCape" },
	{ id = "myth_dragon", tier = "Divine", income = 400000, breed = "MaineCoon", fur = { 190, 60, 90 }, accessory = "dragonWings", special = "lava" },
	{ id = "myth_phoenix", tier = "Divine", income = 400000, breed = "Abyssinian", fur = { 255, 130, 50 }, accessory = "fireWings", special = "lava" },
	{ id = "myth_kitsune", tier = "Divine", income = 400000, breed = "TurkishAngora", fur = { 255, 240, 225 }, accessory = "nineTails" },
	{ id = "myth_seraph", tier = "Divine", income = 400000, breed = "Persian", fur = { 255, 250, 235 }, accessory = "angelWings", material = "Foil" },
	{ id = "myth_royal_emperor", tier = "Divine", income = 400000, breed = "MaineCoon", fur = { 250, 245, 235 }, special = "royal" },
	-- Göksel (Celestial): en nadir
	{ id = "celestial_starlight", tier = "Celestial", income = 4000000, breed = "TurkishAngora", fur = { 235, 230, 255 }, material = "Neon", special = "galaxy" },
	{ id = "celestial_cosmos_emperor", tier = "Celestial", income = 4000000, breed = "MaineCoon", fur = { 60, 40, 120 }, material = "Neon", special = "royal" },
	{ id = "celestial_eternal_sun", tier = "Celestial", income = 4000000, breed = "Persian", fur = { 255, 230, 150 }, material = "Neon", accessory = "angelWings" },
	-- Tek (Unique): oyunda yalnızca bir tane
	{ id = "unique_pawsocks", tier = "Unique", income = 50000000, breed = "Ragdoll", fur = { 255, 240, 245 }, accessory = "pawsocksHoodie" },
}

-- ── Katalog kurulumu ──────────────────────────────────────────────────

local cats: { Cat } = {}
local byId: { [string]: Cat } = {}
local byTier: { [string]: { Cat } } = {}

local function add(cat: Cat)
	assert(byId[cat.id] == nil, "tekrarlanan kedi kimliği: " .. cat.id)
	table.insert(cats, cat)
	byId[cat.id] = cat
	local list = byTier[cat.tier]
	if list == nil then
		list = {}
		byTier[cat.tier] = list
	end
	table.insert(list, cat)
end

local function lower(s: string): string
	-- "RussianBlue" -> "russianblue"
	return string.lower(s)
end

for _, group in BREED_COATS do
	for _, coatId in group.coats do
		local coat = COATS[coatId]
		assert(coat ~= nil, "bilinmeyen tüy rengi: " .. coatId)
		add({
			id = lower(group.breed) .. "_" .. coatId,
			tier = group.tier,
			nameKey = "cat_name_coat_breed",
			nameParams = { coat = "coat_" .. coatId, breed = "breed_" .. group.breed },
			income = group.income,
			visual = { breed = group.breed, fur = coat.fur, accent = coat.accent, chest = coat.chest, eyes = coat.eyes },
		})
	end
end

for _, list in { HAT_CATS, COSTUME_CATS } do
	for _, group in list do
		for _, base in group.bases do
			add({
				id = group.theme .. "_" .. lower(base),
				tier = group.tier,
				nameKey = "cat_name_theme_breed",
				nameParams = { theme = "theme_" .. group.theme, breed = "breed_" .. base },
				income = group.income,
				visual = { breed = base, accessory = group.accessory },
			})
		end
	end
end

for _, entry in UNIQUE_CATS do
	add({
		id = entry.id,
		tier = entry.tier,
		nameKey = "cat_" .. entry.id,
		income = entry.income,
		visual = {
			breed = entry.breed,
			fur = entry.fur,
			accessory = entry.accessory,
			accessoryColor = entry.accessoryColor,
			special = entry.special,
			material = entry.material,
		},
	})
end

CatCatalog.CATS = cats
CatCatalog.COATS = COATS

function CatCatalog.get(id: any): Cat?
	return if type(id) == "string" then byId[id] else nil
end

function CatCatalog.isKnown(id: any): boolean
	return type(id) == "string" and byId[id] ~= nil
end

function CatCatalog.ofTier(tierId: string): { Cat }
	return byTier[tierId] or {}
end

function CatCatalog.tier(tierId: string): Tier?
	for _, tier in CatCatalog.TIERS do
		if tier.id == tierId then
			return tier
		end
	end
	return nil
end

function CatCatalog.tierIndex(tierId: string): number
	for index, tier in CatCatalog.TIERS do
		if tier.id == tierId then
			return index
		end
	end
	return 0
end

return CatCatalog
