--!strict
-- Kafe kedisi davranış çizelgesi: kedinin t anında ne yaptığı kafe tohumu + kedi listesi + zamandan
-- DETERMİNİSTİK hesaplanır. Sunucu ve tüm istemciler aynı sonucu bulur; ağ trafiği yok.
-- Tasarım: docs/tasarim/CatBehavior.md, denetim şartları D1–D8: docs/DENETIM.md.
--
-- Zaman 600 sn'lik bloklara bölünür. Önceki blokta liste değişikliği yoksa blok, hash'ten türeyen
-- "çapa"lardan başlar (O(1), başa dönüş yok); varsa önceki bloğun gerçek bitiş durumundan devam eder.
-- Kedi başına segment: { state, fromX, fromZ, toX, toZ, t0, t1 } (+ poiId, poiKind, y, cut).
-- Saf modül: Roblox API'si ve require yok. Rastgelelik 32 bit hash + xorshift, trigonometri yok.

local CatBehavior = {}

CatBehavior.BLOCK_SECONDS = 600
CatBehavior.MAX_WALK_FRACTION = 0.30
CatBehavior.WALK_SPEED = 1.5 -- stud/sn (D1: boy 1.0'da patiler ≈1.29'da kaymıyor)
CatBehavior.MAX_LEG_STUDS = 12 -- tek yürüyüş segmenti ≤ 8 sn
CatBehavior.CAT_RADIUS = 0.8 -- engel payı (D3)
CatBehavior.MIN_SPACING = 2 -- çapa/hedef aralığı (D5)
CatBehavior.MAX_POI_TRIP = 20 -- POI'ye en fazla bu kadar yol (stud); uzaktakiler dolaşırken yaklaşınca
CatBehavior.STRETCH_AFTER_SLEEP = 0.7

-- Kimlikler sabit: silinmez, yeniden adlandırılmaz (CatBehaviorSpec altın liste).
CatBehavior.STATES = { "sleep", "loaf", "sit", "walk", "groomFace", "groomFlank", "stretch", "poi", "leave" }
CatBehavior.POI_KINDS = { "cushion", "bowl", "window", "yarn", "box", "scratcher", "tree", "heater", "lap" }
CatBehavior.TIMED_POI_WEIGHT = 3 -- müşteri masası (lap) kedileri çeker: seçilme ağırlığı

-- Zaman bütçesi (pay = toplam kedi-zamanındaki hedef oran; süre sn). groom = groomFace + groomFlank.
CatBehavior.BUDGET = {
	sleep = { share = 0.22, min = 40, max = 120 },
	loaf = { share = 0.22, min = 15, max = 45 },
	sit = { share = 0.18, min = 8, max = 20 },
	walk = { share = 0.14, min = 3, max = 8 },
	groom = { share = 0.10, min = 6, max = 12 },
	poi = { share = 0.10, min = 10, max = 20 },
	stretch = { share = 0.04, min = 2, max = 4 },
}

export type PoiKind = "cushion" | "bowl" | "window" | "yarn" | "box" | "scratcher" | "tree" | "heater" | "lap"
export type State = "sleep" | "loaf" | "sit" | "walk" | "groomFace" | "groomFlank" | "stretch" | "poi" | "leave"
export type Poi = {
	id: string,
	kind: PoiKind,
	x: number,
	z: number,
	y: number?,
	capacity: number,
	approachX: number?,
	approachZ: number?,
}
export type Rect = { minX: number, maxX: number, minZ: number, maxZ: number }
export type Point = { x: number, z: number }
export type Cafe = {
	seed: number,
	catIds: { string }?,
	history: { { t: number, catIds: { string } } }?,
	pois: { Poi }?,
	obstacles: { Rect }?,
	bounds: Rect,
	entrance: Point?,
	-- S1.1c: zaman pencereli POI'ler (ör. CafeCustomers.lapPois: müşteri oturduğu sürece masadaki "lap").
	-- Blok simülasyonu yalnızca kendi bloğuyla çakışanları kullanır; fazlası sonucu değiştirmez.
	-- Çağıran en az [t − 1 sa, t + 10 dk] aralığındakileri vermeli (liste değişikliği zincirleri için).
	timedPois: { TimedPoi }?,
}
export type TimedPoi = { poi: Poi, t0: number, t1: number }
export type Segment = {
	state: State,
	poiId: string?,
	poiKind: PoiKind?,
	y: number?,
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
	t0: number,
	t1: number,
	cut: boolean?, -- blok sonu/tavan beklemesi yüzünden normal süre aralığının dışında kısaltılmış
}

local ANCHOR_MIN_DURATION = 30
local ANCHOR_MIN_SIDE = 15 -- çapa segmenti sınırın iki yanında da en az bu kadar sürer
local MIN_ACTIVITY = 2
local ENDGAME_SLACK = 5 -- çapaya bu kadar erken varmayı hedefle (tavan beklemesine pay)
local CONTROL_GAIN = 3
local NODE_OFFSET = 0.05 -- köşe düğümleri engel payının bu kadar dışında
local EPS = 1e-9
local TWO32 = 4294967296

---------------------------------------------------------------------------------------------------
-- Hash ve rastgelelik (CatLook.hash ile aynı FNV-1a; require yok diye burada)

local function fnvByte(h: number, byte: number): number
	h = bit32.bxor(h, byte)
	return ((h % 256) * 16777216 + h * 403) % TWO32
end

local function hashString(h: number, text: string): number
	for i = 1, #text do
		h = fnvByte(h, string.byte(text, i))
	end
	return fnvByte(h, 0)
end

-- Tam sayıyı (negatif ve 2^32 üstü dahil) 8 bayt olarak karıştırır.
local function hashInt(h: number, n: number): number
	n = math.floor(n)
	local lo = n % TWO32
	local hi = math.floor(n / TWO32) % TWO32
	for _, word in { lo, hi } do
		for _ = 1, 4 do
			h = fnvByte(h, word % 256)
			word = math.floor(word / 256)
		end
	end
	return h
end

local FNV_OFFSET = 2166136261

local function nonZero(h: number): number
	return if h == 0 then 0x9E3779B9 else h
end

-- xorshift32; durum kedi kaydında sayı olarak tutulur.
type Rng = { s: number }

local function nextUnit(rng: Rng): number
	local s = rng.s
	s = bit32.bxor(s, bit32.lshift(s, 13))
	s = bit32.bxor(s, bit32.rshift(s, 17))
	s = bit32.bxor(s, bit32.lshift(s, 5))
	rng.s = s
	return s / TWO32
end

local function uniform(rng: Rng, low: number, high: number): number
	return low + (high - low) * nextUnit(rng)
end

