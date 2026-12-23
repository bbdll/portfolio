--!strict

-- any: runner harness
return function(t: any)
	local Meter = t.load("common/shared/Util/Meter.luau")
	local MeterView = t.load("common/client/Util/MeterView.luau")
	local StonePath = t.load("common/client/Util/StonePath.luau")
	local CameraPlan = t.load("common/client/Util/CameraPlan.luau")
	local PartPool = t.load("common/client/Util/PartPool.luau")
	local RevealView = t.load("common/client/Util/RevealView.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")
	local Rarities = t.load("common/shared/Config/Rarities.luau")

	t.assertNear(MeterView.powerFill(0), 0, 1e-9, "power fill starts empty")
	t.assertNear(MeterView.powerFill(50), 0.5, 1e-9, "power fill is half")
	t.assertNear(MeterView.powerFill(140), 1, 1e-9, "power fill clamps")
	t.assertNear(MeterView.needleDegrees(0), -90, 1e-9, "angle 0 sits on the left")
	t.assertNear(MeterView.needleDegrees(22.5), 0, 1e-9, "angle 22.5 sits upright")
	t.assertNear(MeterView.needleDegrees(45), 90, 1e-9, "angle 45 sits on the right")

	local perfectMin, perfectMax = MeterView.perfectSpan("power")
	t.assertNear(perfectMin, 0.75, 1e-9, "power perfect window starts at 75")
	t.assertNear(perfectMax, 0.94, 1e-9, "power perfect window ends at 94")

	t.assertEq(MeterView.meterMs(100, 100, false), 0, "latency hides the first 150 ms")
	t.assertNear(MeterView.meterMs(100, 101.15, false), 1000, 1e-6, "one second of token time")
	t.assertNear(MeterView.meterMs(100, 120, true), 11850, 1e-6, "AFK freeze uses the 12 s eval")
	t.assertEq(MeterView.afkFrozen(100, 111.9, false), false, "11.9 s is still a live tap")
	t.assertEq(MeterView.afkFrozen(100, 112, false), true, "12 s is the AFK lock")
	t.assertEq(MeterView.afkFrozen(100, 112, true), false, "a sent tap is not frozen")

	local power, angle = MeterView.read(0, 1.8, 1.6, 50, 50.15, false, false)
	t.assertNear(power, Meter.power(0, 1.8, 0), 1e-6, "live power matches Util/Meter")
	t.assertNear(angle, Meter.angle(0, 1.6, 0), 1e-6, "live angle matches Util/Meter")

	t.assertEq(MeterView.zoneLabel("power", "Perfect", false), Strings.skip.powerPerfect, "perfect power copy")
	t.assertEq(MeterView.zoneLabel("power", "Perfect", true), Strings.skip.powerGood, "auto-lock is not PERFECT")
	t.assertEq(MeterView.zoneLabel("power", "Overcharge", false), Strings.skip.powerOvercharge, "overcharge copy")
	t.assertEq(MeterView.zoneLabel("angle", "Bad", false), Strings.skip.angleSteep, "steep copy")
	t.assertEq(MeterView.zoneLabel("angle", "Plunk", false), Strings.skip.anglePlunk, "plunk copy")

	t.assertNear(MeterView.chainScale(4, false), 1, 1e-9, "chain 4 stays at 1×")
	t.assertNear(MeterView.chainScale(5, false), 1.1, 1e-9, "chain 5 grows 10%")
	t.assertNear(MeterView.chainScale(6, false), 1.2, 1e-9, "chain 6 grows another 10%")
	t.assertNear(MeterView.chainScale(3, true), 2, 1e-9, "slow-mo chain is 2×")
	t.assertEq(MeterView.chainText(5), "CHAIN 5", "chain readout")
	t.assertEq(MeterView.chainText(0), "", "no chain label at 0")
	t.assertEq(MeterView.skipsText(7), "7 SKIPS!", "skip readout")
	t.assertEq(MeterView.luckText(12.4), "LUCK ×12.4", "luck readout")
	t.assertEq(MeterView.luckText(2.4624), "LUCK ×2.46", "luck trims to two decimals")

	t.assertEq(MeterView.flightSpeed(9, 1), 1, "1.5× stays locked through throw 10")
	t.assertEq(MeterView.flightSpeed(10, 1), 1.5, "free 1.5× after throw 10")
	t.assertEq(MeterView.flightSpeed(0, 2), 2.5, "stored turbo selection is 2.5×")
	t.assertEq(MeterView.flightSpeed(20, 0), 1, "1× selection stays at 1×")
	t.assertEq(MeterView.angleReady(10, 10.119), false, "angle waits 120 ms")
	t.assertEq(MeterView.angleReady(10, 10.13), true, "angle sends after 120 ms")

	t.assertEq(MeterView.intent("Mobile", "Power", "Touch", false, false), nil, "a world tap does not throw")
	t.assertEq(MeterView.intent("Mobile", "Power", "SkipButton", false, false), "Lock", "SKIP locks on mobile")
	t.assertEq(MeterView.intent("PC", "Power", "Click", false, false), "Lock", "click locks on PC")
	t.assertEq(MeterView.intent("PC", "Angle", "Space", false, false), "Lock", "space locks the angle")
	t.assertEq(MeterView.intent("Console", "Power", "ButtonR2", false, false), "Lock", "R2 locks on console")
	t.assertEq(MeterView.intent("Console", "Flight", "ButtonR2", false, true), nil, "R2 does not skip slow-mo")
	t.assertEq(MeterView.intent("Mobile", "Flight", "Touch", false, true), "SkipSlow", "a tap skips slow-mo")
	t.assertEq(MeterView.intent("PC", "Reveal", "Space", true, false), "SkipIntro", "space skips the reveal intro")
	t.assertEq(MeterView.intent("PC", "Power", "Place", false, false), nil, "place is not a meter lock")
	t.assertEq(MeterView.intent("Console", "Reveal", "Place", false, false), "Place", "console place")
	t.assertEq(MeterView.intent("Console", "Reveal", "Sell", false, false), "Sell", "console sell")

	local trimmed = StonePath.trim({
		{ tMs = 780, distStuds = 20, perfect = 1 },
		{ tMs = 960, distStuds = 36, perfect = 0 },
		{ tMs = 0, distStuds = 0, perfect = 0 },
		{ tMs = 1140, distStuds = 99, perfect = 1 },
	})
	t.assertEq(#trimmed, 2, "padded bounce rows are dropped")
	t.assertEq(trimmed[1].perfect, true, "perfect wire 1 is true")
	t.assertEq(trimmed[2].perfect, false, "perfect wire 0 is false")

	local events = {
		{ tMs = 780, distStuds = 20, perfect = false },
		{ tMs = 960, distStuds = 40, perfect = true },
	}
	local atStart = StonePath.sample(events, 0, 50)
	t.assertNear(atStart.dist, 0, 1e-9, "flight starts at the dock")
	t.assertEq(atStart.skips, 0, "no skip before the first bounce")
	local atFirst = StonePath.sample(events, 780, 50)
	t.assertEq(atFirst.skips, 1, "the first bounce counts")
	t.assertNear(atFirst.dist, 20, 1e-9, "first bounce uses the server distance")
	local mid = StonePath.sample(events, 870, 50)
	t.assertNear(mid.dist, 30, 1e-6, "mid segment interpolates server distances")
	t.assertEq(mid.skips, 1, "the next bounce has not landed")
	local landed = StonePath.sample(events, 960, 50)
	t.assertEq(landed.done, true, "the last bounce ends the flight")
	t.assertNear(landed.dist, 50, 1e-9, "landing uses the credited studs")
	t.assertEq(landed.chain, 1, "ending chain is the last streak")
	t.assertEq(landed.bestChain, 1, "best chain is kept")
	t.assertNear(StonePath.hopHeight(0.5), 2, 1e-9, "hop peaks between bounces")

	local six = {}
	for index = 1, 6 do
		six[index] = { tMs = 600 + 180 * index, distStuds = index * 10, perfect = index <= 4 }
	end
	t.assertEq(StonePath.slowStartMs(six), six[3].tMs, "slow-mo starts as the last 3 bounces begin")
	t.assertEq(StonePath.slowStartMs(events), 0, "a short flight slows from the start")

	local playback = { speed = 1, slowStartMs = 1000, useSlow = true, skippedAtWall = nil }
	t.assertNear(StonePath.simMs(1, playback), 1000, 1e-6, "full speed until the slow tail")
	t.assertNear(StonePath.simMs(2, playback), 1350, 1e-6, "one slow second is 350 ms of flight")
	t.assertNear(StonePath.simMs(8, playback), 4100, 1e-6, "slow-mo gives back to full speed after 6 s")
	local skipped = { speed = 1, slowStartMs = 1000, useSlow = true, skippedAtWall = 2 }
	t.assertNear(StonePath.simMs(3, skipped), 2350, 1e-6, "skipping slow-mo keeps the time already played")
	t.assertNear(
		StonePath.simMs(1, { speed = 2, slowStartMs = 0, useSlow = false, skippedAtWall = nil }),
		2000,
		1e-6,
		"2× plays 2 s of flight per second"
	)

	local x1, y1, z1 = StonePath.hubWaterEdge(1)
	-- Plot 1 sits at X -96.
	t.assertNear(x1, -96, 1e-9, "plot 1 dock X")
	t.assertNear(y1, -0.88, 1e-9, "bounce waterline")
	t.assertNear(z1, 0, 1e-9, "water edge Z")
	t.assertEq(StonePath.nearestHubPlot(-96, 0), 1, "nearest dock is plot 1")
	t.assertEq(StonePath.nearestHubPlot(96, 0), 4, "nearest dock is plot 4")
	local ox, oy, oz = StonePath.offset(10, 2, x1, y1, z1, 0, 0, 1)
	t.assertNear(ox, -96, 1e-9, "forward X")
	t.assertNear(oy, 1.12, 1e-9, "hop adds to Y")
	t.assertNear(oz, 10, 1e-9, "10 studs down the lake")

	local echoDist, echoDone = StonePath.echoDist(50, 150, 0, 0.6, 1)
	t.assertNear(echoDist, 75, 1e-6, "echo reach is half the lake at the end of the flight")
	t.assertEq(echoDone, true, "echo finishes on the flight clock")
	t.assertEq(StonePath.zoneBanner(1), "", "near has no banner")
	t.assertEq(
		StonePath.zoneBanner(4),
		string.format(Strings.skip.zoneShore, "4"),
		"shore banner uses the zone multiplier"
	)

	local pool = PartPool.new(2)
	t.assertEq(PartPool.acquire(pool), 1, "first ring id")
	t.assertEq(PartPool.acquire(pool), 2, "second ring id")
	t.assertEq(PartPool.acquire(pool), nil, "pool stops at 12-style cap")
	t.assertEq(PartPool.recycleOldest(pool), 1, "oldest ring is reused")
	t.assertEq(#pool.live, 2, "recycle stays at the cap")
	PartPool.release(pool, 1)
	t.assertEq(#pool.live, 1, "release drops a live id")

	t.assertEq(CameraPlan.allow(true, 0), false, "clip off ignores a big moment")
	t.assertEq(CameraPlan.allow(false, 1), false, "big moments wait for the server flag")
	t.assertEq(CameraPlan.allow(false, 2), true, "always clips")
	t.assertEq(CameraPlan.rig(true, 500, 1000, false, false), "dock", "before the tail the dock camera stays")
	t.assertEq(CameraPlan.rig(true, 1000, 1000, false, false), "side", "the tail uses the side camera")
	t.assertEq(CameraPlan.rig(true, 1000, 1000, true, false), "dock", "skipping slow-mo leaves the side camera")
	t.assertEq(CameraPlan.rig(true, 2000, 1000, false, true), "front", "the splash cuts to the front")
	t.assertEq(CameraPlan.rig(false, 2000, 0, false, true), "dock", "clip off never leaves the dock")
	t.assertEq(CameraPlan.letterbox("side", false), true, "side camera letterboxes")
	t.assertEq(CameraPlan.letterbox("dock", false), false, "dock camera has no bars")
	t.assertEq(CameraPlan.fov(70, 9), 70, "FOV holds under chain 10")
	t.assertEq(CameraPlan.fov(70, 10), 65, "chain 10 drops FOV by 5")
	t.assertEq(CameraPlan.shakeStuds(0), 0, "shake slider off")
	t.assertNear(CameraPlan.shakeStuds(100), 0.30, 1e-9, "shake slider max")
	t.assertNear(CameraPlan.shakeStuds(60), 0.24, 1e-9, "default shake")
	t.assertEq(CameraPlan.replayIndex(0), 1, "replay starts on angle 1")
	t.assertEq(CameraPlan.replayIndex(8), 3, "replay ends on angle 3")
	local sideX, sideZ = CameraPlan.side(0, 1)
	t.assertNear(sideX * 0 + sideZ * 1, 0, 1e-9, "side camera is perpendicular to the throw")

	local legendary = Rarities.byTier.Legendary
	local r, g, b = RevealView.rgb(legendary.color)
	t.assertEq(r, 242, "legendary red")
	t.assertEq(g, 179, "legendary green")
	t.assertEq(b, 61, "legendary blue")
	t.assertEq(RevealView.oddsText(1000), "1 in 10", "odds follow the server log")
	local width, height = RevealView.cardScale(400, 800)
	t.assertNear(width, 0.80, 1e-9, "portrait card is 80% wide")
	t.assertNear(height, 0.60, 1e-9, "card is 60% tall")
	t.assertEq(RevealView.stackButtons(400, 800), true, "portrait stacks the buttons")

	local card = RevealView.card(108, {}, false, false, 1000, false, 1, 0, 6, {}, {}, 50)
	t.assertEq(card.name, "Thunderbelly Toad", "reveal uses the roster name")
	t.assertEq(card.rarityLabel, "LEGENDARY", "rarity label")
	t.assertEq(card.odds, "1 in 10", "legendary card does not show the base 1 in 111")
	t.assertEq(card.borderHex, legendary.color, "border color comes from Config")
	t.assertEq(card.showReplay, true, "legendary offers replay")
	t.assertEq(card.includeMythic, false, "legendary sell does not need the mythic flag")
	t.assertEq(card.newIndex, "NEW! Added to your Index (1/10)", "first index catch")

	local seen = RevealView.card(108, {}, false, false, 1000, false, 1, 0, 6, {}, { 108 }, 50)
	t.assertEq(seen.newIndex, nil, "a known index entry is not NEW")

	local golden = RevealView.card(107, { 2 }, false, true, 3000, false, 1, 12, 2, {}, { 107 }, 50)
	t.assertEq(golden.mutLine, "Golden · Huge", "mutation and variant line")
	t.assertEq(golden.borderHex, "#C4A15A", "golden rim")
	t.assertEq(golden.incomeText, "+120/s", "income uses the shared rate")
	t.assertEq(golden.sellText, "Sell for 3,600", "sell is 30 × rate")
	t.assertEq(golden.showReplay, true, "chain 12 offers replay")
	t.assertEq(golden.includeMythic, false, "epic sell is a normal sell")

	local secret = RevealView.card(110, {}, false, false, 4000, true, 1, 0, 6, {}, {}, 50)
	t.assertEq(secret.borderHex, "#4FD1C5", "secret border uses the edge color")
	t.assertEq(secret.cardMs, 2520, "the card uses the reveal row")
	t.assertEq(secret.actionsMs, 2800, "actions use the reveal row")
	local crystal = RevealView.card(107, { 4 }, false, false, 1000, false, 1, 0, 6, {}, { 107 }, 50)
	t.assertEq(crystal.borderHex, "#D5EEF8", "crystal rim")
	local CreatureLook = t.load("common/client/Util/CreatureLook.luau")
	local CreatureModels = t.load("common/shared/Config/CreatureModels.luau")
	local shiny = CreatureLook.resolve(101, false, true, nil)
	local plain = CreatureLook.resolve(101, false, false, nil)
	local spec = CreatureModels.byId[101]
	t.assertEq(shiny.bodyColor, spec.slots.Fin, "shiny body takes the fin slot")
	t.assertEq(shiny.bodyColor ~= plain.bodyColor, true, "shiny is a second palette")
	local goldLook = CreatureLook.resolve(101, false, false, { 2 })
	t.assertEq(goldLook.material, "Metal", "golden body is metal")
	t.assertEq(goldLook.bodyColor, "#C4A15A", "golden body colour")
	local crystalLook = CreatureLook.resolve(101, false, false, { 4 })
	t.assertEq(crystalLook.material, "SmoothPlastic", "crystal facets are smooth plastic")
	t.assertEq(secret.canPlace, false, "auto-place hides Place")
	t.assertEq(secret.canSell, false, "a placed catch is not sold from the card")
	t.assertEq(secret.autoText, "Auto-placed: Mudcrown (+750/s)", "auto-place toast")

	local held = {
		{ creatureId = 101, muts = {}, shiny = false, huge = false, slot = 1, lake = 1 },
	}
	local open = RevealView.placement(2, held, 50)
	t.assertEq(open.slot, 2, "first empty slot")
	t.assertEq(open.tankFull, false, "an empty slot is not a full tank")

	local fullHeld = {
		{ creatureId = 101, muts = {}, shiny = false, huge = false, slot = 1, lake = 1 },
		{ creatureId = 107, muts = {}, shiny = false, huge = false, slot = 2, lake = 1 },
	}
	local full = RevealView.card(103, {}, false, false, 1000, false, 1, 0, 2, fullHeld, { 101, 107 }, 50)
	t.assertEq(full.tankFull, true, "both slots full")
	t.assertEq(full.weakestSlot, 1, "the weaker creature is the swap target")
	t.assertEq(full.canSwap, true, "the bucket has room to swap")
	t.assertEq(full.canPlace, false, "no direct place when the tank is full")
end
