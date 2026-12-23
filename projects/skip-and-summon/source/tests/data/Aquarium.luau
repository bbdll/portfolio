--!strict

-- Place, remove, sell, and the charged slot, filter, and Night Light prices (GDD §4.1, §5.4).

-- any: runner harness
return function(t: any)
	local Catch = t.load("common/server/Pipeline/CatchToAquarium.luau")
	local Profile = t.load("common/server/ProfileSchema.luau")
	local Upgrades = t.load("common/server/UpgradeRules.luau")
	local Aquarium = t.load("common/shared/Config/Aquarium.luau")
	local Formulas = t.load("common/shared/Util/Formulas.luau")

	local function creature(id: number, locked: boolean?)
		return {
			id = id,
			m = {},
			s = false,
			h = false,
			t = 1,
			lake = 1,
			ob = false,
			l = locked,
		}
	end

	local function add(data, id: number, locked: boolean?): number
		local uid = data.NextUid
		data.Creatures[tostring(uid)] = creature(id, locked)
		data.NextUid = uid + 1
		return uid
	end

	local function quiet(data)
		data.OneTime.WelcomeSplash = true
	end

	local tank = Profile.template()
	quiet(tank)
	local first = add(tank, 101, false)
	local second = add(tank, 103, false)
	t.assertEq(Catch.place(tank, first, 1, false), true, "an owned creature places into an empty slot")
	t.assertEq(tank.Aquarium.Placed[1], first, "slot 1 holds the placed uid")
	t.assertEq(Catch.place(tank, first, 2, false), false, "a placed creature cannot be placed again")
	t.assertEq(Catch.place(tank, second, 7, false), false, "a slot past the owned count is refused")
	t.assertEq(Catch.place(tank, second, 2, false), true, "a second creature takes the next empty slot")

	local swap = add(tank, 107, false)
	t.assertEq(Catch.place(tank, swap, 1, false), true, "placing into an occupied slot swaps")
	t.assertEq(tank.Aquarium.Placed[1], swap, "the new creature owns the slot")
	t.assertEq(tank.Creatures[tostring(first)] ~= nil, true, "the displaced creature stays in the bucket")
	t.assertEq(Catch.sell(tank, { first }, false), true, "the displaced creature can be sold from the bucket")
	t.assertEq(tank.Creatures[tostring(first)], nil, "the sold creature leaves the profile")
	t.assertEq(tank.Coins, 30, "a plain Pebble Common sells for 30")

	t.assertEq(Catch.sell(tank, { swap }, false), false, "a placed creature is not sold")
	t.assertEq(tank.Aquarium.Placed[1], swap, "a refused sale leaves the tank")

	t.assertEq(Catch.unplace(tank, 1, false, nil), true, "remove sends the creature to the bucket")
	t.assertEq(tank.Aquarium.Placed[1], 0, "the slot is empty after remove")
	t.assertEq(tank.Creatures[tostring(swap)] ~= nil, true, "remove keeps the creature")

	local locked = add(tank, 101, true)
	t.assertEq(Catch.sell(tank, { locked }, false), false, "a locked creature is not sold")
	t.assertEq(tank.Creatures[tostring(locked)] ~= nil, true, "a refused lock sale keeps the creature")

	local mythic = add(tank, 109, false)
	local beforeMythic = tank.Coins
	t.assertEq(Catch.sell(tank, { mythic }, false), false, "Mythic+ is excluded unless includeMythic is set")
	t.assertEq(tank.Coins, beforeMythic, "a refused Mythic sale pays nothing")
	t.assertEq(Catch.sell(tank, { mythic }, true), true, "includeMythic sells the Mythic")
	t.assertEq(tank.Coins - beforeMythic, 4500, "a base Mythic sells for 30 times 150")

	local full = Profile.template()
	quiet(full)
	for index = 1, 50 do
		full.Creatures[tostring(index)] = creature(101, false)
	end
	full.NextUid = 52
	local placed = 51
	full.Creatures[tostring(placed)] = creature(101, false)
	full.Aquarium.Placed[1] = placed
	t.assertEq(Catch.unplace(full, 1, false, nil), false, "remove refuses when the bucket is full")
	t.assertEq(full.Aquarium.Placed[1], placed, "a full bucket leaves the creature in the tank")

	local slots = Profile.template()
	slots.Coins = 228233
	local spent = 0
	for _ = 1, 8 do
		local bought, cost = Upgrades.buy(slots, "Slot")
		t.assertEq(bought, true, "slot purchase succeeds while coins remain")
		spent += cost
	end
	t.assertEq(spent, Formulas.totalCost(Aquarium.slot.base, Aquarium.slot.growth, 8), "slots 7-14 charge the formula")
	t.assertEq(spent, 228233, "slots 7-14 charge 228,233")
	t.assertEq(slots.Coins, 0, "the slot purchases spend those coins")
	t.assertEq(slots.Aquarium.Slots, 14, "eight purchases reach slot 14")
	t.assertEq(#slots.Aquarium.Placed, 14, "the tank array grows with the slots")
	local broke, _brokeCost = Upgrades.buy(slots, "Slot")
	t.assertEq(broke, false, "the next slot refuses at zero coins")
	t.assertEq(slots.Aquarium.Slots, 14, "a refused slot purchase does not add a slot")

	local pass = Profile.template()
	pass.Coins = 500
	t.assertEq(Upgrades.grantExtraSlots(pass), true, "the +6 Slots pass adds six slots once")
	t.assertEq(pass.Aquarium.Slots, 12, "6 slots plus the pass is 12")
	t.assertEq(Upgrades.grantExtraSlots(pass), false, "the pass does not add another six")
	local passBuy, passCost = Upgrades.buy(pass, "Slot")
	t.assertEq(passBuy, true, "the next coin slot still buys after the pass")
	t.assertEq(passCost, 500, "the pass does not skip the slot 7 price")
	t.assertEq(pass.Aquarium.Slots, 13, "the purchase adds one placeable slot on top of the pass")
	t.assertEq(pass.Coins, 0, "the slot 7 price is spent")

	local filters = Profile.template()
	filters.Coins = 115951
	local filterSpent = 0
	for _ = 1, 8 do
		local bought, cost = Upgrades.buy(filters, "Filter")
		t.assertEq(bought, true, "filter purchase succeeds while coins remain")
		filterSpent += cost
	end
	t.assertEq(filterSpent, 115951, "filters 1-8 charge 115,951")
	t.assertEq(filters.Aquarium.Filter, 8, "eight purchases reach filter 8")
	t.assertEq(filters.Coins, 0, "the filter purchases spend those coins")
	filters.Aquarium.Filter = 50
	filters.Coins = 1000
	local maxed, _maxCost = Upgrades.buy(filters, "Filter")
	t.assertEq(maxed, false, "filter 50 does not buy another level")
	t.assertEq(filters.Coins, 1000, "a maxed filter does not spend")

	local light = Profile.template()
	light.Coins = 60000
	local lit, lightCost = Upgrades.buy(light, "NightLight")
	t.assertEq(lit, true, "Night Light 1 buys")
	t.assertEq(lightCost, Aquarium.nightLightCosts[1], "Night Light 1 charges 60,000")
	t.assertEq(light.Aquarium.NightLight, 1, "Night Light advances one level")
	t.assertEq(light.Coins, 0, "Night Light spends its price")
	light.Aquarium.NightLight = 4
	light.Coins = Aquarium.nightLightCosts[4]
	local cappedLight, _lightCost = Upgrades.buy(light, "NightLight")
	t.assertEq(cappedLight, false, "Night Light stops at 4")
	t.assertEq(light.Coins, Aquarium.nightLightCosts[4], "a maxed Night Light does not spend")

	local decor = Profile.template()
	local pebble = Aquarium.decor[1]
	decor.Coins = pebble.cost
	local placedDecor, decorCost = Upgrades.buyDecor(decor, pebble.id, 1)
	t.assertEq(placedDecor, true, "Pebble Path places in an empty spot")
	t.assertEq(decorCost, 2000, "Pebble Path costs 2,000")
	t.assertEq(decor.Aquarium.Decor[1], pebble.id, "spot 1 stores the decor id")
	t.assertEq(decor.Coins, 0, "decor spends its price")
	decor.Coins = pebble.cost
	local again, _againCost = Upgrades.buyDecor(decor, pebble.id, 1)
	t.assertEq(again, false, "an occupied decor spot refuses")
	t.assertEq(decor.Coins, pebble.cost, "a refused decor purchase does not spend")
	local missing, _missingCost = Upgrades.buyDecor(decor, 99, 2)
	t.assertEq(missing, false, "an unknown decor id refuses")
	t.assertEq(decor.Aquarium.Decor[2], 0, "a refused decor id leaves the spot empty")
end
