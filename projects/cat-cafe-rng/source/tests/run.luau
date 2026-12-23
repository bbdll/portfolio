-- src/shared altındaki saf modüllerin birim testleri. Roblox gerekmez.
-- Normal koşu (< 30 sn): birim testleri + kısa simülasyonlar. Uzun simülasyonlar (t.long) yalnızca
-- tests/long.luau üzerinden (_G.KEDI_LONG = true) koşar; Studio test aracı tests.run / tests.long'u require eder.
-- Çalıştırma (proje kökünden):  lune run tests/run      ya da      luau tests/run.luau

local suites = {
	{ "Economy", require("./EconomySpec") },
	{ "PlotAllocator", require("./PlotAllocatorSpec") },
	{ "PlayerDataSchema", require("./PlayerDataSchemaSpec") },
	{ "SessionLock", require("./SessionLockSpec") },
	{ "RateLimiter", require("./RateLimiterSpec") },
	{ "Catalog", require("./CatalogSpec") },
	{ "Odds", require("./OddsSpec") },
	{ "Inventory", require("./InventorySpec") },
	{ "Heist", require("./HeistSpec") },
	{ "Strings", require("./StringsSpec") },
	{ "CatCatalog", require("./CatCatalogSpec") },
	{ "SequentialOdds", require("./SequentialOddsSpec") },
	{ "CatSize", require("./CatSizeSpec") },
	{ "CatBehavior", require("./CatBehaviorSpec") },
	{ "CafeCustomers", require("./CafeCustomersSpec") },
	{ "Income", require("./IncomeSpec") },
	{ "Boxes", require("./BoxesSpec") },
	{ "EconomySim", require("./EconomySimSpec") },
	{ "Quests", require("./QuestsSpec") },
	{ "Onboarding", require("./OnboardingSpec") },
	{ "Elmas", require("./ElmasSpec") },
	{ "Progression", require("./ProgressionSpec") },
	{ "CafeSave", require("./CafeSaveSpec") },
	{ "Roster", require("./RosterSpec") },
	{ "IncomeTick", require("./IncomeTickSpec") },
	{ "GameActions", require("./GameActionsSpec") },
	{ "Decor", require("./DecorSpec") },
	{ "CafeTier", require("./CafeTierSpec") },
	{ "Passes", require("./PassesSpec") },
	{ "HudModel", require("./HudModelSpec") },
	{ "CatCare", require("./CatCareSpec") },
	{ "Events", require("./EventsSpec") },
	{ "Validate", require("./ValidateSpec") },
	{ "DailyReward", require("./DailyRewardSpec") },
	{ "Achievements", require("./AchievementsSpec") },
	{ "IndexRewards", require("./IndexRewardsSpec") },
	{ "Leaderboard", require("./LeaderboardSpec") },
	{ "Tutorial", require("./TutorialSpec") },
	{ "Toasts", require("./ToastsSpec") },
	{ "CatScene", require("./CatSceneSpec") },
}

local passed, failed = 0, 0
local failures = {}

local function describe(value)
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

local function makeContext(suiteName)
	local t = {}
	function t.eq(actual, expected, label)
		if actual ~= expected then
			error(string.format("%s: beklenen %s, gelen %s", label or "eşitlik", describe(expected), describe(actual)), 2)
		end
	end
	function t.ok(condition, label)
		if not condition then
			error((label or "koşul") .. " sağlanmadı", 2)
		end
	end
	-- Uzun simülasyon: yalnızca uzun koşuda.
	function t.long(name, fn)
		if _G.KEDI_LONG then
			t.test("[uzun] " .. name, fn)
		end
	end
	function t.test(name, fn)
		local started = os.clock()
		local ok, err = pcall(fn)
		local spent = os.clock() - started
		if _G.KEDI_TIMING and spent > 0.3 then
			print(string.format("[UK:Süre] %.1f sn  [%s] %s", spent, suiteName, name))
		end
		if ok then
			passed += 1
		else
			failed += 1
			table.insert(failures, string.format("  [%s] %s\n      %s", suiteName, name, tostring(err)))
		end
	end
	return t
end

for _, suite in suites do
	suite[2](makeContext(suite[1]))
end

print(string.format("[UK:BirimTest] %d test, %d geçti, %d hata%s", passed + failed, passed, failed, if _G.KEDI_LONG then " (uzun koşu)" else ""))
if failed > 0 then
	print(table.concat(failures, "\n"))
	error("birim testler başarısız")
end
