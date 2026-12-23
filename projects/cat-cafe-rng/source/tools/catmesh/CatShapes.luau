--!native
-- Kedi parça kütüphanesi: işaretli uzaklık alanları (SDF) + surface nets ile üçgen ağ üretimi.
-- Bu dosya ÜRETİM ARACI; oyuna girmez. Studio'da MCP ile çalıştırılır; çıktılar OBJ'ye yazılıp
-- Studio'nun Import 3D penceresiyle yüklenir (tools/catmesh/build_obj.py).
-- Tüm parçalar kendi eklem noktasına göredir (kafa: kafa merkezi, kulak: kulak tabanı, bacak: kalça,
-- kuyruk: segment kökü). İleri = -Z, yukarı = +Y.
-- Desenler "kabuk" mesh'leridir: taban şeklin 0.012 şişirilmiş hâlinin bir bölgeyle kesişimi.
-- Renk MeshPart.Color ile verilir; böylece tek mesh her tüy rengine boyanır.

local V = Vector3.new
local S = {}

local function smin(a: number, b: number, k: number): number
	local h = math.clamp(0.5 + 0.5 * (b - a) / k, 0, 1)
	return b + (a - b) * h - k * h * (1 - h)
end
local function ellipsoid(p: Vector3, c: Vector3, r: Vector3): number
	local q = (p - c) / r
	local k0 = q.Magnitude
	local k1 = ((p - c) / (r * r)).Magnitude
	if k1 < 1e-6 then
		return -math.min(r.X, r.Y, r.Z)
	end
	return k0 * (k0 - 1) / k1
end
local function capsule(p: Vector3, a: Vector3, b: Vector3, r: number): number
	local pa, ba = p - a, b - a
	local h = math.clamp(pa:Dot(ba) / ba:Dot(ba), 0, 1)
	return (pa - ba * h).Magnitude - r
end
local function roundCone(p: Vector3, a: Vector3, b: Vector3, r1: number, r2: number): number
	local ba = b - a
	local l2 = ba:Dot(ba)
	local rr = r1 - r2
	local a2 = l2 - rr * rr
	local il2 = 1 / l2
	local pa = p - a
	local y = pa:Dot(ba)
	local z = y - l2
	local xv = pa * l2 - ba * y
	local x2 = xv:Dot(xv)
	local y2 = y * y * l2
	local z2 = z * z * l2
	local k = math.sign(rr) * rr * rr * x2
	if math.sign(z) * a2 * z2 > k then
		return math.sqrt(x2 + z2) * il2 - r2
	end
	if math.sign(y) * a2 * y2 < k then
		return math.sqrt(x2 + y2) * il2 - r1
	end
	return (math.sqrt(x2 * a2 * il2) + y * rr) * il2 - r1
end
S.smin, S.ellipsoid, S.capsule, S.roundCone = smin, ellipsoid, capsule, roundCone

