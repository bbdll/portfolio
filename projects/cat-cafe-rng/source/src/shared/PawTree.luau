--!strict
-- S5.2 Pati Ağacı: PoE2 tarzı pasif ağaç (eski seviye ağacının yerine; docs/tasarim/Elmas.md).
-- Grafik: ortada `start`, 8 küme (şans, gelir, hız, bakım, müşteri, birleştirme, mutasyon, Index), küme
-- başına 16 küçük (small), 4 adlı (notable), 1 kural değiştiren (keystone: artı + eksi) düğüm ve kümeler
-- arasında köprüler. Düğüm yalnızca alınmış bir komşusu varsa elmasla alınır; tek düğüm iadesi ağaç
-- kopmuyorsa. Etkiler Progression.Effects alanlarına eklenir, tavanlar tüketen modüllerde (Boxes, Income,
-- IncomeTick) ve burada (fuseBonusChance, tipBonus) uygulanır. Eski Progression.SKILLS silinmez ama
-- öğrenilemez; eski kayıttaki düğümler elmas olarak iade edilir (puan başına 1).
-- Birleştirici modül: Progression'ı require eder. Roblox API'si yok.

local Progression = require("./Progression")

local PawTree = {}

PawTree.START = "start"
PawTree.COST = { start = 0, small = 1, notable = 3, keystone = 6, bridge = 1 }
PawTree.MAX_FUSE_BONUS = 0.3
PawTree.MAX_TIP_BONUS = 1.0
PawTree.REFUND_SECONDS = 60 -- tek düğüm iadesi: o anki gelirin 60 sn'si × düğüm bedeli

export type Node = {
	id: string,
	kind: string, -- "start" | "small" | "notable" | "keystone" | "bridge"
	cluster: string?,
	name: string?, -- Strings anahtarı (tree_<id>; küçükler tree_small_<küme>)
	cost: number,
	minLevel: number?,
	x: number,
	y: number,
	links: { string },
	effect: { [string]: number },
}

type NotableSpec = { key: string, effect: { [string]: number }, minLevel: number? }
type ClusterSpec = {
	id: string,
	small: { [string]: number },
	minLevel: number?, -- kümenin tüm düğümleri (şans kümesi: ilk saatte skill luck olmasın, eski ağaçla aynı)
	notables: { NotableSpec }, -- n1 omurga ucu, n2 sol kol, n3 sağ kol, n4 yan kol
	keystone: NotableSpec,
}

