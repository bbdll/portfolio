--!strict
-- Kedi poz kütüphanesi ve yürüme döngüsü (saf veri/matematik; Roblox API'si yok, testlenebilir).
-- Açılar derece. headPitch: + yukarı bakış; bacak açısı: + pati ileri; tailPitch: - yukarı.
-- "Goofy değil" kuralları (docs/ARASTIRMA.md): baş eğimi ≤ 45°, kuyruk ≤ 0.4 Hz ve ≤ 20°,
-- 4 vuruşlu yürüyüş (sol arka → sol ön → sağ arka → sağ ön), patiler basarken kaymaz.

local CatPoses = {}

CatPoses.MAX_HEAD_TILT = 45
CatPoses.TAIL_HZ = 0.4
CatPoses.TAIL_LAG = 0.08 -- segment başına faz gecikmesi (sn)

local TAIL_UP = { -55, -22, -8, 12, 28 }
local TAIL_SIT = { 40, 35, 10, 0, 0 }
local TAIL_WRAP = { 45, 30, 0, 0, 0 }

CatPoses.POSES = {
	stand = { bodyY = 1.0, tailPitch = TAIL_UP },
	sit = {
		bodyY = 0.74,
		bodyPitch = 36,
		fl = -36,
		fr = -36,
		hl = 52,
		hr = 52,
		headPitch = -28,
		tailPitch = TAIL_SIT,
		tailYaw = { 0, 40, 40, 30, 20 },
	},
	groomFace = {
		bodyY = 0.74,
		bodyPitch = 36,
		fl = -36,
		fr = 118,
		hl = 52,
		hr = 52,
		headPitch = -42,
		headYaw = 16,
		headRoll = -10,
		tongue = true,
		eyesClosed = true,
		tailPitch = TAIL_SIT,
		tailYaw = { 0, 40, 40, 30, 20 },
	},
	groomFlank = {
		bodyY = 0.74,
		bodyPitch = 30,
		bodyRoll = -6,
		fl = -30,
		fr = -30,
		hl = 52,
		hr = 64,
		headPitch = -40,
		headYaw = 45,
		headRoll = 12,
		tongue = true,
		eyesClosed = true,
		tailPitch = TAIL_SIT,
		tailYaw = { 0, -40, -40, -30, -20 },
	},
	loaf = {
		bodyY = 0.52,
		fl = -95,
		fr = -95,
		hl = 95,
		hr = 95,
		headPitch = -4,
		tailPitch = TAIL_WRAP,
		tailYaw = { 0, 55, 45, 35, 25 },
	},
	sleep = {
		bodyY = 0.48,
		bodyRoll = 8,
		fl = -95,
		fr = -95,
		hl = 95,
		hr = 95,
		headPitch = -12,
		headYaw = 25,
		headRoll = 18,
		eyesClosed = true,
		earsBack = 12,
		tailPitch = TAIL_WRAP,
		tailYaw = { 0, 60, 55, 45, 35 },
	},
	stretch = {
		bodyY = 1.0,
		bodyPitch = -18,
		fl = 72,
		fr = 72,
		hl = 18,
		hr = 18,
		headPitch = 22,
		tailPitch = { -70, -20, 0, 10, 20 },
	},
	lookUp = {
		bodyY = 0.74,
		bodyPitch = 36,
		fl = -36,
		fr = -36,
		hl = 52,
		hr = 52,
		headPitch = 8,
		headYaw = -20,
		tailPitch = TAIL_SIT,
		tailYaw = { 0, 40, 40, 30, 20 },
	},
} :: { [string]: { [string]: any } }

-- ── 4 vuruşlu yürüyüş ──
CatPoses.GAIT_HZ = 1.3
CatPoses.STANCE = 0.72 -- döngünün pati yerde geçen oranı
CatPoses.STRIDE_ANGLE = 22
CatPoses.LEG_LENGTH = 0.95 -- kalçadan pati tabanına (birim uzay)
local LEG_PHASE = { hl = 0, fl = 0.25, hr = 0.5, fr = 0.75 }

-- Patilerin kaymaması için gereken ilerleme hızı (birim uzay stud/sn; bacak ölçeğiyle çarpılır)
function CatPoses.walkSpeed(legScale: number?): number
	local reach = 2 * CatPoses.LEG_LENGTH * (legScale or 1) * math.sin(math.rad(CatPoses.STRIDE_ANGLE))
	return reach / (CatPoses.STANCE / CatPoses.GAIT_HZ)
end

-- t: saniye. Dönüş: yürüme pozu (walking = true; kafa CatRig'de sabitlenir)
function CatPoses.gait(t: number): { [string]: any }
	local amp = CatPoses.STRIDE_ANGLE
	local pose: { [string]: any } = { bodyY = 1.0, walking = true, lift = {}, tailPitch = { -48, -20, -6, 12, 26 } }
	for leg, offset in LEG_PHASE do
		local u = (t * CatPoses.GAIT_HZ - offset) % 1
		if u < CatPoses.STANCE then
			pose[leg] = amp - 2 * amp * (u / CatPoses.STANCE)
			pose.lift[leg] = 0
		else
			local s = (u - CatPoses.STANCE) / (1 - CatPoses.STANCE)
			pose[leg] = -amp + 2 * amp * (1 - math.cos(s * math.pi)) / 2
			pose.lift[leg] = math.sin(s * math.pi) * 0.13
		end
	end
	pose.tailYaw = CatPoses.tailSway(t, 1)
	pose.headYaw = math.sin(t * 0.5 * 2 * math.pi) * 4
	return pose
end

-- Kuyruk sallanması: 0.4 Hz, segment başına gecikme, uca doğru artan genlik (≤ 16°)
function CatPoses.tailSway(t: number, strength: number): { number }
	local yaw = {}
	for i = 1, 5 do
		yaw[i] = math.sin((t - (i - 1) * CatPoses.TAIL_LAG) * CatPoses.TAIL_HZ * 2 * math.pi) * (6 + i * 2) * strength
	end
	return yaw
end

-- İki poz arasında yumuşak geçiş (0..1, ease-in-out). Sayılar ve sayı dizileri harmanlanır;
-- boolean'lar yarı yolda değişir.
function CatPoses.blend(a: { [string]: any }, b: { [string]: any }, alpha: number): { [string]: any }
	local e = alpha * alpha * (3 - 2 * alpha)
	local out: { [string]: any } = {}
	local keys: { [string]: boolean } = {}
	for key in a do
		keys[key] = true
	end
	for key in b do
		keys[key] = true
	end
	for key in keys do
		local va, vb = a[key], b[key]
		if type(va) == "number" or type(vb) == "number" then
			local x, y = (va or 0) :: number, (vb or 0) :: number
			out[key] = x + (y - x) * e
		elseif type(va) == "table" or type(vb) == "table" then
			local ta, tb = (va or {}) :: { [any]: number }, (vb or {}) :: { [any]: number }
			local merged: { [any]: number } = {}
			for k2 in ta do
				merged[k2] = 0
			end
			for k2 in tb do
				merged[k2] = 0
			end
			for k2 in merged do
				local x, y = ta[k2] or 0, tb[k2] or 0
				merged[k2] = x + (y - x) * e
			end
			out[key] = merged
		else
			out[key] = if e < 0.5 then va else vb
		end
	end
	return out
end

return CatPoses
