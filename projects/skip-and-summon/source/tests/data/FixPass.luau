--!strict

return function(t: any)
	local eq = t.assertEq
	local Profile = t.load("common/server/ProfileSchema.luau")
	local Owner = t.load("common/server/OwnerSnapshot.luau")
	local Catch = t.load("common/server/Pipeline/CatchToAquarium.luau")
	local Gift = t.load("common/server/GiftRules.luau")
	local Model = t.load("common/client/Util/AquariumModel.luau")
	local Store = t.load("common/client/Util/ClientStore.luau")
	local Reveal = t.load("common/client/Util/RevealView.luau")
	local function state(data)
		local s = Store.applyDelta(Store.empty(), Owner.project(data))
		s.lake = data.Lakes.Current
		return s
	end
	local function enabled(rows, id)
		for _, row in rows do
			if row.id == id and row.enabled then
				return row
			end
		end
		return nil
	end
	local function action(data, selected, head, value, confirm)
		local rows = Model.rows(state(data), selected, confirm == true, false)
		local id = head .. ":" .. tostring(value)
		local row = enabled(rows, id)
		eq(row ~= nil, true, "available Aquarium action " .. id)
		return tonumber(string.split(row.id, ":")[2])
	end
	local function add(data, id, lake)
		return Catch.insert(data, { id = id, m = {}, s = false, h = false, t = 1, lake = lake or 1, ob = false })
	end
	local data = Profile.template()
	data.Onboarding.Step = 4
	data.Settings.AutoPlace = 0
	data.NextUid = 42
	local context = {
		data = data,
		lakeId = 1,
		throwIndex = 4,
		chain = { steps = 6, bestChain = 2 },
		weekId = 1,
		bigBucket = false,
		now = 100,
	}
	local kept = Catch.resolve(context, { tier = "Rare", creatureId = 105, muts = {}, shiny = false, huge = false })
	eq(kept.autoPlaced, false, "Keep leaves catch in the bucket")
	local uid = action(data, 0, "creature", kept.uid)
	eq(Catch.lock(data, action(data, uid, "lock", uid), true), true, "lock kept UID")
	uid = action(data, 0, "creature", uid)
	local ok, first = Catch.place(data, action(data, uid, "place", uid), 1, false)
	eq(ok, true, "place locked catch")
	eq(first, true, "first placement emits after commit")
	eq(data.Onboarding.Step, 5, "FirstPlace persisted")
	local _, failed = Catch.place(data, uid, 1, false)
	eq(failed, false, "failed place emits nothing")
	eq(Catch.unplace(data, action(data, uid, "remove", 1), false), true, "remove locked UID")
	uid = action(data, 0, "creature", uid)
	eq(enabled(Model.rows(state(data), uid, false, false), "gift:" .. uid), nil, "locked catch cannot be gifted")
	eq(Catch.lock(data, action(data, uid, "lock", uid), false), true, "unlock removed UID")
	local again, repeatEvent = Catch.place(data, action(data, uid, "place", uid), 2, false)
	eq(again, true, "re-place removed UID")
	eq(repeatEvent, false, "no duplicate FirstPlace")
	eq(Catch.unplace(data, action(data, uid, "remove", 2), false), true, "remove before gift")
	uid = action(data, 0, "creature", uid)
	local to = Profile.template()
	local transfer = "fixpass-gift-0001"
	eq(Gift.reserve(data, transfer, action(data, uid, "gift", uid), 2, 1000), true, "gift the selected UID")
	eq(Model.batch(state(data), true).eligible, 0, "pending gifts stay out of sales")
	eq(Catch.lock(data, uid, true), false, "pending gift cannot change lock state")
	local delivered = Gift.deliver(data, to, transfer, 1001, "Sender", false)
	eq(to.Creatures[tostring(delivered)].id, 105, "gift reaches recipient")
	eq(Gift.finalize(data, transfer, 1002), true, "gift finalizes")
	eq(#state(data).inventory, 0, "gift leaves sender's rows")

	local koi = add(data, 901)
	data.Lakes.Current = 3
	local item = state(data).inventory[1]
	eq(item.lake, 1, "owner wire keeps event origin")
	eq(Model.sellCoins(item, 3), 360, "Koi at Blinkfrost still displays 360")
	local other = add(data, 301, 3)
	data.Aquarium.Placed = { koi, other }
	eq(Reveal.placement(2, state(data).inventory, 50).weakestSlot, 1, "origin selects weakest slot")
	data.Aquarium.Placed = {}
	uid = action(data, 0, "creature", koi)
	uid = action(data, uid, "sellask", uid)
	local sold, paid = Catch.sell(data, { action(data, uid, "sell", uid, true) }, true)
	eq(sold, true, "single sale works")
	eq(paid, Model.sellCoins(item, 3), "Koi preview equals payout")

	local big = Profile.template()
	for _ = 1, 149 do
		add(big, 105)
	end
	local mythic = add(big, 109)
	local s = state(big)
	local rows, batch = Model.rows(s, 0, false, false)
	eq(#batch.uids, 50, "first wire batch capped")
	eq(batch.eligible, 149, "Mythic excluded")
	eq(enabled(rows, "bulk:confirm"), nil, "sale starts disarmed")
	local ask = enabled(rows, "bulk:ask")
	local review = Model.rows(s, 0, false, false, batch)
	eq(
		string.find(enabled(review, "creature:50").detail, "In this sale", 1, true) ~= nil,
		true,
		"last reviewed row is marked"
	)
	eq(string.find(enabled(review, "creature:51").detail, "In this sale", 1, true), nil, "next batch stays unmarked")
	eq(enabled(review, "bulk:cancel") ~= nil, true, "cancel alongside confirm")
	eq(enabled(review, "bulk:confirm").detail, ask.detail, "same count and price at confirmation")
	eq(string.find(ask.detail, tostring(batch.coins), 1, true) ~= nil, true, "shows exact coins")
	eq(enabled(Model.rows(s, 0, false, true, batch), "bulk:confirm"), nil, "toggle invalidates confirmation")
	eq(enabled(Model.rows(s, 0, false, false, nil), "bulk:confirm"), nil, "cancel clears confirmation")
	s.inventory[1].uid = 222
	eq(Model.matches(batch, Model.batch(s, false)), false, "equal-value UID swap invalidates confirmation")
	Catch.lock(big, 1, true)
	eq(Model.matches(batch, Model.batch(state(big), false)), false, "lock invalidates confirmation")
	eq(Catch.sell(big, batch.uids, false), false, "server rejects stale batch atomically")
	eq(big.Coins, 0, "no partial payout")
	Catch.lock(big, 1, false)
	for _, count in { 50, 50, 49 } do
		local current = Model.batch(state(big), false)
		eq(#current.uids, count, "next explicit batch size")
		local success, coins = Catch.sell(big, current.uids, current.includeMythic)
		eq(success, true, "confirmed UIDs sold")
		eq(coins, current.coins, "batch preview equals actual payout")
		for _, id in current.uids do
			eq(big.Creatures[tostring(id)], nil, "sold reviewed UID " .. id)
		end
	end
	eq(state(big).inventory[1].uid, mythic, "excluded UID remains")
	eq(Model.batch(state(big), true).uids[1], mythic, "Mythic-only bucket can opt in")

	local wide = Profile.template()
	for _ = 1, 51 do
		add(wide, 101)
	end
	local firstBatch = Model.batch(state(wide), false)
	eq(#firstBatch.uids, 50, "51 catches preview first 50")
	eq(Catch.sell(wide, firstBatch.uids, false), true, "50-item wire sale succeeds")
	eq(Model.batch(state(wide), false).uids[1], 51, "51st requires separate review")

	local Input = t.load("common/client/Util/InputMap.luau")
	local Focus = t.load("common/client/Util/FocusPlan.luau")
	eq(Input.menu("DPadUp"), "Aquarium", "controller enters Aquarium")
	local ids = {}
	for _, row in rows do
		if row.enabled then
			table.insert(ids, row.id)
		end
	end
	local cursor = Focus.initial("default", ids)
	for _, dest in { "Pets", "Jobs", "Invite" } do
		for _ = 1, #ids do
			if cursor == "nav:" .. dest then
				break
			end
			cursor = Focus.step(ids, cursor, "down", 1)
		end
		eq(cursor, "nav:" .. dest, "D-pad reaches " .. dest)
	end
	eq(Input.closeMenu("ButtonB"), true, "controller returns from panel")

	local Layout = t.load("common/client/Util/LayoutPlan.luau")
	for _, size in { { 844, 390 }, { 390, 844 }, { 568, 320 }, { 320, 568 }, { 1280, 720 } } do
		local x, y = size[1], size[2]
		local hud = Layout.hud(x, y)
		local slate = Layout.slate(hud)
		eq(math.min(slate.buttonW, slate.buttonH) * hud.scale >= 44, true, `Slate touch size {x}x{y}`)
		if x == 568 then
			eq(slate.stack, true, "narrow Slate stacks")
		end
		for _, inset in { 0, 54 } do
			for _, page in { "actions", "place", "tank", "sell" } do
				local p = Reveal.layout(x, y - inset, page)
				eq(p.bodyH > 0 and p.bodyY + p.bodyH + 8 <= p.actionY, true, `{page} clears rewards {x}x{y}`)
				eq(
					p.width <= x and p.height <= y - inset and math.min(p.buttonW, p.buttonH) >= 44,
					true,
					"safe reveal touch bounds"
				)
				eq(p.stack or 3 * p.buttonW + 16 <= p.width - 24, true, "actions fit without overlap")
			end
		end
	end

	local Quests = t.load("common/server/QuestBoard.luau")
	local Loadout = t.load("common/server/Pipeline/Loadout.luau")
	local quest = Profile.template()
	local now = 1797759200
	Quests.sync(quest, now)
	local daily = quest.Quests.Daily[3]
	eq(daily.id, "Reach a chain", "dealt chain quest")
	eq(daily.goal, 6, "goal saved at deal")
	Quests.progress(quest, daily.id, 6, now)
	quest.Lakes.Unlocked["2"] = true
	eq(Loadout.travel(quest, 2, false), true, "travel after completion")
	Quests.progress(quest, daily.id, 7, now + 1)
	eq(daily.goal, 6, "new best cannot raise goal")
	eq(Quests.claim(quest, 3, false, now + 1, 100), true, "claim after travel")
	eq(Quests.claim(quest, 3, false, now + 1, 100), false, "no repeat claim")

	local nextDay = now + 86400
	Quests.sync(quest, nextDay)
	for _, entry in quest.Quests.Daily do
		eq(entry.goal, Quests.target(entry.id, 2), "new day deals current lake goal")
	end
	local Night = t.load("common/server/NightRewards.luau")
	local player = Profile.template()
	for _, event in { { 4, "EyeChest", 8 }, { 11, "Lantern", 5 }, { 3, "BellBait", 1 } } do
		local id, kind, cap = event[1], event[2], event[3]
		for n = 1, cap do
			eq(Night.award(player, kind, id, kind, tostring(n)), true, "grant " .. kind)
			player = assert(Profile.migrate(player))
			eq(Night.award(player, kind, id, kind, tostring(n)), false, "reconnect rejects duplicate " .. kind)
		end
		eq(Night.award(player, kind, id, kind, "extra"), false, "reconnect preserves cap " .. kind)
	end
	eq(player.Coins, 2000, "night grants survive rejoin once")
	eq(Night.award(player, "next", 4, "EyeChest", "1"), true, "new slot resets targets")
	local overflow = Profile.template()
	overflow.LifetimeCoins = 9007199254740991
	eq(Night.award(overflow, "100", 4, "EyeChest", "1"), false, "failed grant rejects claim")
	eq(next(overflow.NightClaims), nil, "failed grant does not consume target")
	local full = Profile.template()
	for _ = 1, 50 do
		add(full, 105)
	end
	local ready, sale = Catch.prepareForToken(full, false)
	eq(ready, false, "full Rare bucket blocks issue")
	eq(sale, nil, "nothing sold")
	local notices = t.load("common/client/Util/NoticeMap.luau")
	eq(
		notices.text(notices.code.BucketFull),
		"Bucket full — place or sell a catch to make room.",
		"truthful bucket toast"
	)
end
