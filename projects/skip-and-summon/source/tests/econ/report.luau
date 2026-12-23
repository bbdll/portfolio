--!strict

local Loader = require("../lib/loader")

local Simulate = Loader.load("tests/econ/lib/Simulate.luau")
local Farm = Loader.load("tests/econ/lib/Farm.luau")

local summary = Simulate.summary()
Simulate.printReport(summary)

local cadence = Farm.cadence()
print("")
print(
	string.format(
		"cadence fixture  flight %.2fs  at 1.5× %.2fs  throws/h %.2f  ratio %.3f  manual %d/h  shards %d/h",
		cadence.flight,
		cadence.sped,
		cadence.perHour,
		cadence.ratio,
		cadence.manualThrows,
		cadence.shards
	)
)
local rows = Farm.rows()
local ratio = rows[3].perHour / rows[1].perHour
Farm.printRows(rows, ratio)
print(string.format("Day 3 median-seed sale share %.2f%%", summary.day3SaleShare * 100))
print(string.format("Day 3 median-seed active aquarium share %.2f%%", summary.day3ActiveShare * 100))
