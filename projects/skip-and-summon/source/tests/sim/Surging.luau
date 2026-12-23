--!strict

-- Surging rotation is the same creature on every server for one 2h slot (GDD §8.4).

-- any: runner harness
return function(t: any)
	local Surging = t.load("common/shared/Util/Surging.luau")
	local Creatures = t.load("common/shared/Config/Creatures.luau")
	local World = t.load("common/shared/Config/World.luau")

	local period = World.surgingPeriodSec
	t.assertEq(period, 7200, "Surging rotates every 2h")

	for lakeId = 1, 3 do
		local id = Surging.creatureId(lakeId, 100)
		t.assertEq(id, Surging.creatureId(lakeId, 100), `lake {lakeId} is stable`)
		t.assertEq(id, Surging.creatureId(lakeId, period - 1), `lake {lakeId} stays for the whole slot`)
		local def = Creatures.byId[id]
		t.assertEq(def.lake, lakeId, `lake {lakeId} Surging creature belongs to that lake`)
		t.assertEq(def.tier == "Secret", false, `lake {lakeId} Surging creature is not Secret`)
	end

	t.assertEq(Surging.creatureId(9, 0), nil, "a lake with no roster has no Surging creature")
	t.assertEq(Surging.endsAt(100), period, "the first slot ends at 2h")
	t.assertEq(Surging.endsAt(period), period * 2, "the next slot ends one period later")

	local roster = Surging.roster(100)
	t.assertEq(#roster, 3, "the wire roster has one id per MVP lake")
	t.assertEq(roster[1], Surging.creatureId(1, 100), "roster slot 1 is Pebble Pond")
	t.assertEq(roster[2], Surging.creatureId(2, 100), "roster slot 2 is Plinkwillow Lake")
	t.assertEq(roster[3], Surging.creatureId(3, 100), "roster slot 3 is Blinkfrost Lake")
end
