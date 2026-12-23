--!strict

-- tests/run loads every sibling except report.luau as a test module.
local function scenarios(loadModule)
	local Simulate = loadModule("tests/econ/lib/Simulate.luau")
	local PetRules = loadModule("common/server/PetRules.luau")
	local Profile = loadModule("common/server/ProfileSchema.luau")
	local Pets = loadModule("common/shared/Config/Pets.luau")

	local function equipped(id: number, count: number)
		local data = Profile.template()
		for i = 1, count do
			local uid = tostring(i)
			data.Pets.Owned[uid] = { id = id }
			PetRules.equip(data, uid)
		end
		local bonuses = PetRules.sum(data)
		return {
			petCoinMult = 1 + bonuses.coins,
			petLuckMult = 1 + bonuses.luck,
			petNightLuckAdd = bonuses.night,
			petExtraThrows = bonuses.extraThrows,
		}
	end

	-- Stress all four maxima together, even though three Stags leave no coin slot.
	local cap = equipped(1701, Pets.equipCap)
	cap.petCoinMult = 1 + Pets.caps.coins
	local full = table.clone(cap)
	full.funStreak = true
	full.nightEvents = true

	return Simulate, equipped(1702, 1), cap, full
end

if debug.info(2, "s") then
	-- any: runner harness
	return function(t: any)
		local sim, _, _, options = scenarios(t.load)
		local result = sim.summaryWith(options)
		local legacy = table.clone(options)
		legacy.legacyDuskMinutes = 12
		local stress = sim.summaryWith(legacy)
		local limitDay3 = 1056875
		print(
			string.format(
				"Day 3 p50 coins/s, all claims %.3f, synthetic 12 minutes %.3f",
				result.incomeP50["Day 3"],
				stress.incomeP50["Day 3"]
			)
		)
		-- The removed grant is a counterfactual. Only the server reward schedule ships.
		t.assertEq(stress.seeds, 200, "historical comparison seed count")
		t.checkTrue(
			result.incomeP50["Day 3"] < stress.incomeP50["Day 3"],
			"server rewards vs historical grant",
			"lower income",
			tostring(result.incomeP50["Day 3"])
		)
		t.assertEq(result.seeds, 200, "stacked seed count")
		t.checkTrue(result.lake2Sec >= 660, "stacked Lake 2", ">= 660 seconds", tostring(result.lake2Sec))
		t.checkTrue(result.lake3Sec >= 3487.5, "stacked Lake 3", ">= 3487.5 seconds", tostring(result.lake3Sec))
		for day, limit in { ["Day 3"] = limitDay3, ["Day 7"] = 6500000 } do
			local income = result.incomeP50[day]
			t.checkTrue(income <= limit, "stacked " .. day, "<= " .. tostring(limit), tostring(income))
		end
	end
end

local Loader = require("../lib/loader")
local Simulate, atlas, cap, full = scenarios(Loader.load)

local function row(name: string, summary)
	assert(summary.seeds == 200, "expected 200 seeds")
	local income = summary.incomeP50
	print(
		string.format(
			"| %s | %.3f | %.3f | %.3f | %.3f | %.1f | %.1f |",
			name,
			income["Minute 30"],
			income["Day 1 end"],
			income["Day 3"],
			income["Day 7"],
			summary.lake2Sec,
			summary.lake3Sec
		)
	)
end

local targets = { funStreak = true }
local targetLabel = "Streak bursts"
-- Replay the original tuning without editing production config.
if require("@lune/process").args[1] == "--original" then
	atlas = { petCoinMult = 1.45 }
	targetLabel = "Streak x2"
	targets = { giltMinutes = 2 }
	cap = { petCoinMult = 1.75, petLuckMult = 1.75, petNightLuckAdd = 1 }
	full = table.clone(cap)
	full.giltMinutes = 2
	full.legacyDuskMinutes = 12
	full.nightEvents = true
end

print("200 seeds, p50 coins/s and active seconds to unlock")
print("| Scenario | Min 30/s | Day 1/s | Day 3/s | Day 7/s | Lake 2 p50 | Lake 3 p50 |")
print("|---|---:|---:|---:|---:|---:|---:|")
if require("@lune/process").args[1] ~= "--dusk" then
	row("Baseline", Simulate.summaryWith({}))
	row(targetLabel, Simulate.summaryWith(targets))
	row("Atlas Whale", Simulate.summaryWith(atlas))
	row("3-pet cap", Simulate.summaryWith(cap))
	row("Night events", Simulate.summaryWith({ nightEvents = true }))
end
row("Full Stack", Simulate.summaryWith(full))
if not full.legacyDuskMinutes then
	local legacy = table.clone(full)
	legacy.legacyDuskMinutes = 12
	row("Full Stack with the old 12-minute dusk grant", Simulate.summaryWith(legacy))
end
