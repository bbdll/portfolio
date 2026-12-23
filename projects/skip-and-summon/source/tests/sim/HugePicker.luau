--!strict

-- any: runner harness
return function(t: any)
	local AquariumController = t.load("common/client/Controllers/AquariumController.luau")
	local LayoutPlan = t.load("common/client/Util/LayoutPlan.luau")
	local Presentation = t.load("common/client/Util/Presentation.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")

	local function held(slot: number, huge: boolean, creatureId: number)
		return {
			slot = slot,
			huge = huge,
			creatureId = creatureId,
		}
	end

	local function nameOf(id: number): string
		if id == 7 then
			return "Pebble Newt"
		end
		if id == 8 then
			return "Glass Kip"
		end
		if id == 9 then
			return ""
		end
		return "Lantern Fry"
	end

	local function cards(rows: { any }, prefer: number?)
		return AquariumController.hugeCards(rows, prefer, nameOf)
	end

	AquariumController.setHugeSlot(nil)

	t.assertEq(#cards({}, nil), 0, "an empty tank hides the picker")
	t.assertEq(#cards({ held(1, true, 7) }, nil), 0, "one placed Huge hides the picker")
	t.assertEq(#cards({ held(0, true, 7), held(2, true, 8) }, nil), 0, "a bucket Huge does not count as placed")
	t.assertEq(#cards({ held(1, false, 7), held(2, false, 8) }, nil), 0, "ordinary creatures hide the picker")
	t.assertEq(#cards({ held(1.5, true, 7), held(2, true, 8) }, nil), 0, "a fractional slot is not placed")

	local shown = cards({
		held(5, true, 8),
		held(2, false, 1),
		held(0, true, 3),
		held(5, true, 99),
		held(2, true, 7),
		{ slot = 0 / 0, huge = true, creatureId = 4 },
	}, nil)
	t.assertEq(#shown, 2, "two placed Huges open the picker")
	t.assertEq(shown[1].slot, 2, "cards run from the lowest slot")
	t.assertEq(shown[1].id, "huge:2", "card id is the slot")
	t.assertEq(shown[1].selected, true, "the lowest slot is selected by default")
	t.assertEq(shown[2].selected, false, "a higher slot waits for a pick")
	t.assertEq(shown[1].text, string.format(Strings.aquarium.displayHuge, "Pebble Newt"), "card names the creature")
	t.assertEq(shown[1].detail, string.format(Strings.aquarium.displayHugeOn, 2), "the shown card is marked")
	t.assertEq(shown[2].detail, string.format(Strings.aquarium.displayHugeOff, 5), "other cards stay unmarked")
	t.assertEq(
		shown[2].text,
		string.format(Strings.aquarium.displayHuge, "Glass Kip"),
		"a duplicate slot keeps the first creature"
	)

	local picked = cards({
		held(4, true, 8),
		held(1, true, 7),
		held(6, true, 9),
	}, 4)
	t.assertEq(picked[1].slot, 1, "slot 1 stays first")
	t.assertEq(picked[2].selected, true, "a placed pick is kept")
	t.assertEq(picked[2].detail, string.format(Strings.aquarium.displayHugeOn, 4), "the pick is marked")
	t.assertEq(
		picked[3].text,
		string.format(Strings.aquarium.displayHuge, Strings.reveal.huge),
		"a blank name falls back"
	)
	t.assertEq(picked[1].selected, false, "the default yields to a real pick")

	local fallback = cards({
		held(4, true, 8),
		held(1, true, 7),
	}, 9)
	t.assertEq(fallback[1].selected, true, "a missing pick returns to the lowest slot")
	t.assertEq(fallback[2].selected, false, "the higher slot is not implied")

	AquariumController.setHugeSlot(4)
	t.assertEq(AquariumController.getHugeSlot(), 4, "the pick lasts for the session")
	local session = cards({
		held(4, true, 8),
		held(1, true, 7),
	}, AquariumController.getHugeSlot())
	t.assertEq(session[2].selected, true, "the sheet reads the session pick")
	AquariumController.setHugeSlot(4.8)
	t.assertEq(AquariumController.getHugeSlot(), 4, "a fractional pick stores its slot")
	AquariumController.setHugeSlot(0)
	t.assertEq(AquariumController.getHugeSlot(), nil, "slot 0 clears the pick")
	AquariumController.setHugeSlot(0 / 0)
	t.assertEq(AquariumController.getHugeSlot(), nil, "NaN clears the pick")
	AquariumController.setHugeSlot(math.huge)
	t.assertEq(AquariumController.getHugeSlot(), nil, "infinity clears the pick")
	AquariumController.setHugeSlot(6)
	t.assertEq(AquariumController.getHugeSlot(), 6, "a pick is kept after its creature leaves")
	local gone = cards({
		held(4, true, 8),
		held(1, true, 7),
	}, AquariumController.getHugeSlot())
	t.assertEq(gone[1].selected, true, "a gone pick displays the lowest Huge")
	t.assertEq(AquariumController.getHugeSlot(), 6, "leaving the slot does not erase the session pick")
	AquariumController.setHugeSlot(nil)
	t.assertEq(AquariumController.getHugeSlot(), nil, "clearing restores the lowest-slot default")

	local _, _, _, _, rowMin = LayoutPlan.menu("Aquarium", 844, 390)
	t.assertEq(rowMin >= Presentation.minTouchPx, true, "aquarium rows meet the touch floor")
	t.assertEq(Presentation.minTouchPx, 44, "the touch floor is 44 px")
	t.assertEq(Presentation.gapPx >= 8, true, "card gaps stay at least 8 px")
	local portrait = LayoutPlan.touchPx(LayoutPlan.uiScale(390, 844))
	t.assertEq(portrait >= 44, true, "a phone touch target stays at least 44 px")
end
