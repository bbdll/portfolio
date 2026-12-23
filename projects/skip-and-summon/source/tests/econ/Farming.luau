--!strict

-- any: runner harness
return function(t: any)
	local Farm = t.load("tests/econ/lib/Farm.luau")
	local Simulate = t.load("tests/econ/lib/Simulate.luau")

	local cadence = Farm.cadence()
	t.assertNear(cadence.flight, 2.76, 1e-9, "flight at N = 12")
	t.assertNear(cadence.sped, 1.84, 1e-9, "flight at free 1.5×")
	t.assertNear(cadence.perHour, 1956.52, 0.01, "1,956.52 throws/hour")
	t.assertNear(cadence.ratio, 4.348, 0.001, "throws/hour ratio 4.348")
	t.assertEq(cadence.manualThrows, 450, "8.0 s cycle is 450 throws/hour")
	t.assertEq(cadence.shards, 990, "990 shards/hour at 6 bounces, no Blood proc")
	t.assertEq(Farm.paidBoostMult(), 10, "paid row's boost stack is the ×10 cap")
	t.assertEq(Farm.stackRate(), 45600, "Day 1 reference stack is 45,600/s")

	local rows = Farm.rows()
	local ratio = rows[3].perHour / rows[1].perHour
	Farm.printRows(rows, ratio)
	local within = ratio <= 6
	t.checkTrue(within, "paid active / free manual active", "<= 6", string.format("%.3f", ratio))
	t.assertNear(rows[1].sold + rows[1].kept, rows[1].catches, 1e-6, "manual row accounts for every catch")
	t.assertNear(rows[4].kept, 0, 1e-6, "full-bucket row sells every catch")
	t.assertNear(rows[4].sold, rows[4].catches, 1e-6, "full-bucket sales count every catch")

	local around = Farm.account({
		{ id = 208, m = {}, s = false, h = false, lake = 2 },
		{ id = 209, m = {}, s = false, h = false, lake = 2 },
	}, false)
	t.assertEq(around.sold, 1, "480/s Sturgeon is sold against the frozen tank")
	t.assertEq(around.kept, 1, "1,800/s Manta is kept")
	t.assertEq(around.sales, 30 * 480, "Sturgeon sale is 30 × 480")
	local soldBoth = Farm.account({
		{ id = 208, m = {}, s = false, h = false, lake = 2 },
		{ id = 209, m = {}, s = false, h = false, lake = 2 },
	}, true)
	t.assertEq(soldBoth.sold, 2, "sell-everything sells both sides of 480/s")
	t.assertEq(soldBoth.kept, 0, "sell-everything keeps nothing")
	t.assertEq(soldBoth.sales, 30 * 480 + 30 * 1800, "both sales are recorded")

	local summary = Simulate.summary()
	local saleWithin = summary.day3SaleShare <= 0.03
	t.checkTrue(saleWithin, "Day 3 sale share", "<= 3%", string.format("%.2f%%", summary.day3SaleShare * 100))
end
