-- S4.7 Tutorial: adım sırası, tek ipucu, olaylarla ilerleme, süreli adım, onay, atlama, GameActions.
local CafeSave = require("../src/shared/CafeSave")
local GameActions = require("../src/shared/GameActions")
local HudModel = require("../src/shared/HudModel")
local Strings = require("../src/shared/Strings")
local Tutorial = require("../src/shared/Tutorial")

local NOW = 1_790_000_000

return function(t)
	t.test("altın liste ve ipuçları Strings'te", function()
		local golden = { "open_box", "see_cat", "serve", "pet", "upgrade", "index" }
		for i, id in golden do
			t.eq(Tutorial.STEPS[i].id, id, "adım " .. i)
			t.ok(Strings.TEXT[Tutorial.STEPS[i].hint] ~= nil, "ipucu " .. id)
		end
	end)

	t.test("adım makinesi: olay, süre, yanlış olay, onay; bitince ipucu yok", function()
		local s = Tutorial.newState(NOW)
		t.eq(Tutorial.hint(s).id, "open_box", "ilk ipucu")
		s = Tutorial.onEvents(s, { { kind = "customer_served" } }, NOW + 1)
		t.eq(s.step, 1, "sıra dışı olay ilerletmez")
		s = Tutorial.onEvents(s, { { kind = "box_opened" } }, NOW + 2)
		t.eq(Tutorial.hint(s).id, "see_cat", "kedi")
		s = Tutorial.onEvents(s, {}, NOW + 4)
		t.eq(s.step, 2, "süre dolmadı")
		local done
		s, done = Tutorial.onEvents(s, { { kind = "customer_served" } }, NOW + 8)
		t.eq(done[1], "see_cat", "süre doldu")
		t.eq(done[2], "serve", "aynı olay sonraki adımı da bitirir")
		t.eq(Tutorial.ack(s, "index", NOW), nil, "erken onay yok")
		s = Tutorial.onEvents(s, { { kind = "cat_petted" }, { kind = "upgrade_bought" } }, NOW + 9)
		t.eq(Tutorial.hint(s).id, "index", "son adım")
		s = Tutorial.ack(s, "index", NOW + 10) :: any
		t.ok(Tutorial.done(s), "bitti")
		t.eq(Tutorial.hint(s), nil, "ipucu yok")
		t.ok(Tutorial.done(Tutorial.skip(Tutorial.newState(NOW))), "atlama")
	end)

	t.test("GameActions + HudModel: ilk kutu rehberi ilerletir; atla; HUD tek ipucu", function()
		local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
		local ctx = { now = NOW, random = function()
			return 0.5
		end, session = GameActions.newSession() }
		t.eq(HudModel.build(data, ctx).tutorial.id, "open_box", "HUD ipucu")
		local _, _, events = GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx)
		local step
		for _, e in events do
			if e.kind == "tutorial_step" then
				step = e
			end
		end
		t.eq(step.id, "open_box", "olay")
		t.eq(step.next.id, "see_cat", "sonraki")
		t.ok((GameActions.apply(data, { kind = "tutorialSkip" }, ctx)), "atla")
		t.eq(HudModel.build(data, ctx).tutorial, nil, "ipucu yok")
		local _, r = GameActions.apply(data, { kind = "tutorialSkip" }, ctx)
		t.eq(r, "nothing", "ikinci atlama")
	end)
end
