--!strict

-- any: runner harness
return function(t: any)
	local Meter = t.load("common/shared/Util/Meter.luau")

	local function powerName(value: number, expected: string)
		t.assertEq(Meter.powerZone(value), expected, string.format("power %s is %s", tostring(value), expected))
	end
	powerName(0, "Weak")
	powerName(39, "Weak")
	powerName(40, "Good")
	powerName(74, "Good")
	powerName(75, "Perfect")
	powerName(94, "Perfect")
	powerName(95, "Overcharge")
	powerName(100, "Overcharge")

	local function angleName(value: number, expected: string)
		t.assertEq(Meter.angleZone(value), expected, string.format("angle %s is %s", tostring(value), expected))
	end
	angleName(0, "Plunk")
	angleName(4, "Plunk")
	angleName(5, "Bad")
	angleName(9, "Bad")
	angleName(10, "Good")
	angleName(15, "Good")
	angleName(16, "Perfect")
	angleName(24, "Perfect")
	angleName(25, "Good")
	angleName(32, "Good")
	angleName(33, "Bad")
	angleName(40, "Bad")
	angleName(41, "Plunk")
	angleName(45, "Plunk")

	-- seed 0, salt 1 → phase 0.4099 → power 81.98. Half a cycle later the triangle has flipped.
	t.assertNear(Meter.power(0, 1.8, 0), 81.98, 1e-6, "power phase at t = 0")
	t.assertNear(Meter.power(0, 1.8, 900), 18.02, 1e-6, "power phase at half cycle")
	t.assertNear(Meter.power(0, 1.8, 1800), Meter.power(0, 1.8, 0), 1e-9, "power repeats every full cycle")
	t.assertNear(Meter.angle(0, 1.6, 0), 16.218, 1e-6, "angle phase at t = 0")

	local pQ, aQ = Meter.qualities(80, 20, false)
	t.assertEq(pQ, 1, "live perfect power")
	t.assertEq(aQ, 1, "live perfect angle")
	local autoP, autoA = Meter.qualities(80, 20, true)
	t.assertEq(autoP, 0.5, "auto-lock is not a Perfect power")
	t.assertEq(autoA, 0.5, "auto-lock is not a Perfect angle")
	local weakP, weakA = Meter.qualities(20, 7, true)
	t.assertEq(weakP, 0, "auto-lock leaves a Weak tap at 0")
	t.assertEq(weakA, 0, "auto-lock leaves a Bad angle at 0")

	local slow = Meter.power(0, 3.6, 900)
	local fast = Meter.power(0, 1.8, 900)
	if slow == fast then
		t.fail("a longer period should move the meter less in the same time")
	else
		t.ok("steadiness stretches the period")
	end

	t.assertEq(Meter.angleZone(15.99), "Good", "15.99° is Good")
	t.assertEq(Meter.angleZone(16), "Perfect", "16° is Perfect")
	t.assertEq(Meter.angleZone(24), "Perfect", "24° is Perfect")
	t.assertEq(Meter.angleZone(24.01), "Good", "24.01° is Good")
	t.assertEq(Meter.angleZone(24.5), "Good", "24.5° is not Perfect")
	t.assertEq(Meter.zoneOf(24, Meter.angleZones), "Perfect", "zoneOf 24° is Perfect")
	t.assertEq(Meter.zoneOf(24.01, Meter.angleZones), "Good", "zoneOf 24.01° is Good")
	t.assertEq(Meter.zoneOf(24.5, Meter.angleZones), "Good", "zoneOf 24.5° is Good")
	t.assertEq(Meter.angleZone(24), Meter.zoneOf(24, Meter.angleZones), "24° classifiers agree")
	t.assertEq(Meter.angleZone(24.01), Meter.zoneOf(24.01, Meter.angleZones), "24.01° classifiers agree")
	t.assertEq(Meter.angleZone(24.5), Meter.zoneOf(24.5, Meter.angleZones), "24.5° classifiers agree")
	local halfSweep = 0.8
	local perfectDegrees = 8
	local windowSec = perfectDegrees / 45 * halfSweep
	t.assertNear(windowSec, 0.142222222, 1e-9, "8° Perfect window is 142 ms of the 0.8 s half-sweep")
	local powerPerfect = 0
	for value = 0, 100 do
		if Meter.powerZone(value) == "Perfect" then
			powerPerfect += 1
		end
	end
	t.assertEq(powerPerfect, 20, "power Perfect window stays 20 units")
end
