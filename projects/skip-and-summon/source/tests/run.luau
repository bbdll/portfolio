--!strict

local process = require("@lune/process")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Loader = require("./lib/loader")

-- Importing the tools runs their CLI unless these are set. Cleared before tests spawn `lune`.
process.env.SKIP_AND_SUMMON_SCAN_CLI = "1"
process.env.SKIP_AND_SUMMON_STRIP_CLI = "1"
process.env.SKIP_AND_SUMMON_REBUILD_CLI = "1"
process.env.SKIP_AND_SUMMON_WORLD_CLI = "1"
process.env.SKIP_AND_SUMMON_WIRE_CLI = "1"
local ScanAsset = require("../tools/scan_asset")
local StripScripts = require("../tools/strip_scripts")
local RebuildAsset = require("../tools/rebuild_asset")
local WorldBuild = require("../tools/world/build")
local WireIds = require("../tools/assets/wire_ids")
process.env.SKIP_AND_SUMMON_SCAN_CLI = nil
process.env.SKIP_AND_SUMMON_STRIP_CLI = nil
process.env.SKIP_AND_SUMMON_REBUILD_CLI = nil
process.env.SKIP_AND_SUMMON_WORLD_CLI = nil
process.env.SKIP_AND_SUMMON_WIRE_CLI = nil

local ROOT = process.cwd
local passed = 0
local failures: { string } = {}

local function fail(message: string): never
	error("[FAIL] " .. message, 0)
end

local function ok(name: string)
	passed += 1
	print("[OK] " .. name)
end

local function assertEq<T>(actual: T, expected: T, name: string)
	if actual ~= expected then
		fail(string.format("%s: expected %s, got %s", name, tostring(expected), tostring(actual)))
	end
	ok(name)
end

local function assertNear(actual: number, expected: number, epsilon: number, name: string)
	if math.abs(actual - expected) > epsilon then
		fail(string.format("%s: expected ~%s, got %s", name, tostring(expected), tostring(actual)))
	end
	ok(name)
end

-- Records a §5.9 miss and keeps going so every checkpoint is visible.
local function checkTrue(cond: boolean, name: string, expected: string, actual: string)
	if cond then
		ok(name)
		return
	end
	local message = string.format("%s: expected %s, got %s", name, expected, actual)
	table.insert(failures, message)
	print("[FAIL] " .. message)
end

-- Test files are compiled on their own and are not checked against this table.
local api = {
	assertEq = assertEq,
	assertNear = assertNear,
	checkTrue = checkTrue,
	fail = fail,
	ok = ok,
	load = Loader.load,
	service = Loader.service,
	root = ROOT,
	scanAsset = ScanAsset,
	stripScripts = StripScripts,
	rebuildAsset = RebuildAsset,
	worldBuild = WorldBuild,
	outerZones = require("../common/shared/Config/OuterZones"),
	wireIds = WireIds,
}

local function listTests(dir: string): { string }
	local full = ROOT .. "/" .. dir
	if not fs.isDir(full) then
		return {}
	end
	local names = fs.readDir(full)
	table.sort(names)
	local paths: { string } = {}
	for _, name in names do
		if Loader.includeTest(name) then
			table.insert(paths, dir .. "/" .. name)
		end
	end
	return paths
end

local function runFile(relativePath: string)
	local source = fs.readFile(ROOT .. "/" .. relativePath)
	local bytecode = luau.compile(source, {
		optimizationLevel = 1,
	})
	local chunk = luau.load(bytecode, {
		debugName = relativePath,
	})
	if type(chunk) ~= "function" then
		fail("compile " .. relativePath .. ": " .. tostring(chunk))
	end
	-- unknown: luau.load returns an untyped function. This is the compiled-module boundary.
	local loaded = (chunk :: () -> unknown)()
	if type(loaded) ~= "function" then
		fail(relativePath .. " must return a function")
	end
	print("run " .. relativePath)
	local run = loaded :: (typeof(api)) -> ()
	run(api)
end

print("Running Skip and Summon tests")

local files: { string } = {}
for _, dir in { "tests/data", "tests/econ", "tests/sim", "tests/tools" } do
	for _, path in listTests(dir) do
		table.insert(files, path)
	end
end
table.sort(files)
assert(table.find(files, "tests/sim/ModelSpacing.luau"), "missing model clearance checks")

if #files == 0 then
	fail("no test files under tests/data, tests/econ, tests/sim, or tests/tools")
end

for _, path in files do
	runFile(path)
end

if #failures > 0 then
	print(string.format("%d assertions passed, %d FAILED.", passed, #failures))
	for _, message in failures do
		print("  " .. message)
	end
	process.exit(1)
end

print(string.format("All tests passed (%d assertions).", passed))