-- ── Ölçüler (Windows kuralları: kafa genişliği ≈ gövde uzunluğunun %60–70'i) ──
S.HEAD_SCALE = 0.7
local HS = S.HEAD_SCALE

-- Kafa (kulaksız; kulaklar ayrı parça)
local function headRaw(q: Vector3): number
	local ax = V(math.abs(q.X), q.Y, q.Z)
	local d = ellipsoid(q, Vector3.zero, V(1.22, 0.95, 0.98))
	d = smin(d, ellipsoid(ax, V(0.66, -0.3, -0.28), V(0.58, 0.46, 0.56)), 0.25)
	d = smin(d, ellipsoid(q, V(0, -0.33, -0.83), V(0.38, 0.25, 0.23)), 0.18)
	d = smin(d, ellipsoid(q, V(0, -0.21, -1.03), V(0.09, 0.07, 0.06)), 0.04)
	return d
end
local function head(p: Vector3): number
	return headRaw(p / HS) * HS
end
S.head = head

-- Kulak tabanı kafada (sağ kulak; sol kulak X aynası) ve dışa eğim açısı
S.EAR_BASE = V(0.66, 0.58, 0.02) * HS
S.EAR_TILT = 20.6

-- Kulaklar: yerel +Y boyunca, taban orijinde (kafanın içine gömülü), X'e göre simetrik
local function earShape(L: number, r1: number, r2: number, tuft: boolean)
	return function(p: Vector3): number
		local q = V(p.X, p.Y, p.Z / 0.8)
		local d = roundCone(q, Vector3.zero, V(0, L, 0.04), r1, r2) * 0.8
		if tuft then
			d = smin(d, capsule(p, V(0, L - 0.06, 0.03), V(0, L + 0.16, 0.05), 0.028), 0.03)
		end
		return d
	end
end
S.EARS = {
	normal = { L = 0.54, r1 = 0.29, r2 = 0.07 },
	big = { L = 0.72, r1 = 0.33, r2 = 0.07 },
	small = { L = 0.4, r1 = 0.27, r2 = 0.09 },
	tuft = { L = 0.54, r1 = 0.29, r2 = 0.07, tuft = true },
}

local function torso(p: Vector3): number
	local d = ellipsoid(p, Vector3.zero, V(0.78, 0.68, 1.08))
	d = smin(d, ellipsoid(p, V(0, 0.08, -0.6), V(0.7, 0.66, 0.6)), 0.3)
	d = smin(d, ellipsoid(p, V(0, 0.02, 0.6), V(0.74, 0.64, 0.56)), 0.3)
	return d
end
local function frontLeg(p: Vector3): number
	local d = capsule(p, V(0, 0.05, 0), V(0, -0.74, 0), 0.2)
	return smin(d, ellipsoid(p, V(0, -0.8, -0.07), V(0.24, 0.15, 0.3)), 0.08)
end
local function hindLeg(p: Vector3): number
	local d = ellipsoid(p, V(0, -0.08, 0.02), V(0.28, 0.42, 0.44))
	d = smin(d, capsule(p, V(0, -0.1, 0.08), V(0, -0.74, 0.02), 0.19), 0.15)
	return smin(d, ellipsoid(p, V(0, -0.8, -0.07), V(0.24, 0.15, 0.3)), 0.08)
end
local function tailSeg(p: Vector3): number
	return capsule(p, Vector3.zero, V(0, 0, 0.3), 0.15)
end
local function tailTip(p: Vector3): number
	return smin(capsule(p, Vector3.zero, V(0, 0, 0.22), 0.14), ellipsoid(p, V(0, 0, 0.3), V(0.17, 0.17, 0.2)), 0.1)
end

-- ── Taban parçalar: ad → { sdf, min, max, res, hull (dış çizgi kalınlığı) } ──
S.PARTS = {
	cat_head = { sdf = head, min = V(-1.2, -0.9, -0.95), max = V(1.2, 0.8, 0.8), res = 0.05, hull = 0.03 },
	cat_torso = { sdf = torso, min = V(-0.95, -0.85, -1.3), max = V(0.95, 0.9, 1.3), res = 0.075, hull = 0.035 },
	cat_leg_front = { sdf = frontLeg, min = V(-0.32, -1.02, -0.45), max = V(0.32, 0.3, 0.3), res = 0.05, hull = 0.026 },
	cat_leg_hind = { sdf = hindLeg, min = V(-0.38, -1.02, -0.5), max = V(0.38, 0.42, 0.55), res = 0.05, hull = 0.026 },
	cat_tail_seg = { sdf = tailSeg, min = V(-0.2, -0.2, -0.2), max = V(0.2, 0.2, 0.5), res = 0.045, hull = 0.024 },
	cat_tail_tip = { sdf = tailTip, min = V(-0.22, -0.22, -0.2), max = V(0.22, 0.22, 0.55), res = 0.045, hull = 0.024 },
}
for name, e in S.EARS do
	local L = e.L + (if e.tuft then 0.2 else 0)
	S.PARTS["cat_ear_" .. name] = {
		sdf = earShape(e.L, e.r1, e.r2, e.tuft == true),
		min = V(-e.r1 - 0.08, -e.r1 - 0.08, -e.r1 - 0.08),
		max = V(e.r1 + 0.08, L + 0.1, e.r1 + 0.12),
		res = if e.tuft then 0.018 else 0.025,
		hull = 0.02,
	}
end

-- ── Desen bölgeleri (negatif = bölge içi). Kafa bölgeleri ölçeksiz kafa koordinatında yazılır. ──
local function band(value: number, threshold: number, slope: number): number
	return (threshold - value) * slope
end
local function headRegion(f: (Vector3) -> number)
	return function(p: Vector3): number
		return f(p / HS) * HS
	end
end
local function muzzleRegion(q: Vector3): number
	return math.max((q - V(0, -0.37, -0.85)).Magnitude - 0.5, q.Y + 0.15)
end
local calicoA = { V(-0.7, 0.35, -0.3), V(-0.95, 0.0, 0.2), V(-0.4, 0.7, 0.3) }
local calicoB = { V(0.75, 0.55, 0.35), V(0.3, 0.85, 0.5) }
local function blobs(q: Vector3, centers: { Vector3 }, r: number): number
	local d = math.huge
	for _, c in centers do
		d = math.min(d, (q - c).Magnitude - r)
	end
	return d
end
S.SHELLS = {
	-- kafa
	cat_head_muzzle = { base = "cat_head", region = headRegion(muzzleRegion) },
	cat_head_blaze = { base = "cat_head", region = headRegion(function(q)
		local blaze = math.max(q.Z + 0.55, q.Y - 0.05, math.abs(q.X) - (0.16 + (0.05 - q.Y) * 1.0))
		return math.min(blaze, muzzleRegion(q))
	end) },
	cat_head_tabby = { base = "cat_head", region = headRegion(function(q)
		local ax = math.abs(q.X)
		local forehead = math.max(0.3 - q.Y, q.Z - 0.2, ax - 0.5, band(math.abs(math.sin(q.X * 11)), 0.78, 0.12))
		local cheeks = math.max(1.0 - ax, -0.35 - q.Y, q.Y - 0.1, band(math.sin(q.Y * 16 + 1), 0.65, 0.06))
		local crown = math.max(0.45 - q.Y, -q.Z, band(math.sin(q.Z * 9 + 0.5), 0.55, 0.1))
		return math.min(forehead, cheeks, crown)
	end) },
	cat_head_mask = { base = "cat_head", region = headRegion(function(q)
		return ellipsoid(q, V(0, -0.28, -0.85), V(0.78, 0.62, 0.5))
	end) },
	cat_head_patch_a = { base = "cat_head", region = headRegion(function(q)
		return blobs(q, calicoA, 0.42)
	end) },
	cat_head_patch_b = { base = "cat_head", region = headRegion(function(q)
		return blobs(q, calicoB, 0.4)
	end) },
	cat_head_cap = { base = "cat_head", region = headRegion(function(q)
		return math.max(0.3 - q.Y, q.Z - 0.1 - (q.Y - 0.3) * 1.5)
	end) },
	-- gövde
	cat_torso_bib = { base = "cat_torso", region = function(p)
		return math.max(p.Z + 0.42, p.Y - 0.22)
	end },
	cat_torso_belly = { base = "cat_torso", region = function(p)
		return p.Y + 0.42
	end },
	cat_torso_lower = { base = "cat_torso", region = function(p)
		return p.Y + 0.08 + math.sin(p.Z * 3) * 0.06
	end },
	cat_torso_stripes = { base = "cat_torso", region = function(p)
		return math.max(0.02 - p.Y, band(math.sin(p.Z * 7.5), 0.4, 0.12))
	end },
	cat_torso_spots = { base = "cat_torso", region = function(p)
		local d = math.huge
		for i = 0, 5 do
			for j = -2, 2 do
				local z = -0.95 + i * 0.38 + (j % 2) * 0.19
				local a = j * 0.55
				local c = V(math.sin(a) * 0.82, 0.05 + math.cos(a) * 0.72, z)
				d = math.min(d, (p - c).Magnitude - 0.13)
			end
		end
		return d
	end },
	cat_torso_patch_a = { base = "cat_torso", region = function(p)
		return blobs(p, { V(-0.6, 0.45, -0.3), V(-0.7, 0.2, 0.25), V(-0.3, 0.6, 0.55) }, 0.42)
	end },
	cat_torso_patch_b = { base = "cat_torso", region = function(p)
		return blobs(p, { V(0.55, 0.5, 0.6), V(0.75, 0.1, 0.1), V(0.3, 0.65, -0.55) }, 0.38)
	end },
	-- bacaklar
	cat_leg_front_mitt = { base = "cat_leg_front", region = function(p) return p.Y + 0.62 end },
	cat_leg_front_sock = { base = "cat_leg_front", region = function(p) return p.Y + 0.32 end },
	cat_leg_front_stripes = { base = "cat_leg_front", region = function(p)
		return math.max(-0.55 - p.Y, band(math.sin(p.Y * 11 + 1.2), 0.55, 0.08))
	end },
	cat_leg_hind_mitt = { base = "cat_leg_hind", region = function(p) return p.Y + 0.62 end },
	cat_leg_hind_sock = { base = "cat_leg_hind", region = function(p) return p.Y + 0.32 end },
	cat_leg_hind_stripes = { base = "cat_leg_hind", region = function(p)
		return math.max(-0.55 - p.Y, band(math.sin(p.Y * 11 + 1.2), 0.55, 0.08))
	end },
	-- kuyruk halkası
	cat_tail_seg_ring = { base = "cat_tail_seg", region = function(p)
		return math.abs(p.Z - 0.15) - 0.075
	end },
}
-- iç kulak (pembe): ön yüzde, kenarlardan içeride üçgen bölge
for name, e in S.EARS do
	S.SHELLS["cat_ear_" .. name .. "_inner"] = { base = "cat_ear_" .. name, region = function(p)
		local t = math.clamp(p.Y / e.L, 0, 1)
		local halfWidth = (e.r1 + (e.r2 - e.r1) * t) * 0.62
		return math.max(p.Z + 0.02, math.abs(p.X) - halfWidth, 0.12 - p.Y, p.Y - e.L * 0.86)
	end }
end
S.SHELL_GROW = 0.012

-- Bir kabuğun SDF'si: şişirilmiş taban ∩ bölge
function S.shellSdf(name: string): (Vector3) -> number
	local shell = S.SHELLS[name]
	local base = S.PARTS[shell.base].sdf
	local region = shell.region
	return function(p: Vector3): number
		return math.max(base(p) - S.SHELL_GROW, region(p))
	end
end

-- ── Surface nets ──
local function gradOf(sdf: (Vector3) -> number, p: Vector3): Vector3
	local e = 0.005
	local g = V(sdf(p + V(e, 0, 0)) - sdf(p - V(e, 0, 0)), sdf(p + V(0, e, 0)) - sdf(p - V(0, e, 0)), sdf(p + V(0, 0, e)) - sdf(p - V(0, 0, e)))
	if g.Magnitude < 1e-9 then
		return V(0, 1, 0)
	end
	return g.Unit
end
S.gradOf = gradOf

local CORNERS = { { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 1, 1, 0 }, { 0, 0, 1 }, { 1, 0, 1 }, { 0, 1, 1 }, { 1, 1, 1 } }
local EDGES = { { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 1, 3 }, { 2, 4 }, { 5, 7 }, { 6, 8 }, { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 } }

-- Dönüş: positions {Vector3}, normals {Vector3}, tris { {a,b,c} } (dışa bakan sarılım; invert=true ise içe)
function S.surfaceNets(sdf: (Vector3) -> number, MIN: Vector3, MAX: Vector3, RES: number, invert: boolean?)
	local nx = math.ceil((MAX.X - MIN.X) / RES)
	local ny = math.ceil((MAX.Y - MIN.Y) / RES)
	local nz = math.ceil((MAX.Z - MIN.Z) / RES)
	local field = table.create((nx + 1) * (ny + 1) * (nz + 1))
	local function idx(i, j, k)
		return i + (nx + 1) * (j + (ny + 1) * k) + 1
	end
	for k = 0, nz do
		for j = 0, ny do
			for i = 0, nx do
				field[idx(i, j, k)] = sdf(MIN + V(i, j, k) * RES)
			end
		end
	end
	local cellVert, positions = {}, {}
	local function cidx(i, j, k)
		return i + nx * (j + ny * k) + 1
	end
	local vals = table.create(8)
	for k = 0, nz - 1 do
		for j = 0, ny - 1 do
			for i = 0, nx - 1 do
				local neg, pos = false, false
				for c = 1, 8 do
					local o = CORNERS[c]
					local v = field[idx(i + o[1], j + o[2], k + o[3])]
					vals[c] = v
					if v < 0 then
						neg = true
					else
						pos = true
					end
				end
				if neg and pos then
					local sum, count = Vector3.zero, 0
					for _, e in EDGES do
						local a, b = vals[e[1]], vals[e[2]]
						if (a < 0) ~= (b < 0) then
							local oa, ob = CORNERS[e[1]], CORNERS[e[2]]
							local t = a / (a - b)
							sum += V(oa[1] + (ob[1] - oa[1]) * t, oa[2] + (ob[2] - oa[2]) * t, oa[3] + (ob[3] - oa[3]) * t)
							count += 1
						end
					end
					local p = MIN + (V(i, j, k) + sum / count) * RES
					for _ = 1, 2 do
						p -= gradOf(sdf, p) * sdf(p)
					end
					table.insert(positions, p)
					cellVert[cidx(i, j, k)] = #positions
				end
			end
		end
	end
	local normals = table.create(#positions)
	for i, p in positions do
		normals[i] = gradOf(sdf, p)
	end
	local tris = {}
	local function tri(a, b, c)
		local pa, pb, pc = positions[a], positions[b], positions[c]
		local outward = (pb - pa):Cross(pc - pa):Dot(normals[a] + normals[b] + normals[c]) >= 0
		if outward == (invert == true) then
			b, c = c, b
		end
		table.insert(tris, { a, b, c })
	end
	local function quad(a, b, c, d)
		if a and b and c and d then
			tri(a, b, c)
			tri(a, c, d)
		end
	end
	for k = 1, nz - 1 do
		for j = 1, ny - 1 do
			for i = 0, nx - 1 do
				if (field[idx(i, j, k)] < 0) ~= (field[idx(i + 1, j, k)] < 0) then
					quad(cellVert[cidx(i, j - 1, k - 1)], cellVert[cidx(i, j, k - 1)], cellVert[cidx(i, j, k)], cellVert[cidx(i, j - 1, k)])
				end
			end
		end
	end
	for k = 1, nz - 1 do
		for j = 0, ny - 1 do
			for i = 1, nx - 1 do
				if (field[idx(i, j, k)] < 0) ~= (field[idx(i, j + 1, k)] < 0) then
					quad(cellVert[cidx(i - 1, j, k - 1)], cellVert[cidx(i - 1, j, k)], cellVert[cidx(i, j, k)], cellVert[cidx(i, j, k - 1)])
				end
			end
		end
	end
	for k = 0, nz - 1 do
		for j = 1, ny - 1 do
			for i = 1, nx - 1 do
				if (field[idx(i, j, k)] < 0) ~= (field[idx(i, j, k + 1)] < 0) then
					quad(cellVert[cidx(i - 1, j - 1, k)], cellVert[cidx(i, j - 1, k)], cellVert[cidx(i, j, k)], cellVert[cidx(i - 1, j, k)])
				end
			end
		end
	end
	if invert then
		for i, n in normals do
			normals[i] = -n
		end
	end
	return positions, normals, tris
end

-- Tüm mesh listesi: taban, dış çizgi kabuğu (_hull) ve desen kabukları
function S.meshList(): { string }
	local names = {}
	for name in S.PARTS do
		table.insert(names, name)
		table.insert(names, name .. "_hull")
	end
	for name in S.SHELLS do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

-- Adlandırılmış mesh'in SDF'si, üretim kutusu, çözünürlüğü ve içe dönük olup olmadığı
function S.spec(name: string)
	local hullBase = string.match(name, "^(.+)_hull$")
	if hullBase and S.PARTS[hullBase] then
		local part = S.PARTS[hullBase]
		local w = part.hull
		local pad = V(w + 0.04, w + 0.04, w + 0.04)
		return function(p)
			return part.sdf(p) - w
		end, part.min - pad, part.max + pad, part.res, true
	end
	if S.PARTS[name] then
		local part = S.PARTS[name]
		return part.sdf, part.min, part.max, part.res, false
	end
	local shell = S.SHELLS[name]
	assert(shell, "bilinmeyen mesh: " .. name)
	local base = S.PARTS[shell.base]
	local pad = V(0.03, 0.03, 0.03)
	return S.shellSdf(name), base.min - pad, base.max + pad, base.res, false
end

-- Adlandırılmış mesh'i üret
function S.build(name: string)
	local sdf, MIN, MAX, res, invert = S.spec(name)
	return S.surfaceNets(sdf, MIN, MAX, res, invert)
end

return S
