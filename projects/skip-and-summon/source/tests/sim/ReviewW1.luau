--!strict

-- Review W1/W3: snapshot ownership, shop Buy, stale quotes, board spacing,
-- portrait detail, tag walks, icon hosts, inspect, and resolved tank income.

return function(t: any)
	local ClientStore = t.load("common/client/Util/ClientStore.luau")
	local ShopModel = t.load("common/client/Util/ShopModel.luau")
	local ShopFlow = t.load("common/client/Util/ShopFlow.luau")
	local QuoteLatch = t.load("common/client/Util/QuoteLatch.luau")
	local BoardSchedule = t.load("common/client/Util/BoardSchedule.luau")
	local RateLimiter = t.load("common/server/Util/RateLimiter.luau")
	local LayoutPlan = t.load("common/client/Util/LayoutPlan.luau")
	local TagGate = t.load("common/client/Util/TagGate.luau")
	local PixelIcon = t.load("common/client/UI/PixelIcon.luau")
	local RowReuse = t.load("common/client/Util/RowReuse.luau")
	local InspectModel = t.load("common/client/Util/InspectModel.luau")
	local PlotIncome = t.load("common/client/Util/PlotIncome.luau")
	local TankRate = t.load("common/server/TankRate.luau")
	local Income = t.load("common/shared/Util/Income.luau")
	local Profile = t.load("common/server/ProfileSchema.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")

	local function findRow(rows, id: string)
		for _, row in rows do
			if row.id == id or row.text == id then
				return row
			end
		end
		return nil
	end

	local bought = ClientStore.applySnapshot(ClientStore.empty(), {
		oneTimeStarter = true,
		autoSkipPass = true,
	})
	bought.restricted = false
	local ownedBoosts = ShopModel.rows(bought, "Boosts", { pending = "", thanks = "" })
	local starter = findRow(ownedBoosts, "Starter Pack")
	t.assertEq(starter ~= nil, true, "starter pack is on the snapshot")
	assert(starter ~= nil, "starter")
	t.assertEq(starter.enabled, false, "owned starter is disabled")
	t.assertEq(string.find(starter.detail, Strings.shop.already, 1, true) ~= nil, true, "snapshot says already bought")

	local restricted = ClientStore.applySnapshot(ClientStore.empty(), {
		oneTimeRestricted = true,
	})
	restricted.restricted = true
	local restrictedRows = ShopModel.rows(restricted, "Robux", { pending = "", thanks = "" })
	local restrictedCard = findRow(restrictedRows, "Restricted Starter")
	t.assertEq(restrictedCard ~= nil, true, "restricted starter card")
	assert(restrictedCard ~= nil, "restricted starter")
	t.assertEq(restrictedCard.enabled, false, "owned restricted starter is disabled")
	t.assertEq(
		string.find(restrictedCard.detail, Strings.shop.already, 1, true) ~= nil,
		true,
		"restricted starter comes from the snapshot"
	)

	local pending, thanks = ShopFlow.purchaseFinished("product:1", true, true)
	t.assertEq(pending, "product:1", "one-time purchase stays confirming")
	t.assertEq(thanks, "", "marketplace success is not ownership")
	local waiting = ClientStore.empty()
	waiting.restricted = false
	local confirming = ShopModel.rows(waiting, "Boosts", { pending = pending, thanks = thanks })
	local confirmingCard = findRow(confirming, "Starter Pack")
	t.assertEq(confirmingCard ~= nil, true, "unconfirmed starter card")
	assert(confirmingCard ~= nil, "confirming starter")
	t.assertEq(string.find(confirmingCard.detail, Strings.shop.pending, 1, true) ~= nil, true, "confirming copy")
	t.assertEq(string.find(confirmingCard.detail, Strings.shop.already, 1, true) == nil, true, "prompt does not own it")

	local settled = ClientStore.empty()
	settled.restricted = false
	settled.oneTime = { StarterPack = true }
	local held = ShopModel.rows(settled, "Boosts", { pending = "product:1", thanks = "" })
	local heldCard = findRow(held, "Starter Pack")
	t.assertEq(heldCard ~= nil, true, "settled starter card")
	assert(heldCard ~= nil, "held starter")
	t.assertEq(
		string.find(heldCard.detail, Strings.shop.already, 1, true) ~= nil,
		true,
		"snapshot wins over confirming"
	)
	t.assertEq(string.find(heldCard.detail, Strings.shop.pending, 1, true) == nil, true, "owned row is not confirming")

	local passRows = ShopModel.rows(bought, "Robux")
	local ownedPass = findRow(passRows, "pass:AutoSkip")
	t.assertEq(ownedPass ~= nil, true, "pass from snapshot")
	assert(ownedPass ~= nil, "owned pass")
	t.assertEq(ownedPass.enabled, false, "owned pass is not a prompt")
	t.assertEq(string.find(ownedPass.detail, Strings.shop.owned, 1, true) ~= nil, true, "pass owned label")

	local fresh = ClientStore.empty()
	fresh.restricted = false
	local robux = ShopModel.rows(fresh, "Robux")
	local pass = findRow(robux, "pass:AutoSkip")
	t.assertEq(pass ~= nil, true, "unowned pass row")
	assert(pass ~= nil, "pass")
	t.assertEq(pass.enabled, false, "unpublished pass shows Coming soon")
	t.assertEq(string.find(pass.detail, Strings.shop.soon, 1, true) ~= nil, true, "pass Coming soon copy")
	local passDetail, passLabel, passOn = ShopFlow.detail(pass.id, true, pass.detail)
	t.assertEq(passOn, true, "pass detail action is on")
	t.assertEq(passLabel, Strings.shop.buy, "pass detail says Buy")
	t.assertEq(passDetail, `detail:{pass.id}`, "pass detail id")
	t.assertEq(ShopFlow.pickFirst(pass.id, false, "Shop"), true, "first pass click only selects")
	t.assertEq(ShopFlow.pickFirst(pass.id, true, "Shop"), false, "detail click continues")
	t.assertEq(ShopFlow.route(pass.id), "pass", "second activate is the pass prompt")

	local star = findRow(robux, "Starburst")
	t.assertEq(star ~= nil, true, "starburst row")
	assert(star ~= nil, "starburst")
	t.assertEq(star.enabled, false, "unpublished cosmetic shows Coming soon")
	t.assertEq(string.find(star.detail, Strings.shop.soon, 1, true) ~= nil, true, "cosmetic Coming soon copy")
	t.assertEq(string.sub(star.id, 1, 9), "cosmetic:", "starburst is a cosmetic row")
	local starDetail, starLabel, starOn = ShopFlow.detail(star.id, true, star.detail)
	t.assertEq(starOn, true, "cosmetic detail action is on")
	t.assertEq(starLabel, Strings.shop.buy, "cosmetic detail says Buy")
	t.assertEq(starDetail, `detail:{star.id}`, "cosmetic detail id")
	t.assertEq(ShopFlow.pickFirst(star.id, true, "Shop"), false, "cosmetic detail click continues")
	t.assertEq(ShopFlow.route(star.id), "cosmetic", "second activate is the cosmetic prompt")

	t.assertEq(ShopFlow.pendingAfter("details", "", 3), "", "details does not lock the row")
	t.assertEq(ShopFlow.pendingAfter("dismiss", "product:3", 3), "", "closing the quote clears confirming")
	local potionRows = ShopModel.rows(fresh, "Boosts", { pending = "", thanks = "" })
	local potion = findRow(potionRows, "Luck Potion")
	t.assertEq(potion ~= nil, true, "luck potion row")
	assert(potion ~= nil, "luck potion")
	t.assertEq(potion.enabled, false, "unpublished potion shows Coming soon")
	t.assertEq(string.find(potion.detail, Strings.shop.soon, 1, true) ~= nil, true, "potion Coming soon copy")
	t.assertEq(string.find(potion.detail, "39 R$", 1, true) ~= nil, true, "luck potion still shows 39 R$")

	local staleOdds, staleCompare = QuoteLatch.present(true, "12%", "Legendary")
	t.assertEq(staleOdds, "", "stale quote clears the odds")
	t.assertEq(staleCompare, "", "stale quote clears the compare line")
	t.assertEq(QuoteLatch.buyActive(true, true, true, false), false, "redraw cannot turn Buy back on")
	t.assertEq(QuoteLatch.request("Flight"), false, "flight does not request a quote")
	t.assertEq(QuoteLatch.request("Await"), false, "await does not request a quote")
	t.assertEq(QuoteLatch.request("Reveal"), false, "reveal does not request a quote")
	t.assertEq(QuoteLatch.request("Power"), true, "power can request a quote")
	t.assertEq(QuoteLatch.request("Angle"), true, "angle can request a quote")
	t.assertEq(QuoteLatch.request("Boot"), true, "boot can request a quote")

	BoardSchedule.setMenuBusy(false)
	local burst = RateLimiter.create(0.5, 2)
	local origin = 1000
	burst.lastRefill = origin
	local accepted = 0
	for _ = 1, 4 do
		if RateLimiter.tryConsume(burst, 0.5, 2, origin) then
			accepted += 1
		end
	end
	t.assertEq(accepted, 2, "one frame accepts two leaderboard requests")

	local bucket = RateLimiter.create(0.5, 2)
	bucket.lastRefill = origin
	local queue = BoardSchedule.requests(false)
	local sent: { { board: number, scope: number, at: number } } = {}
	local last = -1
	local now = origin
	for _ = 1, 40 do
		if #sent >= 4 or #queue == 0 then
			break
		end
		if BoardSchedule.ready(last, now, false) and RateLimiter.tryConsume(bucket, 0.5, 2, now) then
			local job = table.remove(queue, 1)
			if job ~= nil then
				table.insert(sent, { board = job.board, scope = job.scope, at = now })
				last = now
			end
		end
		now += 0.5
	end
	t.assertEq(#sent, 4, "spaced requests deliver all four boards")
	t.assertEq(sent[2].at - sent[1].at >= 2, true, "the second board waits two seconds")
	local topScope = -1
	for _, job in sent do
		if job.board == 4 then
			topScope = job.scope
		end
	end
	t.assertEq(topScope, 1, "top aquariums starts on the weekly scope")
	t.assertEq(BoardSchedule.scope(1, false), 0, "world boards default to global")
	t.assertEq(BoardSchedule.scope(1, true), 2, "server toggle is this server")
	t.assertEq(BoardSchedule.scope(4, true), 2, "top aquariums can switch to this server")
	t.assertEq(BoardSchedule.ready(-1, 0, true), false, "a menu request yields the world queue")
	BoardSchedule.setMenuBusy(false)

	local _, _, scaleY, offsetY = LayoutPlan.menu("Shop", 390, 844)
	local panelH = scaleY * 844 + offsetY
	local detail = LayoutPlan.portraitDetail(panelH, true)
	t.assertEq(detail.bottom <= panelH - 56, true, "portrait detail stays inside the panel")
	t.assertEq(detail.action >= 44, true, "portrait action is at least 44 px")
	t.assertEq(detail.height > 0, true, "portrait detail has height")

	local live: { [string]: any } = {}
	local roster = {
		{ key = "1:1", plot = 1, slot = 1, creatureId = 101 },
	}
	t.assertEq(TagGate.heartbeat(live, roster), 1, "the first heartbeat arms the model")
	t.assertEq(TagGate.heartbeat(live, roster), 0, "the same roster does not walk descendants")

	PixelIcon.reset()
	local memory: { [string]: string } = {}
	local function paint(rows): number
		local rebuilt = 0
		for _, row in rows do
			if string.sub(row.art, 1, 5) == "icon:" then
				local key = string.sub(row.art, 6)
				local text = `{row.id}\n{row.text}\n{row.detail}`
				if not RowReuse.keep(memory[row.id], text) then
					rebuilt += 1
					PixelIcon.retain(key)
					memory[row.id] = text
				end
			end
		end
		return rebuilt
	end
	local iconRows = ShopModel.rows(fresh, "Robux")
	local firstPaint = paint(iconRows)
	local hosts = PixelIcon.hosts()
	t.assertEq(firstPaint > 0, true, "shop icons are rasterised")
	t.assertEq(paint(iconRows), 0, "unchanged rows are not rebuilt")
	t.assertEq(PixelIcon.hosts(), hosts, "a second spec does not add hosts")
	PixelIcon.reset()
	local unique = 0
	local seenKey: { [string]: boolean } = {}
	for _, row in iconRows do
		if string.sub(row.art, 1, 5) == "icon:" then
			local key = string.sub(row.art, 6)
			if seenKey[key] ~= true then
				seenKey[key] = true
				unique += 1
				t.assertEq(PixelIcon.retain(key), true, "first host for " .. key)
				t.assertEq(PixelIcon.retain(key), false, "second spec reuses " .. key)
			end
		end
	end
	t.assertEq(PixelIcon.hosts(), unique, "one pixel host per icon key")

	t.assertEq(InspectModel.screen(true), "Inspect", "own plot opens inspect")
	t.assertEq(InspectModel.screen(true) ~= "Aquarium", true, "own plot does not open the aquarium editor")
	t.assertEq(InspectModel.screen(false) ~= "Index", true, "another plot does not open the index")
	local house = ClientStore.empty()
	house.plotId = 1
	house.plots = {
		{
			plot = 1,
			slots = {
				{ creatureId = 101, muts = { 1 }, shiny = false, huge = false },
				{ creatureId = 101, muts = {}, shiny = true, huge = false },
			},
			decor = {},
			shells = 0,
			incomePerSec = 0,
		},
	}
	local card = InspectModel.card(house, 1, 1, 101)
	t.assertEq(card.title, "Mossback Minnow", "inspect shows the creature name")
	t.assertEq(string.find(card.body, "Common", 1, true) ~= nil, true, "inspect shows the rarity")
	t.assertEq(string.find(card.body, "Glowing", 1, true) ~= nil, true, "inspect shows the mutation")
	for _, row in card.rows do
		t.assertEq(string.find(row.id, "sell", 1, true) == nil, true, "inspect has no sell")
		t.assertEq(string.find(row.id, "remove", 1, true) == nil, true, "inspect has no remove")
		t.assertEq(string.find(row.id, "place", 1, true) == nil, true, "inspect has no place")
	end
	local rosterEntries = InspectModel.roster(house, 1)
	local nxt = InspectModel.step(rosterEntries, 1, 1)
	t.assertEq(nxt ~= nil, true, "next creature")
	assert(nxt ~= nil, "next")
	t.assertEq(nxt.slot, 2, "next walks slot order")
	t.assertEq(LayoutPlan.inspect(390, 844).oy, 120, "phone inspect is 120 px")
	t.assertEq(LayoutPlan.inspect(1280, 720).ox, 240, "desktop inspect is 240 px")

	local data = Profile.template()
	data.Aquarium.Filter = 10
	data.Aquarium.Placed[1] = 1
	data.Creatures["1"] = {
		id = 101,
		m = {},
		s = false,
		h = false,
		t = 0,
		lake = 1,
		ob = false,
	}
	local rec = { id = 101, m = {}, s = false, h = false, lake = 1 }
	local tank = TankRate.tank(data, 2, true)
	local sum = Income.creatureIncome(rec)
	local resolved = Income.aquariumIncome({
		placed = { rec },
		filter = 10,
	}, {
		coinsPass = true,
		eventIncomeMult = 1,
	})
	t.assertNear(tank.incomePerSec, resolved, 1e-6, "tank income is the server rate")
	t.assertNear(tank.incomePerSec, sum * 4, 1e-4, "filter 10 and the coins pass")
	t.assertEq(math.abs(tank.incomePerSec - sum) > 0.01, true, "neighbour rate is not the raw sum")
	t.assertNear(
		PlotIncome.shown(2, 1, 0, tank.incomePerSec),
		tank.incomePerSec,
		1e-9,
		"neighbour uses the reported rate"
	)
	t.assertEq(PlotIncome.shown(1, 1, 9, tank.incomePerSec), 9, "the owner keeps the live rate")
end
