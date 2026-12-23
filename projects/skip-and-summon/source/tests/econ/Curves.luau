--!strict

-- any: runner harness
return function(t: any)
	local Formulas = t.load("common/shared/Util/Formulas.luau")
	local Aquarium = t.load("common/shared/Config/Aquarium.luau")

	local slots = Formulas.totalCost(Aquarium.slot.base, Aquarium.slot.growth, 8)
	t.assertEq(slots, 228233, "slots 7-14 charged sum")

	local filters = Formulas.totalCost(Aquarium.filter.base, Aquarium.filter.growth, 8)
	t.assertEq(filters, 115951, "filters 1-8 charged sum")
	t.assertEq(Formulas.stepCost(1000, 1.75, 3), 3062, "filter level 3 rounds half to even")

	t.assertEq(Aquarium.nightLightCosts[1], 60000, "Night Light 1")
	t.assertEq(Aquarium.nightLightCosts[2], 3000000, "Night Light 2")
	t.assertEq(Aquarium.nightLightCosts[3], 150000000, "Night Light 3")
	t.assertEq(Aquarium.nightLightCosts[4], 7500000000, "Night Light 4")

	t.assertEq(Formulas.incomeMinutes(0, 15, 100), 100, "income minutes floor")
	t.assertEq(Formulas.incomeMinutes(2, 15, 100), 1800, "income minutes above the floor")
end
