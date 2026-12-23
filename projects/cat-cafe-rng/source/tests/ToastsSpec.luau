-- S4.9 Toasts: tek bildirim, öncelik, birleştirme, süre, kuyruk tavanı, gerçek GameActions olayları.
local CafeSave = require("../src/shared/CafeSave")
local GameActions = require("../src/shared/GameActions")
local Toasts = require("../src/shared/Toasts")

local function box(tier)
	return { kind = "box_opened", result = { tier = tier } }
end

return function(t)
	t.test("öncelik: Unique > Mythic > seviye > görev > bahşiş; tek bildirim ve süre", function()
		local q = Toasts.new()
		Toasts.pushAll(q, { { kind = "tip", amount = 5 }, { kind = "quest_complete" }, { kind = "level_up", level = 4 }, box("Mythic"), box("Unique"), box("Common") })
		local order = {}
		local now = 0
		while true do
			local shown = Toasts.next(q, now)
			if not shown then
				break
			end
			t.eq(Toasts.next(q, now + 0.1).key, shown.key, "süre dolmadan aynı bildirim")
			table.insert(order, shown.key)
			now = shown.endsAt
		end
		t.eq(table.concat(order, ","), "tier:Unique,tier:Mythic,level,quest_complete,tip", "sıra (Common bildirimsiz)")
	end)

	t.test("birleştirme: +3 Rare, bahşiş toplanır, seviye en yükseği; metinler", function()
		local q = Toasts.new()
		Toasts.pushAll(q, { box("Rare"), box("Rare"), box("Rare"), { kind = "tip", amount = 1500 }, { kind = "tip", amount = 500 }, { kind = "level_up", level = 5 }, { kind = "level_up", level = 6 } })
		local a = Toasts.next(q, 0) :: any
		t.eq(a.text, "Level 6!", "seviye önce, en yüksek")
		local b = Toasts.next(q, a.endsAt) :: any
		t.eq(b.text, "+3 Rare cats!", "birleşti")
		local c = Toasts.next(q, b.endsAt) :: any
		t.eq(c.text, "+2K tip", "toplandı")
		t.eq(Toasts.next(q, c.endsAt), nil, "boş")
	end)

	t.test("kuyruk tavanı en düşük önceliği atar; gerçek olaylar hata vermez", function()
		local q = Toasts.new()
		for i = 1, 30 do
			Toasts.push(q, { kind = "badge", id = "b" .. i })
		end
		Toasts.push(q, box("Legendary"))
		t.eq(#q.items, Toasts.MAX_QUEUE, "tavan")
		t.eq(Toasts.next(q, 0).key, "tier:Legendary", "yüksek öncelik kaldı")
		local data = CafeSave.default(0, { startingCash = 0 } :: any)
		local ctx = { now = 0, random = function()
			return 0.2
		end, session = GameActions.newSession() }
		local _, _, events = GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx)
		local q2 = Toasts.new()
		Toasts.pushAll(q2, events)
		local shown = Toasts.next(q2, 0)
		t.ok(shown == nil or type(shown.text) == "string", "metin")
	end)
end