-- Kümeler altın liste: sıra ve kimlikler değişmez, yeni küme sona eklenir.
PawTree.CLUSTERS = {
	{
		id = "luck", small = { luckSkill = 0.02 }, minLevel = 15,
		notables = {
			{ key = "lucky_paws", effect = { luckSkill = 0.15 } },
			{ key = "four_leaf_whisker", effect = { luckSkill = 0.20 }, minLevel = 25 },
			{ key = "lucky_streak", effect = { luckyEvery = 8 }, minLevel = 30 },
			{ key = "clover_bed", effect = { luckSkill = 0.10 } },
		},
		keystone = { key = "catnip_frenzy", effect = { luckSkill = 0.50, incomeSkill = -0.20 } },
	},
	{
		id = "wealth", small = { incomeSkill = 0.04 },
		notables = {
			{ key = "purr_profits", effect = { incomeSkill = 0.20 } },
			{ key = "cozy_nap", effect = { offlineHours = 1 } },
			{ key = "deep_nap", effect = { offlineHours = 1 } },
			{ key = "golden_bowl", effect = { incomeSkill = 0.30 } },
		},
		keystone = { key = "fat_cat_economy", effect = { incomeSkill = 0.50, luckSkill = -0.20 } },
	},
	{
		id = "speed", small = { autoBoxFaster = 0.015 },
		notables = {
			{ key = "quick_lure", effect = { lureNodes = 1 }, minLevel = 16 },
			{ key = "quicker_lure", effect = { lureNodes = 1 }, minLevel = 19 },
			{ key = "box_juggler", effect = { extraSpots = 1 }, minLevel = 24 },
			{ key = "quickest_lure", effect = { lureNodes = 1 }, minLevel = 22 },
		},
		keystone = { key = "zoomies", effect = { zoomies = 1, walkSpeed = 0.15, offlineHours = -1 } },
	},
	{
		id = "care", small = { storage = 3 },
		notables = {
			{ key = "growth_treats", effect = { sizeBoost = 1.25 } },
			{ key = "big_growth_treats", effect = { sizeBoost = 1.5 } },
			{ key = "cozy_corner", effect = { petBonus = 0.05 } },
			{ key = "roomy_basket", effect = { storage = 20 } },
		},
		keystone = { key = "chonky_love", effect = { slots = 4, storage = -30 } },
	},
	{
		id = "customers", small = { tipBonus = 0.02 },
		notables = {
			{ key = "warm_welcome", effect = { tipBonus = 0.10 } },
			{ key = "regulars_favourite", effect = { tipBonus = 0.10 } },
			{ key = "latte_art", effect = { tipBonus = 0.15 } },
			{ key = "big_tipper", effect = { tipBonus = 0.15 } },
		},
		keystone = { key = "vip_lounge", effect = { tipBonus = 0.50, incomeSkill = -0.10 } },
	},
	{
		id = "fusion", small = { fuseBonusChance = 0.005 },
		notables = {
			{ key = "fuse_master", effect = { fuseBonusChance = 0.05 } },
			{ key = "double_knot", effect = { fuseBonusChance = 0.05 } },
			{ key = "steady_paws", effect = { fuseBonusChance = 0.03 } },
			{ key = "perfect_fusion", effect = { fuseBonusChance = 0.05 } },
		},
		keystone = { key = "fusion_frenzy", effect = { fuseBonusChance = 0.20, luckSkill = -0.10 } },
	},
	{
		id = "mutation", small = { mutationSource = 0.02 },
		notables = {
			{ key = "mutation_nose", effect = { mutationSource = 0.5 }, minLevel = 18 },
			{ key = "rainbow_whiskers", effect = { mutationSource = 0.2 } },
			{ key = "golden_coat", effect = { mutationSource = 0.1 } },
			{ key = "keen_nose", effect = { mutationSource = 0.5 }, minLevel = 28 },
		},
		keystone = { key = "galaxy_brain", effect = { mutationSource = 0.6, luckSkill = -0.15 } },
	},
	{
		id = "index", small = { indexCap = 0.01 },
		notables = {
			{ key = "index_scholar", effect = { indexCap = 0.10 } },
			{ key = "collectors_eye", effect = { indexCap = 0.05 } },
			{ key = "curious_whiskers", effect = { indexCap = 0.05 } },
			{ key = "grand_archive", effect = { indexCap = 0.10 } },
		},
		keystone = { key = "completionist", effect = { indexCap = 0.25, incomeSkill = -0.10 } },
	},
} :: { ClusterSpec }

PawTree.BRIDGE_EFFECT = { incomeSkill = 0.01 }

-- Küme içi yerleşim (u: dışa doğru, v: yana) ve bağlar. Kimlik: <küme>_<parça>.
-- Omurga s1–s4 → n1; s2'den sol kol a1–a3 → n2 ve sağ kol b1–b3 → n3; n1'den dış kol o1–o3 → keystone
-- ve yan kol c1–c3 → n4. Köprü: kümenin n3'ü ↔ bir sonrakinin n2'si.
local LAYOUT: { { any } } = {
	-- { parça, tür, u, v, bağlandığı parça }
	{ "s1", "small", 150, 0, "start" },
	{ "s2", "small", 240, 0, "s1" },
	{ "s3", "small", 330, 0, "s2" },
	{ "s4", "small", 420, 0, "s3" },
	{ "n1", "notable", 510, 0, "s4" },
	{ "a1", "small", 280, -90, "s2" },
	{ "a2", "small", 310, -170, "a1" },
	{ "a3", "small", 340, -250, "a2" },
	{ "n2", "notable", 370, -330, "a3" },
	{ "b1", "small", 280, 90, "s2" },
	{ "b2", "small", 310, 170, "b1" },
	{ "b3", "small", 340, 250, "b2" },
	{ "n3", "notable", 370, 330, "b3" },
	{ "o1", "small", 600, 0, "n1" },
	{ "o2", "small", 690, 0, "o1" },
	{ "o3", "small", 780, 0, "o2" },
	{ "k1", "keystone", 880, 0, "o3" },
	{ "c1", "small", 570, 90, "n1" },
	{ "c2", "small", 620, 170, "c1" },
	{ "c3", "small", 670, 250, "c2" },
	{ "n4", "notable", 720, 330, "c3" },
}
local NOTABLE_INDEX = { n1 = 1, n2 = 2, n3 = 3, n4 = 4 }