function CatBehavior.seedFromUserId(userId: number): number
	-- D6: tohum sadece sahibin UserId'sinden; plot numarası katılmaz.
	return hashInt(hashString(FNV_OFFSET, "kedi-kafe"), userId)
end

---------------------------------------------------------------------------------------------------
-- Geometri

local function inside(r: Rect, x: number, z: number): boolean
	return x > r.minX and x < r.maxX and z > r.minZ and z < r.maxZ
end

local function inBounds(b: Rect, x: number, z: number): boolean
	return x >= b.minX and x <= b.maxX and z >= b.minZ and z <= b.maxZ
end

-- Doğru parçası dikdörtgenin İÇİNDEN geçiyor mu (kenara değmek sayılmaz). Slab yöntemi.
local function segmentHits(r: Rect, ax: number, az: number, bx: number, bz: number): boolean
	local lo, hi = 0, 1
	local dx, dz = bx - ax, bz - az
	if math.abs(dx) < EPS then
		if ax <= r.minX or ax >= r.maxX then
			return false
		end
	else
		local ta, tb = (r.minX - ax) / dx, (r.maxX - ax) / dx
		if ta > tb then
			ta, tb = tb, ta
		end
		lo, hi = math.max(lo, ta), math.min(hi, tb)
		if lo >= hi then
			return false
		end
	end
	if math.abs(dz) < EPS then
		if az <= r.minZ or az >= r.maxZ then
			return false
		end
	else
		local ta, tb = (r.minZ - az) / dz, (r.maxZ - az) / dz
		if ta > tb then
			ta, tb = tb, ta
		end
		lo, hi = math.max(lo, ta), math.min(hi, tb)
	end
	return lo < hi
end

