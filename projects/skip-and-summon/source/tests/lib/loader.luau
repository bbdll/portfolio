--!strict

-- Loads Roblox-style ModuleScripts under Lune. `script.Parent` walks the repo
-- and `require` compiles with a small Roblox environment (no DataModel).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Include = require("./include")

local ROOT = process.cwd

-- Directory listings are built up front. `fs` yields, and a yield inside
-- `__index` is illegal, so path lookup only reads this table.
local childrenOf: { [string]: { [string]: string } } = {}

local function indexDir(absDir: string)
	if childrenOf[absDir] ~= nil then
		return
	end
	local kids: { [string]: string } = {}
	childrenOf[absDir] = kids
	if not fs.isDir(absDir) then
		return
	end
	for _, name in fs.readDir(absDir) do
		if Include.appleDouble(name) then
			continue
		end
		if name == ".git" or name == "Packages" or name == "ServerPackages" or name == "build" then
			continue
		end
		local child = absDir .. "/" .. name
		if fs.isDir(child) then
			kids[name] = "dir"
			indexDir(child)
		elseif fs.isFile(child) then
			kids[name] = "file"
		end
	end
end

indexDir(ROOT)

local NIL = {}
local PENDING = {}
-- unknown: each cached value is whatever a compiled module returned.
local cache: { [string]: unknown } = {}
-- any: directory proxies are shaped at runtime from the filesystem.
local dirCache: { [string]: any } = {}

local proxyMeta = {}

local function directory(absDir: string): any
	local existing = dirCache[absDir]
	if existing ~= nil then
		return existing
	end
	local name = string.match(absDir, "([^/]+)$") or absDir
	local node = setmetatable({
		__name = name,
		__dir = absDir,
	}, proxyMeta)
	dirCache[absDir] = node
	return node
end

local function moduleNode(absFile: string, name: string, parentNode: any): any
	return setmetatable({
		__name = name,
		__path = absFile,
		__parent = parentNode,
	}, proxyMeta)
end

-- any: script proxies gain Parent and children as the filesystem is walked.
function proxyMeta.__index(self: any, key: string): any
	if key == "Name" then
		return rawget(self, "__name")
	end
	if key == "Parent" then
		local parent = rawget(self, "__parent")
		if parent ~= nil then
			return parent
		end
		local dir = rawget(self, "__dir")
		if dir == nil then
			local file = rawget(self, "__path")
			if type(file) == "string" then
				dir = string.match(file, "^(.*)/[^/]+$")
			end
		end
		if type(dir) ~= "string" then
			return nil
		end
		local parentDir = string.match(dir, "^(.*)/[^/]+$")
		if parentDir == nil then
			return nil
		end
		parent = directory(parentDir)
		rawset(self, "__parent", parent)
		return parent
	end

	local dir = rawget(self, "__dir")
	if type(dir) ~= "string" then
		return nil
	end
	local cachedKids = rawget(self, "__kids")
	if cachedKids == nil then
		cachedKids = {}
		rawset(self, "__kids", cachedKids)
	end
	local found = cachedKids[key]
	if found ~= nil then
		return found
	end

	local listed = childrenOf[dir]
	if listed == nil then
		return nil
	end
	if listed[key .. ".luau"] == "file" then
		found = moduleNode(dir .. "/" .. key .. ".luau", key, self)
	elseif listed[key] == "dir" then
		local folder = dir .. "/" .. key
		local inner = childrenOf[folder]
		if inner ~= nil and inner["init.luau"] == "file" then
			found = moduleNode(folder .. "/init.luau", key, self)
		else
			found = directory(folder)
			rawset(found, "__parent", self)
		end
	else
		return nil
	end
	cachedKids[key] = found
	return found
end

local function scriptFor(absFile: string): any
	local name = string.match(absFile, "([^/]+)%.luau$") or "Module"
	local dir = string.match(absFile, "^(.*)/[^/]+$")
	if dir == nil then
		error("no directory for " .. absFile)
	end
	return moduleNode(absFile, name, directory(dir))
end

-- any: the sandbox mixes Luau libraries with the script proxy.
local baseEnv: { [string]: any } = {
	math = math,
	table = table,
	string = string,
	assert = assert,
	error = error,
	pcall = pcall,
	type = type,
	typeof = typeof,
	tostring = tostring,
	tonumber = tonumber,
	coroutine = coroutine,
	setmetatable = setmetatable,
	getmetatable = getmetatable,
	rawget = rawget,
	rawset = rawset,
	rawequal = rawequal,
	rawlen = rawlen,
	pairs = pairs,
	ipairs = ipairs,
	next = next,
	select = select,
	utf8 = utf8,
	print = print,
	os = os,
	warn = warn,
}

