--!strict
-- S4.1 Kafe sahnesi: istemci animasyonu için saf çekirdek. CatBehavior (kedi yolları) + CafeCustomers
-- (müşteriler, etkileşimler) + Decor (POI, engel, koltuk) çıktısını tek kare görüntüsünde birleştirir.
-- Mac bunu CatRig'e basar. Performans (roblox-performance ilkesi): kare başı ayırma yok — sonuç tabloları
-- sahneyle bir kez oluşturulur ve her karede yeniden doldurulur; ağır işler (segment ve ziyaret üretimi)
-- WINDOW saniyelik pencerede bir kez (prefetch ile önceden de yapılabilir). Sonuç deterministik.
-- Kareden okunan tablolar bir sonraki frame çağrısında değişir: istemci kopyalamadan hemen kullanmalı.

local CafeCustomers = require("./CafeCustomers")
local CatBehavior = require("./CatBehavior")

local CatScene = {}

CatScene.WINDOW = 120 -- sn: segment/ziyaret önbellek penceresi
CatScene.BLEND = 0.3 -- sn: segment başında poz geçişi (0 → 1)

export type CatFrame = { uid: string, x: number, z: number, y: number, yaw: number, pose: string, blend: number, poiKind: string? }
export type CustomerFrame = { id: string, seatId: string, species: string, phase: string, x: number, z: number, served: boolean }
export type InteractionFrame = { customerId: string, kind: string, t0: number, t1: number }
export type Frame = {
	t: number,
	cats: { CatFrame },
	catCount: number,
	customers: { CustomerFrame },
	customerCount: number,
	interactions: { InteractionFrame },
	interactionCount: number,
}

export type Scene = {
	cats: any, -- CatBehavior.Cafe
	customers: any?, -- CafeCustomers.Cafe
	served: { [string]: number }, -- ziyaret kimliği → servis zamanı (sunucudan çoğaltılır)
	uids: { string },
	seats: { [string]: { x: number, z: number } },
	windowStart: number,
	segments: { [string]: { any } },
	cursor: { [string]: number },
	visits: { any },
	frame: Frame,
	visible: { string },
	distance: { [string]: number },
	byDistance: (string, string) -> boolean,
}

-- cats: CatBehavior.Cafe (catIds = kafedeki uid'ler); customers: CafeCustomers.Cafe (isteğe bağlı).
function CatScene.new(cats: any, customers: any?, served: { [string]: number }?): Scene
	local uids = table.clone(cats.catIds or {})
	local frame: Frame = { t = 0, cats = {}, catCount = 0, customers = {}, customerCount = 0, interactions = {}, interactionCount = 0 }
	for i, uid in uids do
		frame.cats[i] = { uid = uid, x = 0, z = 0, y = 0, yaw = 0, pose = "sit", blend = 1, poiKind = nil }
	end
	local seats = {}
	for _, seat in (if customers then customers.seats else {}) :: { any } do
		seats[seat.id] = { x = seat.x, z = seat.z }
	end
	local scene: Scene = {
		cats = cats,
		customers = customers,
		served = served or {},
		uids = uids,
		seats = seats,
		windowStart = -math.huge,
		segments = {},
		cursor = {},
		visits = {},
		frame = frame,
		visible = {},
		distance = {},
		byDistance = nil :: any,
	}
	scene.byDistance = function(a: string, b: string): boolean
		local da, db = scene.distance[a], scene.distance[b]
		if da ~= db then
			return da < db
		end
		return a < b
	end
	return scene
end

-- Pencereyi t için hazırla (istemci bir sonraki pencereyi boşta önceden çağırabilir).
function CatScene.prefetch(scene: Scene, t: number)
	local start = math.floor(t / CatScene.WINDOW) * CatScene.WINDOW
	if start == scene.windowStart then
		return
	end
	scene.windowStart = start
	scene.segments = CatBehavior.segments(scene.cats, start, start + CatScene.WINDOW)
	table.clear(scene.cursor)
	if scene.customers then
		-- pencereye taşan ziyaretler için önceki MAX_VISIT saniyeden itibaren
		scene.visits = CafeCustomers.visitsBetween(scene.customers, start - CafeCustomers.MAX_VISIT, start + CatScene.WINDOW)
	end
end

local function segmentAt(scene: Scene, uid: string, t: number): any?
	local list = scene.segments[uid]
	if not list then
		return nil
	end
	local i = scene.cursor[uid] or 1
	if list[i] and list[i].t0 > t then
		i = 1 -- geri sarma
	end
	while list[i + 1] and list[i + 1].t0 <= t do
		i += 1
	end
	scene.cursor[uid] = i
	return list[i]
end

-- t anının karesi. Dönen tablo sahneye aittir ve yeniden kullanılır.
function CatScene.frame(scene: Scene, t: number): Frame
	CatScene.prefetch(scene, t)
	local frame = scene.frame
	frame.t = t
	for i, uid in scene.uids do
		local seg = segmentAt(scene, uid, t)
		local out = frame.cats[i]
		if seg then
			local x, z = CatBehavior.position(seg, t)
			local dx, dz = seg.toX - seg.fromX, seg.toZ - seg.fromZ
			out.x, out.z = x, z
			out.y = seg.y or 0
			if dx * dx + dz * dz > 1e-6 then
				out.yaw = math.atan2(dx, dz) -- yürürken yön; dururken son yön korunur
			end
			out.pose = seg.state
			out.blend = math.clamp((t - seg.t0) / CatScene.BLEND, 0, 1)
			out.poiKind = seg.poiKind
		end
	end
	frame.catCount = #scene.uids -- segmenti olmayan kedi son konumunda kalır
	local c, k = 0, 0
	for _, visit in scene.visits do
		if visit.arrive <= t and t < visit.endAt then
			local servedAt = scene.served[visit.id]
			local phase = CafeCustomers.phaseAt(visit, t, servedAt)
			if phase then
				c += 1
				local out = frame.customers[c]
				if not out then
					out = { id = "", seatId = "", species = "", phase = "", x = 0, z = 0, served = false }
					frame.customers[c] = out -- havuz yalnızca en yüksek eşzamanlı sayıya kadar büyür
				end
				local seat = scene.seats[visit.seatId]
				out.id, out.seatId, out.species, out.phase = visit.id, visit.seatId, visit.species, phase
				out.x, out.z = if seat then seat.x else 0, if seat then seat.z else 0
				out.served = servedAt ~= nil
				local kind, i0, i1 = CafeCustomers.interactionWindow(visit, servedAt)
				if t >= i0 and t < i1 then
					k += 1
					local io = frame.interactions[k]
					if not io then
						io = { customerId = "", kind = "", t0 = 0, t1 = 0 }
						frame.interactions[k] = io
					end
					io.customerId, io.kind, io.t0, io.t1 = visit.id, kind, i0, i1
				end
			end
		end
	end
	frame.customerCount, frame.interactionCount = c, k
	return frame
end

-- LOD: kameraya en yakın `budget` kedi (son kare konumlarıyla). Dönen liste sahneye aittir.
function CatScene.visibleSet(scene: Scene, camX: number, camZ: number, budget: number): { string }
	local list = scene.visible
	table.clear(list)
	for i = 1, scene.frame.catCount do
		local cat = scene.frame.cats[i]
		local dx, dz = cat.x - camX, cat.z - camZ
		scene.distance[cat.uid] = dx * dx + dz * dz
		list[#list + 1] = cat.uid
	end
	table.sort(list, scene.byDistance)
	for i = #list, math.max(0, math.floor(budget)) + 1, -1 do
		list[i] = nil
	end
	return list
end

return CatScene
