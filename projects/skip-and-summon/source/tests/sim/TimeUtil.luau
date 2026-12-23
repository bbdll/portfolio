--!strict

-- Civil dates are computed here, not inside TimeUtil, so the Saturday 15:00 boundary is an independent check.
-- 1970-01-01 is Thursday. 2026-12-19 is Saturday (2026-12-15 is Tuesday).

-- any: runner harness
return function(t: any)
	local TimeUtil = t.load("common/shared/Util/TimeUtil.luau")

	local function daysFromCivil(year: number, month: number, day: number): number
		local y = year
		if month <= 2 then
			y -= 1
		end
		local era = if y >= 0 then math.floor(y / 400) else math.floor((y - 399) / 400)
		local yoe = y - era * 400
		local shifted = month + (if month > 2 then -3 else 9)
		local doy = math.floor((153 * shifted + 2) / 5) + day - 1
		local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
		return era * 146097 + doe - 719468
	end

	local function unix(year: number, month: number, day: number, hour: number): number
		return daysFromCivil(year, month, day) * 86400 + hour * 3600
	end

	t.assertEq(daysFromCivil(1970, 1, 1), 0, "epoch day")
	t.assertEq(daysFromCivil(1970, 1, 3) % 7, 2, "1970-01-03 is Saturday when Thursday is 0")
	t.assertEq(daysFromCivil(2026, 12, 15) % 7, 5, "2026-12-15 is Tuesday")
	t.assertEq(daysFromCivil(2026, 12, 19) % 7, 2, "2026-12-19 is Saturday")

	t.assertEq(TimeUtil.dayId(0), 0, "epoch is day 0")
	t.assertEq(TimeUtil.dayId(86399), 0, "23:59:59 UTC is still that day")
	t.assertEq(TimeUtil.dayId(86400), 1, "00:00 UTC starts the next day")

	local saturday1500 = unix(2026, 12, 19, 15)
	local saturdayMorning = unix(2026, 12, 19, 0)
	local sundayMorning = unix(2026, 12, 20, 0)
	local nextSaturday = unix(2026, 12, 26, 15)
	t.assertEq(
		TimeUtil.weekId(saturday1500),
		TimeUtil.weekId(saturday1500 - 1) + 1,
		"week changes at Saturday 15:00 UTC"
	)
	t.assertEq(
		TimeUtil.weekId(saturdayMorning),
		TimeUtil.weekId(saturday1500 - 1),
		"Saturday morning is still the previous week"
	)
	t.assertEq(TimeUtil.weekId(sundayMorning), TimeUtil.weekId(saturday1500), "Sunday 00:00 does not start a week")
	t.assertEq(
		TimeUtil.weekId(nextSaturday),
		TimeUtil.weekId(saturday1500) + 1,
		"the next boundary is seven days later"
	)

	t.assertEq(TimeUtil.slot(0, 1200), 0, "slot 0")
	t.assertEq(TimeUtil.slot(1199, 1200), 0, "last second of a 20 min slot")
	t.assertEq(TimeUtil.slot(1200, 1200), 1, "20 min slot boundary")
	t.assertEq(TimeUtil.slot(7200, 7200), 1, "2 hour Surging slot")
end