-- The stand-in only implements NextNumber(min, max), which is all the pure modules call.
baseEnv.Random = {
	new = function(seed: number?)
		local state = (seed or 1) % 2147483647
		if state <= 0 then
			state += 2147483646
		end
		return {
			-- unknown: the receiver is unused. Only NextNumber(min, max) is implemented.
			NextNumber = function(_self: unknown, min: number, max: number): number
				state = (state * 16807) % 2147483647
				local unit = (state - 1) / 2147483646
				return min + (max - min) * unit
			end,
		}
	end,
}

local loadFile: (string) -> unknown

local function doRequire(mod: any): any
	if type(mod) ~= "table" then
		error("require expected a ModuleScript")
	end
	local path = rawget(mod, "__path")
	if type(path) ~= "string" then
		error("require expected a ModuleScript")
	end
	return loadFile(path)
end

baseEnv.require = doRequire

-- ReplicatedStorage.Shared is the Roblox path for common/shared. Server modules require it.
local replicatedStorage = setmetatable({}, {
	__index = function(_self: unknown, key: string): unknown
		if key == "Name" then
			return "ReplicatedStorage"
		end
		if key == "Shared" then
			return directory(ROOT .. "/common/shared")
		end
		return nil
	end,
})

local function bindableEvent(): any
	local waiting: { thread } = {}
	local event = {}
	event.Event = {
		Wait = function()
			table.insert(waiting, coroutine.running())
			coroutine.yield()
		end,
		Connect = function()
			return { Disconnect = function() end }
		end,
	}
	function event:Fire()
		local co = table.remove(waiting, 1)
		if co == nil then
			return
		end
		local ok, err = coroutine.resume(co)
		if not ok then
			error(err, 0)
		end
	end
	function event:Destroy() end
	return event
end

baseEnv.Instance = {
	new = function(className: string): any
		if className == "BindableEvent" then
			return bindableEvent()
		end
		error("Lune loader cannot create " .. className)
	end,
}

-- any: tests replace methods on these tables before a service module captures them.
local services: { [string]: any } = {
	InsertService = {},
	PolicyService = {},
	Players = {
		PlayerAdded = {
			Connect = function()
				return { Disconnect = function() end }
			end,
		},
		PlayerRemoving = {
			Connect = function()
				return { Disconnect = function() end }
			end,
		},
		GetPlayers = function()
			return {}
		end,
	},
	RunService = {},
	Workspace = {},
	CollectionService = {},
	GuiService = {},
	Lighting = {},
}

baseEnv.game = {
	GetService = function(_self: unknown, name: string): unknown
		if name == "ReplicatedStorage" then
			return replicatedStorage
		end
		local service = services[name]
		if service ~= nil then
			return service
		end
		error("Lune loader has no service " .. name)
	end,
}

local function makeEnv(scriptProxy: any): { [string]: any }
	local env = table.clone(baseEnv)
	env.script = scriptProxy
	env.require = doRequire
	return env
end

loadFile = function(absPath: string): unknown
	local hit = cache[absPath]
	if hit == PENDING then
		error("circular require: " .. absPath)
	end
	if hit == NIL then
		return nil
	end
	if hit ~= nil then
		return hit
	end
	cache[absPath] = PENDING

	local source = fs.readFile(absPath)
	local bytecode = luau.compile(source, {
		optimizationLevel = 1,
	})
	local chunk = luau.load(bytecode, {
		debugName = absPath,
		environment = makeEnv(scriptFor(absPath)),
	})
	if type(chunk) ~= "function" then
		error("compile " .. absPath .. ": " .. tostring(chunk))
	end
	-- any: luau.load returns an untyped function. This is the compiled-module boundary.
	local result = (chunk :: () -> any)()
	if result == nil then
		cache[absPath] = NIL
	else
		cache[absPath] = result
	end
	return result
end

local Loader = {}

function Loader.service(name: string): any
	return services[name]
end

-- Test files named `._*` are AppleDouble junk and are not tests. `report.luau` is a CLI.
function Loader.includeTest(name: string): boolean
	return Include.file(name)
end

function Loader.load(relativePath: string): unknown
	local abs = relativePath
	if string.sub(relativePath, 1, 1) ~= "/" then
		abs = ROOT .. "/" .. relativePath
	end
	local load: (string) -> unknown = loadFile
	return load(abs)
end

return Loader
