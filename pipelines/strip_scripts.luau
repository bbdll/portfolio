--!strict
-- Removes every Script, LocalScript, and ModuleScript from a Creator Store file.
-- `lune run tools/strip_scripts <in> <out>` writes the stripped file. Scan it again after.

local process = require("@lune/process")

process.env.SKIP_AND_SUMMON_SCAN_CLI = "1"
local ScanAsset = require("./scan_asset")

-- any: same reflection-backed instances as tools/scan_asset.luau.
type Dom = any

local StripScripts = {}

local function depthOf(inst: Dom): number
	local depth = 0
	local parent = inst.Parent
	while parent ~= nil do
		depth += 1
		parent = parent.Parent
	end
	return depth
end

-- Deletes LuaSourceContainers. Non-script children are reparented so mesh parts survive.
-- any: Document from scan_asset. Roots are Lune instances.
function StripScripts.strip(doc: any): number
	local roots: { Dom } = if doc.format == "place" and doc.place ~= nil then { doc.place } else doc.roots
	local scripts: { Dom } = {}
	local function collect(root: Dom)
		if root:IsA("LuaSourceContainer") then
			table.insert(scripts, root)
		end
		for _, desc in root:GetDescendants() do
			if desc:IsA("LuaSourceContainer") then
				table.insert(scripts, desc)
			end
		end
	end
	for _, root in roots do
		collect(root)
	end
	table.sort(scripts, function(a: Dom, b: Dom)
		return depthOf(a) > depthOf(b)
	end)

	local dead: { [Dom]: boolean } = {}
	local lifted: { Dom } = {}
	local removed = 0
	for _, scriptInst in scripts do
		if dead[scriptInst] ~= true then
			local parent = scriptInst.Parent
			local kids = table.clone(scriptInst:GetChildren())
			for _, kid in kids do
				kid.Parent = parent
				if parent == nil then
					table.insert(lifted, kid)
				end
			end
			scriptInst:Destroy()
			dead[scriptInst] = true
			removed += 1
		end
	end

	if doc.format ~= "place" then
		local kept: { Dom } = {}
		for _, root in doc.roots do
			if dead[root] ~= true then
				table.insert(kept, root)
			end
		end
		for _, kid in lifted do
			if dead[kid] ~= true and kid.Parent == nil then
				table.insert(kept, kid)
			end
		end
		doc.roots = kept
	end
	return removed
end

local function cli(args: { string }): number
	if #args ~= 2 then
		print("usage: lune run tools/strip_scripts <in> <out>")
		return 1
	end
	local ok, err = pcall(function()
		local doc = ScanAsset.loadPath(args[1])
		local removed = StripScripts.strip(doc)
		ScanAsset.savePath(doc, args[2])
		print(string.format("stripped %d script(s) -> %s", removed, args[2]))
	end)
	if not ok then
		print("strip failed: " .. tostring(err))
		return 1
	end
	return 0
end

if process.env.SKIP_AND_SUMMON_STRIP_CLI ~= "1" then
	process.exit(cli(process.args))
end

return StripScripts