PawTree.NODES = {} :: { Node }
local BY_ID: { [string]: Node } = {}

local function add(node: Node)
	table.insert(PawTree.NODES, node)
	BY_ID[node.id] = node
end

local function link(a: string, b: string)
	table.insert(BY_ID[a].links, b)
	table.insert(BY_ID[b].links, a)
end

local function round(v: number): number
	return math.floor(v + 0.5)
end

add({ id = PawTree.START, kind = "start", cost = 0, x = 0, y = 0, links = {}, effect = {} })
for k, cluster in PawTree.CLUSTERS do
	local angle = (k - 1) * math.pi / 4
	local dx, dy = math.sin(angle), -math.cos(angle) -- dışa doğru (ilk küme yukarıda)
	local px, py = -dy, dx -- yana
	for _, part in LAYOUT do
		local piece, kind, u, v, parent = part[1], part[2], part[3], part[4], part[5]
		local id = cluster.id .. "_" .. piece
		local spec: NotableSpec? = if kind == "keystone" then cluster.keystone elseif kind == "notable" then cluster.notables[NOTABLE_INDEX[piece]] else nil
		add({
			id = id,
			kind = kind,
			cluster = cluster.id,
			name = if spec then "tree_" .. spec.key else "tree_small_" .. cluster.id,
			cost = PawTree.COST[kind],
			minLevel = if spec and spec.minLevel then spec.minLevel else cluster.minLevel,
			x = round(u * dx + v * px),
			y = round(u * dy + v * py),
			links = {},
			effect = if spec then spec.effect else cluster.small,
		})
		link(id, if parent == "start" then PawTree.START else cluster.id .. "_" .. parent)
	end
