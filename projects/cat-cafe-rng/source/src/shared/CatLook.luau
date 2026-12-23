--!strict
-- Kedinin görünüm özellikleri (poz, vücut, göz, ağız, kuyruk): kimlikten DETERMİNİSTİK seçilir.
-- Aynı kimlik her zaman aynı görünür; güncellemeyle bir kedinin yüzü değişmez (CatLookSpec bunu sabitler).
-- Hash: FNV-1a 32 bit, kendi yazdığımız ve platformdan bağımsız. Seçimler ağırlıklı, tatlılık öncelikli.
-- Saf modül (Roblox API'si yok).

local CatLook = {}

export type Traits = { pose: string, body: string, eyes: string, mouth: string, tail: string }

-- 16777619 = 2^24 + 403: çarpımı iki parçada yaparak double hassasiyetini aşmadan tam 32 bit sonuç.
function CatLook.hash(text: string): number
	local h = 2166136261
	for i = 1, #text do
		h = bit32.bxor(h, string.byte(text, i))
		h = ((h % 256) * 16777216 + h * 403) % 4294967296
	end
	return h
end

-- [0,1) aralığında, kimlik + tuz için sabit değer
function CatLook.unit(text: string, salt: string): number
	return CatLook.hash(text .. ":" .. salt) / 4294967296
end

local function weighted(options: { { any } }, roll: number): string
	local total = 0
	for _, option in options do
		total += option[2]
	end
	local threshold = roll * total
	for _, option in options do
		threshold -= option[2]
		if threshold < 0 then
			return option[1]
		end
	end
	return options[#options][1]
end

-- Irka göre varsayılanlar: gerçek ırkların her biri kendine özgü duruşa sahip.
CatLook.BREED_DEFAULTS = {
	Tabby = { pose = "sit" },
	Tuxedo = { pose = "stand" },
	Shorthair = { pose = "sit" },
	Bicolor = { pose = "loaf" },
	Calico = { pose = "sit" },
	Tortie = { pose = "loaf" },
	RussianBlue = { pose = "stand", body = "slim" },
	ScottishFold = { pose = "sit", body = "chubby" },
	Siamese = { pose = "stand", body = "slim", tail = "long" },
	TurkishVan = { pose = "sit" },
	Munchkin = { pose = "sit", body = "chubby", tail = "bob" },
	Persian = { pose = "loaf", body = "chubby" },
	MaineCoon = { pose = "stand" },
	Bengal = { pose = "stand", body = "slim" },
	Sphynx = { pose = "sit", body = "slim", tail = "thin" },
	Ragdoll = { pose = "sleep" },
	Abyssinian = { pose = "stand", body = "slim", tail = "long" },
	TurkishAngora = { pose = "sit" },
	NorwegianForest = { pose = "loaf", body = "chubby" },
	Toyger = { pose = "stand" },
	Savannah = { pose = "stand", body = "slim", tail = "long" },
} :: { [string]: { pose: string?, body: string?, tail: string? } }

-- Tatlılık öncelikli ağırlıklar (az tatlı seçenekler düşük ağırlıkta)
CatLook.EYES = { { "round", 30 }, { "happy", 25 }, { "sparkle", 22 }, { "wink", 15 }, { "sleepy", 8 } }
CatLook.MOUTHS = { { "w", 30 }, { "blep", 25 }, { "smile", 25 }, { "open", 20 } }
CatLook.TAILS = { { "fluffy", 50 }, { "curly", 25 }, { "long", 15 }, { "bob", 10 } }
-- Aksesuarlı/temalı kediler: şapka ve süs en iyi oturan ve duran kedide görünür
CatLook.THEMED_POSES = { { "sit", 55 }, { "stand", 30 }, { "loaf", 15 } }

-- cat: { id, visual = { breed, accessory?, special? } }
function CatLook.traits(cat: { id: string, visual: { breed: string, accessory: string?, special: string? } }): Traits
	local defaults = CatLook.BREED_DEFAULTS[cat.visual.breed] or {}
	local themed = cat.visual.accessory ~= nil or cat.visual.special ~= nil
	local pose = if themed then weighted(CatLook.THEMED_POSES, CatLook.unit(cat.id, "pose")) else (defaults.pose or "sit")
	local eyes = if pose == "sleep" then "closed" else weighted(CatLook.EYES, CatLook.unit(cat.id, "eyes"))
	local mouth = weighted(CatLook.MOUTHS, CatLook.unit(cat.id, "mouth"))
	local tail = defaults.tail or weighted(CatLook.TAILS, CatLook.unit(cat.id, "tail"))
	return {
		pose = pose,
		body = defaults.body or "normal",
		eyes = eyes,
		mouth = mouth,
		tail = tail,
	}
end

return CatLook
