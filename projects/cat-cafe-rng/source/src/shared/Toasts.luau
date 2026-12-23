--!strict
-- S4.9 Ödül bildirimi kuyruğu: ekranda aynı anda tek bildirim (arayüz kuralı). Öncelik (Unique > …
-- > Mythic > basamak > seviye > rozet > görev > bahşiş), bekleyen aynı türler birleşir ("+3 Rare cats!"),
-- süre önceliğe göre. Girdi GameActions olayları. Metinler Strings'ten, sayılar Economy.format ile.

local Economy = require("./Economy")
local Strings = require("./Strings")

local Toasts = {}

Toasts.MAX_QUEUE = 20
Toasts.LONG = 4 -- sn: öncelik ≥ 70
Toasts.SHORT = 2.5

-- Kedi basamağına göre öncelik (Common/Uncommon bildirim yok).
Toasts.TIER_PRIORITY = {
	Rare = 30, Epic = 50, Legendary = 70, Mythic = 80, Secret = 85, Divine = 90, Celestial = 95, Unique = 100,
} :: { [string]: number }
Toasts.KIND_PRIORITY = {
	tier_up = 75, level_up = 60, badge = 55, quest_complete = 40, new_species = 35, auto_sold = 20, tip = 10,
} :: { [string]: number }

export type Toast = { key: string, kind: string, priority: number, count: number, amount: number, param: string?, seq: number }
export type Queue = { items: { Toast }, current: Toast?, endsAt: number, seq: number }

function Toasts.new(): Queue
	return { items = {}, current = nil, endsAt = -math.huge, seq = 0 }
end

-- Olaydan bildirim anahtarı ve önceliği (bildirim yoksa nil).
local function describe(event: any): (string?, number?, string?, number?)
	local kind = event.kind
	if kind == "box_opened" and event.result then
		local tier = event.result.tier
		local p = Toasts.TIER_PRIORITY[tier]
		if p then
			return "tier:" .. tier, p, tier, 0
		end
		return nil, nil, nil, nil
	end
	local p = Toasts.KIND_PRIORITY[kind]
	if not p then
		return nil, nil, nil, nil
	end
	if kind == "tip" then
		return "tip", p, nil, event.amount or 0
	elseif kind == "auto_sold" then
		return "auto_sold", p, tostring(event.count or 1), event.price or 0
	elseif kind == "level_up" then
		return "level", p, tostring(event.level), 0
	elseif kind == "badge" then
		return "badge:" .. tostring(event.id), p, event.id, 0
	elseif kind == "tier_up" then
		return "tier_up", p, event.id, 0
	end
	return kind, p, nil, 0
end

-- Olay ekler (birleştirir). Kuyruk yerinde değişir.
function Toasts.push(q: Queue, event: any)
	local key, priority, param, amount = describe(event)
	if not key or not priority then
		return
	end
	for _, item in q.items do
		if item.key == key then
			item.count += 1
			item.amount += amount or 0
			if key == "level" then
				item.param = param -- en yüksek seviye gösterilir
			end
			return
		end
	end
	q.seq += 1
	table.insert(q.items, { key = key, kind = event.kind, priority = priority, count = 1, amount = amount or 0, param = param, seq = q.seq })
	if #q.items > Toasts.MAX_QUEUE then
		local low = 1
		for i, item in q.items do
			if item.priority < q.items[low].priority or (item.priority == q.items[low].priority and item.seq > q.items[low].seq) then
				low = i
			end
		end
		table.remove(q.items, low)
	end
end

function Toasts.pushAll(q: Queue, events: { any })
	for _, e in events do
		Toasts.push(q, e)
	end
end

local function text(t: Toast): string
	local k = t.key
	if string.sub(k, 1, 5) == "tier:" then
		local name = Strings.tier(t.param :: string)
		return if t.count > 1 then Strings.get("toast_tier_many", { n = t.count, tier = name }) else Strings.get("toast_tier", { tier = name })
	elseif k == "tip" then
		return Strings.get("toast_tip", { amount = Economy.format(t.amount) })
	elseif k == "auto_sold" then
		return Strings.get("toast_auto_sold", { amount = Economy.format(t.amount) })
	elseif k == "level" then
		return Strings.get("toast_level", { level = t.param })
	elseif string.sub(k, 1, 6) == "badge:" then
		local key = "achievement_" .. tostring(t.param)
		return Strings.get("toast_badge", { name = if Strings.TEXT[key] then Strings.get(key) else tostring(t.param) })
	elseif k == "tier_up" then
		local key = "cafe_tier_" .. tostring(t.param)
		return Strings.get("toast_tier_up", { name = if Strings.TEXT[key] then Strings.get(key) else tostring(t.param) })
	elseif k == "quest_complete" then
		return if t.count > 1 then Strings.get("toast_quest_many", { n = t.count }) else Strings.get("toast_quest")
	elseif k == "new_species" then
		return if t.count > 1 then Strings.get("toast_new_species_many", { n = t.count }) else Strings.get("toast_new_species")
	end
	return k
end

-- Gösterilecek bildirim: süren varsa o; yoksa en yüksek öncelikli (eşitlikte ilk gelen). Yoksa nil.
function Toasts.next(q: Queue, now: number): { text: string, key: string, priority: number, count: number, endsAt: number }?
	if q.current and now < q.endsAt then
		local c = q.current :: Toast
		return { text = text(c), key = c.key, priority = c.priority, count = c.count, endsAt = q.endsAt }
	end
	q.current = nil
	if #q.items == 0 then
		return nil
	end
	local best = 1
	for i, item in q.items do
		local b = q.items[best]
		if item.priority > b.priority or (item.priority == b.priority and item.seq < b.seq) then
			best = i
		end
	end
	local t = table.remove(q.items, best) :: Toast
	q.current = t
	q.endsAt = now + (if t.priority >= 70 then Toasts.LONG else Toasts.SHORT)
	return { text = text(t), key = t.key, priority = t.priority, count = t.count, endsAt = q.endsAt }
end

return Toasts