end
for k, cluster in PawTree.CLUSTERS do
	local nextCluster = PawTree.CLUSTERS[k % #PawTree.CLUSTERS + 1]
	local a, b = BY_ID[cluster.id .. "_n3"], BY_ID[nextCluster.id .. "_n2"]
	local id = "bridge_" .. cluster.id
	add({ id = id, kind = "bridge", name = "tree_small_bridge", cost = PawTree.COST.bridge, x = round((a.x + b.x) / 2), y = round((a.y + b.y) / 2), links = {}, effect = PawTree.BRIDGE_EFFECT })
	link(id, a.id)
	link(id, b.id)
end
table.freeze(PawTree.NODES)

function PawTree.node(id: any): Node?
	return if type(id) == "string" then BY_ID[id] else nil
end

-- Yeni (eski ağaçtan olmayan) düğüm listesi → küme. start her zaman alınmış sayılır.
local function allocatedMap(nodes: { [string]: boolean }): { [string]: boolean }
	local map = { [PawTree.START] = true }
	for id, on in nodes do
		if on and BY_ID[id] then
			map[id] = true
		end
	end
	return map
end

-- Alınabilir mi? reason: "unknown" | "owned" | "not_adjacent" | "locked" | "not_enough_diamonds".
-- Artan maliyet (kullanıcı 2026-09-30): her alınmış düğüm bir sonrakini %25 pahalılaştırır.
PawTree.COST_STEP = 0.25
function PawTree.costFor(nodes: { [string]: boolean }, id: string): number
	local node = BY_ID[id]
	if not node then
		return 0
	end
	local owned = 0
	for other, on in allocatedMap(nodes) do
		if on and other ~= PawTree.START and other ~= id then
			owned += 1
		end
	end
	return math.ceil(node.cost * (1 + PawTree.COST_STEP * owned))
end

function PawTree.canAllocate(nodes: { [string]: boolean }, id: string, diamonds: number, level: number): (boolean, string?)
	local node = BY_ID[id]
	if not node then
		return false, "unknown"
	end
	local map = allocatedMap(nodes)
	if map[id] then
		return false, "owned"
	end
	local adjacent = false
	for _, other in node.links do
		if map[other] then
			adjacent = true
			break
		end
	end
	if not adjacent then
		return false, "not_adjacent"
	end
	if node.minLevel and level < node.minLevel then
		return false, "locked"
	end
	if diamonds < PawTree.costFor(nodes, id) then
		return false, "not_enough_diamonds"
	end
	return true, nil
end

-- id çıkarılınca alınmış her düğüm start'a bağlı kalıyor mu?
function PawTree.canRefund(nodes: { [string]: boolean }, id: string): boolean
	local map = allocatedMap(nodes)
	if id == PawTree.START or not map[id] then
		return false
	end
	map[id] = nil
	local seen = { [PawTree.START] = true }
	local queue = { PawTree.START }
	local count = 1
	while #queue > 0 do
		local current = table.remove(queue) :: string
		for _, other in BY_ID[current].links do
			if map[other] and not seen[other] then
				seen[other] = true
				count += 1
				table.insert(queue, other)
			end
		end
	end
	local total = 0
	for _ in map do
		total += 1
	end
	return count == total
end

-- Harcanan elmas (yalnızca ağaç düğümleri).
function PawTree.spent(nodes: { [string]: boolean }): number
	local total = 0
	for id, on in nodes do
		local node = BY_ID[id]
		if on and node then
			total += node.cost
		end
	end
	return total
end

-- Tek düğüm iadesinin Cash bedeli (gelirle ölçekli).
function PawTree.refundCost(incomePerSecond: number, id: string): number
	local node = BY_ID[id]
	local cost = if node then node.cost else 1
	return math.floor(math.max(0, incomePerSecond) * PawTree.REFUND_SECONDS * cost)
end

local MAX_EFFECTS = { sizeBoost = true }
local NON_NEGATIVE = { "luckSkill", "incomeSkill", "mutationSource", "offlineHours", "indexCap", "lureNodes", "extraSpots", "walkSpeed", "autoBoxFaster", "storage", "fuseBonusChance", "slots", "petBonus", "tipBonus" }

-- Alınmış düğümlerin toplam etkisi (Progression.Effects biçiminde; eski ağaç düğümleri yok sayılır).
function PawTree.effects(nodes: { [string]: boolean }): Progression.Effects
	local e: { [string]: any } = Progression.skillEffects({}) :: any
	for id, on in nodes do
		local node = BY_ID[id]
		if on and node then
			for key, value in node.effect do
				if key == "zoomies" then
					e.zoomies = true
				elseif key == "luckyEvery" then
					e.luckyEvery = math.min(e.luckyEvery, value)
				elseif MAX_EFFECTS[key] then
					e[key] = math.max(e[key], value)
				else
					e[key] += value
				end
			end
		end
	end
	for _, key in NON_NEGATIVE do
		e[key] = math.max(0, e[key])
	end
	e.fuseBonusChance = math.min(e.fuseBonusChance, PawTree.MAX_FUSE_BONUS)
	e.tipBonus = math.min(e.tipBonus, PawTree.MAX_TIP_BONUS)
	return e :: any
end

-- Eski ağaç (Progression.SKILLS) düğümleri: listeden çıkarılır, puan başına 1 elmas iade.
-- Dönüş: (yeni liste, iade edilen elmas).
function PawTree.migrateLegacy(list: { string }): ({ string }, number)
	local legacy: { [string]: number } = {}
	for _, skill in Progression.SKILLS do
		legacy[skill.id] = skill.cost
	end
	local refund = 0
	local kept = {}
	for _, id in list do
		if legacy[id] then
			refund += legacy[id]
		else
			table.insert(kept, id)
		end
	end
	return kept, refund
end

return PawTree