local function dist(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = bx - ax, bz - az
	return math.sqrt(dx * dx + dz * dz)
end

---------------------------------------------------------------------------------------------------
-- Kafe bağlamı (doğrulanmış yerleşim + görünürlük grafiği + blok önbelleği)

type HistoryEntry = { t: number, ids: { string }, set: { [string]: boolean } }
type NormPoi = {
	id: string,
	kind: PoiKind,
	x: number,
	z: number,
	y: number?,
	capacity: number,
	ax: number,
	az: number,
	t0: number?, -- zaman pencereli POI (S1.1c)
	t1: number?,
}
type Anchor = { x: number, z: number, state: State, pre: number, post: number }

type Context = {
	seed: number,
	bounds: Rect,
	walls: { Rect }, -- CAT_RADIUS kadar büyütülmüş engeller
	pois: { NormPoi },
	entrance: Point,
	history: { HistoryEntry },
	nodes: { Point },
	visible: { { boolean } },
	lookahead: number,
	blocks: { [number]: any },
	blockCount: number,
	anchors: { [string]: { [string]: Anchor } },
	timed: { NormPoi }, -- son çağrıdaki zaman pencereli POI'ler (t0 sıralı)
	skippedTimed: number, -- yaklaşma noktası engelde olduğu için atlananlar (tanı)
}

local KIND_SET: { [string]: boolean } = {}
for _, kind in CatBehavior.POI_KINDS do
	KIND_SET[kind] = true
end

local function blocked(ctx: Context, x: number, z: number): boolean
	for _, wall in ctx.walls do
		if inside(wall, x, z) then
			return true
		end
	end
	return false
end

local function clear(ctx: Context, ax: number, az: number, bx: number, bz: number): boolean
	for _, wall in ctx.walls do
		if segmentHits(wall, ax, az, bx, bz) then
			return false
		end
	end
	return true
end

local function sortedCopy(ids: { string }): { string }
	local copy = table.clone(ids)
	table.sort(copy)
	return copy
end

local function fmt(n: number?): string
	return if n == nil then "_" else string.format("%.17g", n)
end

local function cacheKey(cafe: Cafe): string
	local parts = { fmt(cafe.seed) }
	local b = cafe.bounds
	table.insert(parts, table.concat({ fmt(b.minX), fmt(b.maxX), fmt(b.minZ), fmt(b.maxZ) }, ","))
	local e = cafe.entrance
	table.insert(parts, if e then fmt(e.x) .. "," .. fmt(e.z) else "_")
	for _, p in cafe.pois or {} do
		table.insert(
			parts,
			table.concat({ p.id, p.kind, fmt(p.x), fmt(p.z), fmt(p.y), fmt(p.capacity), fmt(p.approachX), fmt(p.approachZ) }, ",")
		)
	end
	table.insert(parts, "|")
	for _, o in cafe.obstacles or {} do
		table.insert(parts, table.concat({ fmt(o.minX), fmt(o.maxX), fmt(o.minZ), fmt(o.maxZ) }, ","))
	end
	table.insert(parts, "|")
	if cafe.history then
		for _, entry in cafe.history do
			table.insert(parts, fmt(entry.t) .. ":" .. table.concat(sortedCopy(entry.catIds), ","))
		end
	else
		table.insert(parts, table.concat(sortedCopy(cafe.catIds or {}), ","))
	end
	return table.concat(parts, ";")
end

local function buildContext(cafe: Cafe): Context
	local b = cafe.bounds
	assert(b.maxX > b.minX and b.maxZ > b.minZ, "CatBehavior: bounds geçersiz")
	local r = CatBehavior.CAT_RADIUS
	local walls: { Rect } = {}
	for _, o in cafe.obstacles or {} do
		table.insert(walls, { minX = o.minX - r, maxX = o.maxX + r, minZ = o.minZ - r, maxZ = o.maxZ + r })
	end

	local ctx: Context = {
		seed = cafe.seed,
		bounds = b,
		walls = walls,
		pois = {},
		entrance = cafe.entrance or { x = (b.minX + b.maxX) / 2, z = b.minZ },
		history = {},
		nodes = {},
		visible = {},
		lookahead = 0,
		timed = {},
		skippedTimed = 0,
		blocks = {},
		blockCount = 0,
		anchors = {},
	}
	assert(not blocked(ctx, ctx.entrance.x, ctx.entrance.z), "CatBehavior: giriş noktası engel içinde")

	-- POI'ler (D3/D4): tür listeden, yaklaşma noktası engel dışında; sıra kimliğe göre.
	local seen: { [string]: boolean } = {}
	for _, p in cafe.pois or {} do
		assert(KIND_SET[p.kind], "CatBehavior: bilinmeyen POI türü " .. tostring(p.kind))
		assert(not seen[p.id], "CatBehavior: POI kimliği tekrar ediyor " .. p.id)
		seen[p.id] = true
		local ax, az = p.approachX or p.x, p.approachZ or p.z
		assert(not blocked(ctx, ax, az), "CatBehavior: POI yaklaşma noktası engel içinde " .. p.id)
		table.insert(ctx.pois, {
			id = p.id,
			kind = p.kind,
			x = p.x,
			z = p.z,
			y = p.y,
			capacity = math.max(0, math.floor(p.capacity)),
			ax = ax,
			az = az,
		})
	end
	table.sort(ctx.pois, function(a, c)
		return a.id < c.id
	end)

	-- Kedi listesi geçmişi (D2). Geçmiş yoksa catIds baştan beri geçerli sayılır.
	local raw = cafe.history or { { t = -math.huge, catIds = cafe.catIds or {} } }
	local lastT = -math.huge
	for _, entry in raw do
		assert(entry.t >= lastT, "CatBehavior: history zaman sıralı olmalı")
		lastT = entry.t
		local set = {}
		for _, id in entry.catIds do
			set[id] = true
		end
		table.insert(ctx.history, { t = entry.t, ids = sortedCopy(entry.catIds), set = set })
	end

	-- Görünürlük grafiği: engel köşeleri (payın biraz dışında), sınır içinde ve başka engelde değil.
	for _, wall in walls do
		for _, corner in {
			{ wall.minX - NODE_OFFSET, wall.minZ - NODE_OFFSET },
			{ wall.maxX + NODE_OFFSET, wall.minZ - NODE_OFFSET },
			{ wall.minX - NODE_OFFSET, wall.maxZ + NODE_OFFSET },
			{ wall.maxX + NODE_OFFSET, wall.maxZ + NODE_OFFSET },
		} do
			local x, z = corner[1], corner[2]
			if inBounds(b, x, z) and not blocked(ctx, x, z) then
				table.insert(ctx.nodes, { x = x, z = z })
			end
		end
	end
	for i, a in ctx.nodes do
		ctx.visible[i] = {}
		for j, c in ctx.nodes do
			ctx.visible[i][j] = i ~= j and clear(ctx, a.x, a.z, c.x, c.z)
		end
	end

	-- Blok sonuna ne kadar önceden bakılır: en uzun etkinlik + POI yolu + en kötü dönüş yolu.
	local diagonal = dist(b.minX, b.minZ, b.maxX, b.maxZ)
	ctx.lookahead = CatBehavior.BUDGET.sleep.max
		+ CatBehavior.BUDGET.poi.max
		+ (CatBehavior.MAX_POI_TRIP + diagonal * 2) / CatBehavior.WALK_SPEED
		+ 10
	return ctx
end

-- Yol: düz görünüyorsa tek nokta; değilse köşe grafiğinde Dijkstra. Dönen liste başlangıcı içermez.
local function findPath(ctx: Context, ax: number, az: number, bx: number, bz: number): { Point }?
	if clear(ctx, ax, az, bx, bz) then
		return { { x = bx, z = bz } }
	end
	local nodes = ctx.nodes
	local n = #nodes
	if n == 0 then
		return nil
	end
	local best: { number } = {}
	local prev: { number } = {}
	local done: { boolean } = {}
	for i = 1, n do
		local node = nodes[i]
		best[i] = if clear(ctx, ax, az, node.x, node.z) then dist(ax, az, node.x, node.z) else math.huge
		prev[i] = 0
		done[i] = false
	end
	local goalCost, goalPrev = math.huge, 0
	while true do
		local u, uCost = 0, math.huge
		for i = 1, n do
			if not done[i] and best[i] < uCost then
				u, uCost = i, best[i]
			end
		end
		if u == 0 or uCost >= goalCost then
			break
		end
		done[u] = true
		local node = nodes[u]
		if clear(ctx, node.x, node.z, bx, bz) then
			local cost = uCost + dist(node.x, node.z, bx, bz)
			if cost < goalCost then
				goalCost, goalPrev = cost, u
			end
		end
		for v = 1, n do
			if not done[v] and ctx.visible[u][v] then
				local cost = uCost + dist(node.x, node.z, nodes[v].x, nodes[v].z)
				if cost < best[v] then
					best[v], prev[v] = cost, u
				end
			end
		end
	end
	if goalPrev == 0 then
		return nil
	end
	local points: { Point } = { { x = bx, z = bz } }
	local cursor = goalPrev
	while cursor ~= 0 do
		table.insert(points, 1, { x = nodes[cursor].x, z = nodes[cursor].z })
		cursor = prev[cursor]
	end
	return points
end

local function pathLength(ax: number, az: number, points: { Point }): number
	local total, x, z = 0, ax, az
	for _, p in points do
		total += dist(x, z, p.x, p.z)
		x, z = p.x, p.z
	end
	return total
end

---------------------------------------------------------------------------------------------------
-- Çapalar (blok sınırında kedinin yeri ve durumu; sadece hash'ten)

local function anchorsFor(ctx: Context, ids: { string }, boundary: number): { [string]: Anchor }
	local key = fmt(boundary) .. ":" .. table.concat(ids, ",")
	local cached = ctx.anchors[key]
	if cached then
		return cached
	end
	local b = ctx.bounds
	local result: { [string]: Anchor } = {}
	local placed: { Point } = {}
	local spacing = CatBehavior.MIN_SPACING
	for _, id in ids do
		local base = hashInt(hashString(hashInt(FNV_OFFSET, ctx.seed), id), boundary)
		local chosen: Point? = nil
		local fallback: Point? = nil
		for k = 0, 63 do
			-- D5: çakışırsa sıradaki hash (k = 1, 2, …); sadece çakışan kedi etkilenir.
			local rng = { s = nonZero(hashInt(base, k)) }
			local x = uniform(rng, b.minX, b.maxX)
			local z = uniform(rng, b.minZ, b.maxZ)
			if not blocked(ctx, x, z) then
				fallback = fallback or { x = x, z = z }
				local ok = true
				for _, p in ctx.pois do
					if dist(x, z, p.x, p.z) < spacing or dist(x, z, p.ax, p.az) < spacing then
						ok = false
						break
					end
				end
				if ok then
					for _, other in placed do
						if dist(x, z, other.x, other.z) < spacing then
							ok = false
							break
						end
					end
				end
				if ok then
					chosen = { x = x, z = z }
					break
				end
			end
		end
		local spot = chosen or fallback or { x = ctx.entrance.x, z = ctx.entrance.z }
		table.insert(placed, spot)

		local rng = { s = nonZero(hashInt(base, 1000)) }
		local sleep, loaf = CatBehavior.BUDGET.sleep, CatBehavior.BUDGET.loaf
		local isSleep = nextUnit(rng) < sleep.share / (sleep.share + loaf.share)
		local range = if isSleep then sleep else loaf
		local duration = uniform(rng, math.max(range.min, ANCHOR_MIN_DURATION), range.max)
		local pre = ANCHOR_MIN_SIDE + (duration - 2 * ANCHOR_MIN_SIDE) * nextUnit(rng)
		result[id] = {
			x = spot.x,
			z = spot.z,
			state = if isSleep then "sleep" else "loaf",
			pre = pre,
			post = duration - pre,
		}
	end
	ctx.anchors[key] = result
	return result
end

local function rosterBefore(ctx: Context, t: number): HistoryEntry?
	local found: HistoryEntry? = nil
	for _, entry in ctx.history do
		if entry.t < t then
			found = entry
		else
			break
		end
	end
	return found
end

local function hasChange(ctx: Context, from: number, to: number): boolean
	for _, entry in ctx.history do
		if entry.t >= from and entry.t < to then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------------------------------
-- Blok simülasyonu

type Interval = { t0: number, t1: number, exempt: boolean }
type CatSim = {
	id: string,
	rng: Rng,
	segs: { Segment },
	x: number,
	z: number,
	freeAt: number,
	lastState: State,
	lastCut: boolean,
	leaving: boolean,
	gone: boolean,
	afterPoi: boolean,
	activeWalk: Interval?,
	activeRes: Interval?,
	waitingAnchor: boolean,
}
type Sim = {
	ctx: Context,
	timed: { NormPoi }, -- bu blokla çakışan zaman pencereli POI'ler
	timedKey: string,
	block: number,
	startT: number,
	endT: number,
	cats: { CatSim },
	byId: { [string]: CatSim },
	roster: { [string]: boolean },
	rosterSize: number,
	walks: { Interval },
	reservations: { [string]: { Interval } },
	committed: { [string]: number },
	total: number,
	changeAt: number,
	anchorsNext: { [string]: Anchor }?,
	forced: number,
	late: number,
	anchorWaiters: number, -- çapaya yürümek için tavanı bekleyen kedi sayısı (öncelikleri var)
}

local CLASS_OF: { [string]: string } = {
	sleep = "sleep",
	loaf = "loaf",
	sit = "sit",
	walk = "walk",
	groomFace = "groom",
	groomFlank = "groom",
	stretch = "stretch",
	poi = "poi",
}

-- Seçim ağırlıkları: pay / ortalama süre; otomatik gelenler (uyku sonrası stretch, POI'ye gidiş ve
-- dönüş yürüyüşleri) düşülür. Kalan sapmayı simülasyon genelindeki geri besleme düzeltir.
local OPTIONS = { "sleep", "loaf", "sit", "groom", "stretch", "poi", "wander" }
local BASE_WEIGHT: { [string]: number } = {}
do
	local B = CatBehavior.BUDGET
	local function rate(entry): number
		return entry.share / ((entry.min + entry.max) / 2)
	end
	BASE_WEIGHT.sleep = rate(B.sleep)
	BASE_WEIGHT.loaf = rate(B.loaf)
	BASE_WEIGHT.sit = rate(B.sit)
	BASE_WEIGHT.groom = rate(B.groom)
	BASE_WEIGHT.stretch = math.max(rate(B.stretch) - CatBehavior.STRETCH_AFTER_SLEEP * rate(B.sleep), rate(B.stretch) * 0.2)
	BASE_WEIGHT.poi = rate(B.poi)
	BASE_WEIGHT.wander = math.max(rate(B.walk) - 2 * rate(B.poi), rate(B.walk) * 0.2)
end
local OPTION_CLASS = { sleep = "sleep", loaf = "loaf", sit = "sit", groom = "groom", stretch = "stretch", poi = "poi", wander = "walk" }

local function addSegment(sim: Sim, cat: CatSim, seg: Segment)
	table.insert(cat.segs, seg)
	cat.x, cat.z, cat.freeAt = seg.toX, seg.toZ, seg.t1
	cat.lastState, cat.lastCut = seg.state, seg.cut == true
	local class = CLASS_OF[seg.state]
	if class then
		local duration = seg.t1 - seg.t0
		sim.committed[class] = (sim.committed[class] or 0) + duration
		sim.total += duration
	end
end

local function stay(sim: Sim, cat: CatSim, state: State, duration: number, cut: boolean?)
	addSegment(sim, cat, {
		state = state,
		fromX = cat.x,
		fromZ = cat.z,
		toX = cat.x,
		toZ = cat.z,
		t0 = cat.freeAt,
		t1 = cat.freeAt + duration,
		cut = cut,
	})
end

-- Yolu ≤ 12 studluk bacaklara bölüp ardışık walk/leave segmentleri ekler (D1).
local function walkPath(sim: Sim, cat: CatSim, points: { Point }, state: State, exempt: boolean)
	local start = cat.freeAt
	local speed = CatBehavior.WALK_SPEED
	for _, p in points do
		local length = dist(cat.x, cat.z, p.x, p.z)
		if length > 1e-6 then
			local pieces = math.max(1, math.ceil(length / CatBehavior.MAX_LEG_STUDS - 1e-9))
			local fromX, fromZ = cat.x, cat.z
			for k = 1, pieces do
				local toX = if k == pieces then p.x else fromX + (p.x - fromX) * k / pieces
				local toZ = if k == pieces then p.z else fromZ + (p.z - fromZ) * k / pieces
				local legLength = dist(cat.x, cat.z, toX, toZ)
				addSegment(sim, cat, {
					state = state,
					fromX = cat.x,
					fromZ = cat.z,
					toX = toX,
					toZ = toZ,
					t0 = cat.freeAt,
					t1 = cat.freeAt + legLength / speed,
				})
			end
		end
	end
	if cat.freeAt > start then
		local interval = { t0 = start, t1 = cat.freeAt, exempt = exempt }
		table.insert(sim.walks, interval)
		cat.activeWalk = interval
	end
end

local function activeWalkers(sim: Sim, t: number): (number, number)
	-- Biten yürüyüşler yerinde ayıklanır (t zaman sırasıyla artar; tahsis yok).
	local walks = sim.walks
	local count, earliestEnd, n = 0, math.huge, 0
	for i = 1, #walks do
		local w = walks[i]
		if w.t1 > t then
			n += 1
			walks[n] = w
			if not w.exempt and w.t0 <= t then
				count += 1
				if w.t1 < earliestEnd then
					earliestEnd = w.t1
				end
			end
		end
	end
	for i = #walks, n + 1, -1 do
		walks[i] = nil
	end
	return count, earliestEnd
end

-- %30 kuralı kalabalık kafe için; küçük kafede (N ≥ 4) 2 kedinin birlikte yürümesine izin var
-- (denetim, SORULAR 1). N ≤ 3'te 1.
function CatBehavior.walkCap(catCount: number): number
	local minimum = if catCount >= 4 then 2 else 1
	return math.max(minimum, math.floor(CatBehavior.MAX_WALK_FRACTION * catCount + EPS))
end

local function walkCap(sim: Sim): number
	return CatBehavior.walkCap(sim.rosterSize)
end

local function reserved(sim: Sim, poiId: string, t: number): number
	local list = sim.reservations[poiId]
	if not list then
		return 0
	end
	local count = 0
	for i = 1, #list do
		local r = list[i]
		if r.t1 > t then
			count += 1
			list[count] = r
		end
	end
	for i = #list, count + 1, -1 do
		list[i] = nil
	end
	return count
end

local function farFromOthers(sim: Sim, self: CatSim, x: number, z: number): boolean
	for _, other in sim.cats do
		if other ~= self and not other.gone and dist(x, z, other.x, other.z) < CatBehavior.MIN_SPACING then
			return false
		end
	end
	return true
end

-- Dolaşma hedefi: 3–8 sn'lik mesafe, sınır içinde, engel dışında, düz yol açık (D3: ≤ 4 deneme).
local function wanderTarget(sim: Sim, cat: CatSim): Point?
	local ctx = sim.ctx
	local rng = cat.rng
	local fallback: Point? = nil
	for _ = 1, 4 do
		local ux, uz, length2 = 1, 0, 1
		for _ = 1, 8 do
			ux, uz = uniform(rng, -1, 1), uniform(rng, -1, 1)
			length2 = ux * ux + uz * uz
			if length2 > 0.01 and length2 <= 1 then
				break
			end
		end
		local length = math.sqrt(length2)
		local d = CatBehavior.WALK_SPEED * uniform(rng, CatBehavior.BUDGET.walk.min, CatBehavior.BUDGET.walk.max)
		local x, z = cat.x + ux / length * d, cat.z + uz / length * d
		if inBounds(ctx.bounds, x, z) and not blocked(ctx, x, z) and clear(ctx, cat.x, cat.z, x, z) then
			if farFromOthers(sim, cat, x, z) then
				return { x = x, z = z }
			end
			fallback = fallback or { x = x, z = z }
		end
	end
	return fallback
end

-- Kapıdan giren kedinin ilk durağı: engel ve POI dışında, girişten ulaşılabilir rastgele nokta.
local function entryTarget(sim: Sim, cat: CatSim): ({ Point }?)
	local ctx = sim.ctx
	local b = ctx.bounds
	for _ = 1, 8 do
		local x, z = uniform(cat.rng, b.minX, b.maxX), uniform(cat.rng, b.minZ, b.maxZ)
		if not blocked(ctx, x, z) and farFromOthers(sim, cat, x, z) then
			local path = findPath(ctx, cat.x, cat.z, x, z)
			if path then
				return path
			end
		end
	end
	return nil
end

local function controlFactor(sim: Sim, class: string): number
	if sim.total < 1 then
		return 1
	end
	local target = (CatBehavior.BUDGET :: any)[class].share
	local share = (sim.committed[class] or 0) / sim.total
	return math.clamp(1 + CONTROL_GAIN * (target - share) / target, 0.25, 4)
end

local function waitSit(sim: Sim, cat: CatSim, untilT: number)
	stay(sim, cat, "sit", math.clamp(untilT - cat.freeAt, 0.25, 8), true)
end

-- Blok sonu: çapaya yürü, çapa durumunu sınırın ötesine kadar sürdür.
local function goToAnchor(sim: Sim, cat: CatSim, anchor: Anchor)
	local ctx = sim.ctx
	local points = findPath(ctx, cat.x, cat.z, anchor.x, anchor.z) or { { x = anchor.x, z = anchor.z } }
	local travel = pathLength(cat.x, cat.z, points) / CatBehavior.WALK_SPEED
	local now = cat.freeAt
	local walkers, earliestEnd = activeWalkers(sim, now)
	if travel > 1e-6 and walkers >= walkCap(sim) then
		if now + travel + 1 < sim.endT then
			if not cat.waitingAnchor then
				cat.waitingAnchor = true
				sim.anchorWaiters += 1
			end
			waitSit(sim, cat, math.min(earliestEnd, sim.endT - travel - 1))
			return
		end
		sim.forced += 1
	end
	if cat.waitingAnchor then
		cat.waitingAnchor = false
		sim.anchorWaiters -= 1
	end
	walkPath(sim, cat, points, "walk", false)
	if cat.freeAt > sim.endT then
		sim.late += 1
	end
	addSegment(sim, cat, {
		state = anchor.state,
		fromX = anchor.x,
		fromZ = anchor.z,
		toX = anchor.x,
		toZ = anchor.z,
		t0 = cat.freeAt,
		t1 = sim.endT + anchor.post,
	})
end

local function chooseOption(sim: Sim, cat: CatSim, noStretch: boolean): string
	local weights, total = {}, 0
	for i, option in OPTIONS do
		local w = if noStretch and option == "stretch" then 0 else BASE_WEIGHT[option] * controlFactor(sim, OPTION_CLASS[option])
		weights[i] = w
		total += w
	end
	local roll = nextUnit(cat.rng) * total
	for i, option in OPTIONS do
		roll -= weights[i]
		if roll < 0 then
			return option
		end
	end
	return OPTIONS[#OPTIONS]
end

local function stationaryState(cat: CatSim, option: string): State
	if option == "groom" then
		return if nextUnit(cat.rng) < 0.5 then "groomFace" else "groomFlank"
	end
	return option :: State
end

local function decide(sim: Sim, cat: CatSim)
	local ctx = sim.ctx
	local now = cat.freeAt
	if cat.leaving then
		cat.gone = true
		return
	end

	-- Blok sonu yaklaşıyorsa (ve bu blokta henüz liste değişmediyse) çapaya dönüş planı.
	local anchor: Anchor? = nil
	local limit = math.huge
	if sim.anchorsNext and now < sim.changeAt then
		anchor = (sim.anchorsNext :: any)[cat.id]
	end
	local function returnTime(x: number, z: number): number
		local a = anchor :: Anchor
		local points = findPath(ctx, x, z, a.x, a.z)
		return (if points then pathLength(x, z, points) else dist(x, z, a.x, a.z)) / CatBehavior.WALK_SPEED
	end
	local ts = math.huge
	local near = false -- blok sonuna yakın: her plan dönüş yolunu hesaba katar
	if anchor then
		ts = sim.endT - anchor.pre
		near = now > ts - ctx.lookahead
		if near then
			limit = ts - returnTime(cat.x, cat.z) - ENDGAME_SLACK
			if now + MIN_ACTIVITY > limit then
				goToAnchor(sim, cat, anchor)
				return
			end
		end
	end

	local budget = CatBehavior.BUDGET

	-- Uyku sonrası gerinme (%70).
	local noStretch = false
	if cat.lastState == "sleep" and not cat.lastCut then
		cat.lastState = "sit"
		noStretch = true -- gerinme kararı burada verildi; aşağıda tekrar seçilmesin
		if nextUnit(cat.rng) < CatBehavior.STRETCH_AFTER_SLEEP then
			local d = uniform(cat.rng, budget.stretch.min, budget.stretch.max)
			if now + d <= limit then
				stay(sim, cat, "stretch", d)
				return
			end
		end
	end

	local function stationary(option: string)
		local range = (budget :: any)[OPTION_CLASS[option]]
		local d = uniform(cat.rng, range.min, range.max)
		local cut = nil
		if now + d > limit then
			d, cut = limit - now, true
		end
		stay(sim, cat, stationaryState(cat, option), d, cut)
	end

	local walkers, earliestEnd = activeWalkers(sim, now)
	-- Çapaya dönmeyi bekleyen varsa boşalan yürüme hakkı önce onundur.
	local canWalk = walkers < walkCap(sim) and sim.anchorWaiters == 0

	local function wander(): boolean
		local target = wanderTarget(sim, cat)
		if near then
			-- Blok sonuna yakın dolaşma çapaya doğru ilerler: son dönüş yürüyüşü kısa kalır ve
			-- herkes aynı anda uzun yol yürüyüp tavanı doldurmaz.
			local a = anchor :: Anchor
			local points = findPath(ctx, cat.x, cat.z, a.x, a.z)
			if points then
				local p = points[1]
				local length = dist(cat.x, cat.z, p.x, p.z)
				local step = CatBehavior.WALK_SPEED * uniform(cat.rng, CatBehavior.BUDGET.walk.min, CatBehavior.BUDGET.walk.max)
				if length > 1e-6 then
					local f = math.min(1, step / length)
					target = { x = cat.x + (p.x - cat.x) * f, z = cat.z + (p.z - cat.z) * f }
				end
			end
		end
		if not target then
			return false
		end
		local travel = dist(cat.x, cat.z, target.x, target.z) / CatBehavior.WALK_SPEED
		if near and now + travel + MIN_ACTIVITY + returnTime(target.x, target.z) > ts then
			return false
		end
		walkPath(sim, cat, { target }, "walk", false)
		return true
	end

	-- POI'den kalkan kedi önce uzaklaşır (iki kedi aynı mindere binmesin).
	if cat.afterPoi then
		if not canWalk then
			waitSit(sim, cat, earliestEnd)
			return
		end
		cat.afterPoi = false
		if wander() then
			return
		end
	end

	-- Blok sonuna yakın ve çapa bir bacaktan uzaksa önce ona doğru ilerle.
	if near and canWalk and returnTime(cat.x, cat.z) * CatBehavior.WALK_SPEED > CatBehavior.MAX_LEG_STUDS then
		if wander() then
			return
		end
	end

	local option = chooseOption(sim, cat, noStretch or cat.lastState == "stretch")
	if option == "poi" then
		if not canWalk then
			waitSit(sim, cat, earliestEnd)
			return
		end
		local candidates = {}
		local totalWeight = 0
		local function consider(poi: NormPoi, weight: number)
			if poi.capacity > 0 and reserved(sim, poi.id, now) < poi.capacity then
				local points = findPath(ctx, cat.x, cat.z, poi.ax, poi.az)
				if points and pathLength(cat.x, cat.z, points) <= CatBehavior.MAX_POI_TRIP then
					local arrive = now + pathLength(cat.x, cat.z, points) / CatBehavior.WALK_SPEED
					-- Zaman pencereli POI: varış pencere içinde ve en az POI_MIN kadar sığmalı.
					if poi.t0 == nil or (arrive >= (poi.t0 :: number) and arrive + budget.poi.min <= (poi.t1 :: number)) then
						table.insert(candidates, { poi = poi, points = points, weight = weight })
						totalWeight += weight
					end
				end
			end
		end
		for _, poi in ctx.pois do
			consider(poi, 1)
		end
		for _, poi in sim.timed do
			consider(poi, CatBehavior.TIMED_POI_WEIGHT)
		end
		if #candidates > 0 then
			local roll = nextUnit(cat.rng) * totalWeight
			local pick = candidates[#candidates]
			for _, c in candidates do
				roll -= c.weight
				if roll < 0 then
					pick = c
					break
				end
			end
			local poi, points = pick.poi, pick.points
			local travel = pathLength(cat.x, cat.z, points) / CatBehavior.WALK_SPEED
			local d = uniform(cat.rng, budget.poi.min, budget.poi.max)
			if poi.t1 ~= nil then
				d = math.min(d, (poi.t1 :: number) - (now + travel)) -- müşteri kalkmadan biter
			end
			if not near or now + travel + d + returnTime(poi.ax, poi.az) <= ts then
				walkPath(sim, cat, points, "walk", false)
				addSegment(sim, cat, {
					state = "poi",
					poiId = poi.id,
					poiKind = poi.kind,
					y = poi.y,
					fromX = cat.x,
					fromZ = cat.z,
					toX = cat.x,
					toZ = cat.z,
					t0 = cat.freeAt,
					t1 = cat.freeAt + d,
				})
				local reservation = { t0 = now, t1 = cat.freeAt, exempt = false }
				sim.reservations[poi.id] = sim.reservations[poi.id] or {}
				table.insert(sim.reservations[poi.id], reservation)
				cat.activeRes = reservation
				cat.afterPoi = true
				return
			end
			stationary("sit")
			return
		end
		option = "wander"
	end
	if option == "wander" then
		if not canWalk then
			waitSit(sim, cat, earliestEnd)
			return
		end
		if not wander() then
			stationary("sit") -- D3: hedef bulunamadı
		end
		return
	end
	stationary(option)
end

local function newCat(sim: Sim, id: string, x: number, z: number, freeAt: number, salt: number): CatSim
	local cat: CatSim = {
		id = id,
		rng = { s = nonZero(hashInt(hashInt(hashString(hashInt(FNV_OFFSET, sim.ctx.seed), id), sim.block), salt)) },
		segs = {},
		x = x,
		z = z,
		freeAt = freeAt,
		lastState = "loaf",
		lastCut = false,
		leaving = false,
		gone = false,
		afterPoi = false,
		activeWalk = nil,
		activeRes = nil,
		waitingAnchor = false,
	}
	sim.byId[id] = cat
	table.insert(sim.cats, cat)
	table.sort(sim.cats, function(a, b)
		return a.id < b.id
	end)
	return cat
end

local function clipSegment(seg: Segment, t: number): Segment
	local copy = table.clone(seg)
	if seg.t1 > seg.t0 then
		local f = (t - seg.t0) / (seg.t1 - seg.t0)
		copy.toX = seg.fromX + (seg.toX - seg.fromX) * f
		copy.toZ = seg.fromZ + (seg.toZ - seg.fromZ) * f
	end
	copy.t1 = t
	copy.cut = true
	return copy
end

-- Kediyi t anında durdurur: sonraki planlar silinir, süren segment kesilir.
local function cutAt(cat: CatSim, t: number)
	local segs = cat.segs
	while #segs > 0 and segs[#segs].t0 >= t do
		table.remove(segs)
	end
	local last = segs[#segs]
	if last and last.t1 > t then
		last = clipSegment(last, t)
		segs[#segs] = last
	end
	if last then
		cat.x, cat.z = last.toX, last.toZ
	end
	cat.freeAt = t
	cat.afterPoi = false
	if cat.activeWalk and (cat.activeWalk :: Interval).t1 > t then
		(cat.activeWalk :: Interval).t1 = t
	end
	if cat.activeRes and (cat.activeRes :: Interval).t1 > t then
		(cat.activeRes :: Interval).t1 = t
	end
end

local function applyChange(sim: Sim, entry: HistoryEntry)
	local ctx = sim.ctx
	local t = entry.t
	for _, cat in table.clone(sim.cats) do
		if not cat.gone and not cat.leaving and not entry.set[cat.id] then
			cutAt(cat, t)
			local points = findPath(ctx, cat.x, cat.z, ctx.entrance.x, ctx.entrance.z)
				or { { x = ctx.entrance.x, z = ctx.entrance.z } }
			walkPath(sim, cat, points, "leave", true)
			cat.leaving = true
			cat.freeAt = math.max(cat.freeAt, t)
		end
	end
	for _, id in entry.ids do
		local cat = sim.byId[id]
		if cat and not cat.gone then
			if cat.leaving then
				cutAt(cat, t) -- ayrılırken geri eklendi: olduğu yerde devam
				cat.leaving = false
			end
		else
			-- Yeni kedi kapıdan girer (D2).
			if cat then
				cat.gone, cat.leaving = false, false
				cat.x, cat.z, cat.freeAt = ctx.entrance.x, ctx.entrance.z, t
			else
				cat = newCat(sim, id, ctx.entrance.x, ctx.entrance.z, t, math.floor(t * 1000))
			end
			local c = cat :: CatSim
			local points = entryTarget(sim, c)
			if points then
				walkPath(sim, c, points, "walk", true)
			end
		end
	end
	sim.roster = entry.set
	sim.rosterSize = #entry.ids
end

local simulateBlock: (ctx: Context, block: number) -> Sim

local function initFromAnchors(sim: Sim)
	local ctx = sim.ctx
	local entry = rosterBefore(ctx, sim.startT)
	local ids = if entry then entry.ids else {}
	local anchors = anchorsFor(ctx, ids, sim.startT)
	for _, id in ids do
		local a = anchors[id]
		local cat = newCat(sim, id, a.x, a.z, sim.startT + a.post, 0)
		-- Yer tutucu: sınırı kapsayan çapa segmenti önceki bloğa aittir (gerçek t0 orada).
		table.insert(cat.segs, {
			state = a.state,
			fromX = a.x,
			fromZ = a.z,
			toX = a.x,
			toZ = a.z,
			t0 = sim.startT - a.pre,
			t1 = sim.startT + a.post,
		})
		cat.lastState = a.state
		sim.committed[a.state] = (sim.committed[a.state] or 0) + a.post
		sim.total += a.post
	end
	sim.roster = if entry then entry.set else {}
	sim.rosterSize = #ids
end

local function initFromPrevious(sim: Sim, prev: Sim)
	local B = sim.startT
	local walkMap: { [Interval]: Interval } = {}
	for _, w in prev.walks do
		if w.t1 > B then
			local copy = table.clone(w)
			walkMap[w] = copy
			table.insert(sim.walks, copy)
		end
	end
	for poiId, list in prev.reservations do
		for _, r in list do
			if r.t1 > B then
				local copy = table.clone(r)
				walkMap[r] = copy
				sim.reservations[poiId] = sim.reservations[poiId] or {}
				table.insert(sim.reservations[poiId], copy)
			end
		end
	end
	for _, old in prev.cats do
		if not old.gone and not (old.leaving and old.freeAt <= B) then
			local cat = newCat(sim, old.id, old.x, old.z, old.freeAt, 0)
			cat.rng = { s = old.rng.s }
			for _, seg in old.segs do
				if seg.t1 > B then
					table.insert(cat.segs, seg)
				end
			end
			cat.lastState, cat.lastCut = old.lastState, old.lastCut
			cat.leaving, cat.afterPoi = old.leaving, old.afterPoi
			cat.activeWalk = if old.activeWalk then walkMap[old.activeWalk :: Interval] else nil
			cat.activeRes = if old.activeRes then walkMap[old.activeRes :: Interval] else nil
		end
	end
	sim.roster = prev.roster
	sim.rosterSize = prev.rosterSize
end

local MAX_CACHED_BLOCKS = 6

local function timedFor(ctx: Context, startT: number, endT: number): ({ NormPoi }, string)
	local list, parts = {}, {}
	for _, p in ctx.timed do
		if (p.t0 :: number) < endT and (p.t1 :: number) > startT then
			table.insert(list, p)
			table.insert(parts, table.concat({ p.id, p.kind, fmt(p.ax), fmt(p.az), fmt(p.y), fmt(p.capacity), fmt(p.t0), fmt(p.t1) }, ","))
		end
	end
	return list, table.concat(parts, ";")
end

simulateBlock = function(ctx: Context, block: number): Sim
	local B = CatBehavior.BLOCK_SECONDS
	local startT, endT = block * B, (block + 1) * B
	local timed, timedKey = timedFor(ctx, startT, endT)
	local cached = ctx.blocks[block]
	if cached and cached.timedKey == timedKey then
		return cached
	end
	local sim: Sim = {
		ctx = ctx,
		timed = timed,
		timedKey = timedKey,
		block = block,
		startT = startT,
		endT = endT,
		cats = {},
		byId = {},
		roster = {},
		rosterSize = 0,
		walks = {},
		reservations = {},
		committed = {},
		total = 0,
		changeAt = math.huge,
		anchorsNext = nil,
		forced = 0,
		late = 0,
		anchorWaiters = 0,
	}
	if hasChange(ctx, startT - B, startT) then
		initFromPrevious(sim, simulateBlock(ctx, block - 1))
	else
		initFromAnchors(sim)
	end

	local changes: { HistoryEntry } = {}
	for _, entry in ctx.history do
		if entry.t >= startT and entry.t < endT then
			table.insert(changes, entry)
		end
	end
	if changes[1] then
		sim.changeAt = changes[1].t
	end
	-- Blok sonu çapaları, değişiklik yokmuş gibi (başlangıç listesiyle) hesaplanır; değişiklik olursa
	-- o andan sonra kullanılmaz ve sonraki blok bu bloğun gerçek bitişinden devam eder.
	local startIds = {}
	for id in sim.roster do
		table.insert(startIds, id)
	end
	table.sort(startIds)
	sim.anchorsNext = anchorsFor(ctx, startIds, endT)

	local changeIndex = 1
	while true do
		local nextCat: CatSim? = nil
		for _, cat in sim.cats do
			if not cat.gone and cat.freeAt < endT and (nextCat == nil or cat.freeAt < (nextCat :: CatSim).freeAt) then
				nextCat = cat
			end
		end
		local change = changes[changeIndex]
		if change and (nextCat == nil or change.t <= (nextCat :: CatSim).freeAt) then
			applyChange(sim, change)
			changeIndex += 1
		elseif nextCat then
			decide(sim, nextCat)
		else
			break
		end
	end

	if not ctx.blocks[block] then
		ctx.blockCount += 1
	end
	ctx.blocks[block] = sim
	if ctx.blockCount > MAX_CACHED_BLOCKS then
		for other in ctx.blocks do
			if other < block - 2 or other > block + 2 then
				ctx.blocks[other] = nil
				ctx.blockCount -= 1
			end
		end
	end
	return sim
end

---------------------------------------------------------------------------------------------------
-- Genel arayüz

local contexts: { [string]: Context } = {}
local contextCount = 0

local function contextFor(cafe: Cafe): Context
	local key = cacheKey(cafe)
	local ctx = contexts[key]
	if not ctx then
		if contextCount >= 16 then
			contexts, contextCount = {}, 0
		end
		ctx = buildContext(cafe)
		contexts[key] = ctx
		contextCount += 1
	end
	local c = ctx :: Context
	-- Zaman pencereli POI'ler bağlam anahtarına girmez: blok önbelleği kendi çakışan listesiyle
	-- imzalanır, böylece farklı (üst küme) listeler veren istemciler aynı sonucu bulur.
	c.timed, c.skippedTimed = {}, 0
	for _, entry in cafe.timedPois or {} do
		local p = entry.poi
		assert(KIND_SET[p.kind], "CatBehavior: bilinmeyen POI türü " .. tostring(p.kind))
		local ax, az = p.approachX or p.x, p.approachZ or p.z
		if entry.t1 > entry.t0 and inBounds(c.bounds, ax, az) and not blocked(c, ax, az) then
			table.insert(c.timed, {
				id = p.id,
				kind = p.kind,
				x = p.x,
				z = p.z,
				y = p.y,
				capacity = math.max(0, math.floor(p.capacity)),
				ax = ax,
				az = az,
				t0 = entry.t0,
				t1 = entry.t1,
			})
		else
			c.skippedTimed += 1
		end
	end
	table.sort(c.timed, function(a, b)
		if a.t0 ~= b.t0 then
			return (a.t0 :: number) < (b.t0 :: number)
		end
		return a.id < b.id
	end)
	return c
end

function CatBehavior.clearCache()
	contexts, contextCount = {}, 0
end

-- Blokların kendi başlattığı segmentler (sahiplik: t0 bloğun içinde), kedi başına zaman sırasıyla.
-- Sonraki segment öncekinin bitişinden önce başlıyorsa (liste değişikliğinde kesilen) önceki kırpılır.
local function collect(ctx: Context, firstBlock: number, lastBlock: number): { [string]: { Segment } }
	local B = CatBehavior.BLOCK_SECONDS
	local result: { [string]: { Segment } } = {}
	for block = firstBlock, lastBlock do
		local sim = simulateBlock(ctx, block)
		local startT, endT = block * B, (block + 1) * B
		for _, cat in sim.cats do
			for _, seg in cat.segs do
				if seg.t0 >= startT and seg.t0 < endT then
					local list = result[cat.id]
					if not list then
						list = {}
						result[cat.id] = list
					end
					table.insert(list, seg)
				end
			end
		end
	end
	for _, list in result do
		table.sort(list, function(a, b)
			return a.t0 < b.t0
		end)
		for i = 1, #list - 1 do
			if list[i].t1 > list[i + 1].t0 then
				list[i] = clipSegment(list[i], list[i + 1].t0)
			end
		end
	end
	return result
end

function CatBehavior.segments(cafe: Cafe, tFrom: number, tTo: number): { [string]: { Segment } }
	local ctx = contextFor(cafe)
	local B = CatBehavior.BLOCK_SECONDS
	local all = collect(ctx, math.floor(tFrom / B) - 1, math.floor(tTo / B))
	local result: { [string]: { Segment } } = {}
	for id, list in all do
		local picked = {}
		for _, seg in list do
			if seg.t1 > tFrom and seg.t0 <= tTo then
				table.insert(picked, seg)
			end
		end
		if #picked > 0 then
			result[id] = picked
		end
	end
	return result
end

function CatBehavior.at(cafe: Cafe, t: number): { [string]: Segment }
	local result: { [string]: Segment } = {}
	for id, list in CatBehavior.segments(cafe, t, t) do
		for _, seg in list do
			if seg.t0 <= t and t < seg.t1 then
				result[id] = seg
			end
		end
	end
	return result
end

function CatBehavior.position(seg: Segment, t: number): (number, number)
	if seg.t1 <= seg.t0 then
		return seg.toX, seg.toZ
	end
	local f = math.clamp((t - seg.t0) / (seg.t1 - seg.t0), 0, 1)
	return seg.fromX + (seg.toX - seg.fromX) * f, seg.fromZ + (seg.toZ - seg.fromZ) * f
end

-- Tanı: son çağrıda yaklaşma noktası engelde/alan dışında olduğu için atlanan zaman pencereli POI sayısı.
function CatBehavior.skippedTimedPois(cafe: Cafe): number
	return contextFor(cafe).skippedTimed
end

-- Test/tanı: bloktaki zorunlu tavan aşımı ve geç varış sayıları (ikisi de 0 olmalı).
function CatBehavior.blockStats(cafe: Cafe, block: number): { forced: number, late: number }
	local sim = simulateBlock(contextFor(cafe), block)
	return { forced = sim.forced, late = sim.late }
end

return CatBehavior
