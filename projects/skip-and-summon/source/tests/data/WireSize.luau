--!strict

-- Encoded sizes for the worst-case ThrowResult and ThrowEcho (GDD §14.9).
-- any: runner harness. The generated Zap module is loaded with a mock DataModel.

return function(t: any)
	local fs = require("@lune/fs")
	local luau = require("@lune/luau")

	local captured = {
		reliable = -1,
		echo = -1,
		buff = buffer.create(0),
	}

	local function newInst(className: string)
		local inst = {
			ClassName = className,
			Name = "",
			children = {},
			OnServerEvent = {
				Connect = function()
					return { Disconnect = function() end }
				end,
			},
		}
		inst.OnUnreliableServerEvent = inst.OnServerEvent
		function inst:FindFirstChild(name: string)
			for _, child in self.children do
				if child.Name == name then
					return child
				end
			end
			return nil
		end
		function inst:IsA(class: string): boolean
			return self.ClassName == class
		end
		function inst:FireClient(_player, buff)
			if className == "UnreliableRemoteEvent" then
				captured.echo = buffer.len(buff)
			else
				captured.reliable = buffer.len(buff)
				captured.buff = buff
			end
		end
		function inst:FireAllClients() end
		return setmetatable(inst, {
			__newindex = function(self, key, value)
				if key == "Parent" and type(value) == "table" and type(rawget(value, "children")) == "table" then
					table.insert(value.children, self)
				end
				rawset(self, key, value)
			end,
		})
	end

	local replicated = newInst("Folder")
	local env = {
		game = {
			GetService = function(_self: unknown, name: string)
				if name == "RunService" then
					return {
						IsClient = function()
							return false
						end,
						IsRunning = function()
							return true
						end,
						Heartbeat = {
							Connect = function()
								return { Disconnect = function() end }
							end,
						},
					}
				end
				if name == "ReplicatedStorage" then
					return replicated
				end
				if name == "Players" then
					return {
						PlayerRemoving = {
							Connect = function()
								return { Disconnect = function() end }
							end,
						},
						GetPlayers = function()
							return {}
						end,
					}
				end
				error(name)
			end,
		},
		Instance = { new = newInst },
		CFrame = {
			Angles = function()
				return {}
			end,
		},
		buffer = buffer,
		bit32 = bit32,
		math = math,
		table = table,
		string = string,
		error = error,
		assert = assert,
		type = type,
		typeof = typeof,
		tostring = tostring,
		tonumber = tonumber,
		pairs = pairs,
		ipairs = ipairs,
		next = next,
		select = select,
		pcall = pcall,
		xpcall = xpcall,
		print = print,
		setmetatable = setmetatable,
		getmetatable = getmetatable,
		rawget = rawget,
		rawset = rawset,
		rawlen = rawlen,
		_G = {},
		task = { spawn = function() end, defer = function() end },
		utf8 = utf8,
	}

	local source = fs.readFile(t.root .. "/common/shared/Net/Server.luau")
	local bytecode = luau.compile(source, { optimizationLevel = 1 })
	local chunk = luau.load(bytecode, { environment = env, debugName = "ZapServer" })
	if type(chunk) ~= "function" then
		t.fail("zap server did not compile")
	end
	-- any: generated Zap chunk. The compiled-module boundary is not a concrete type.
	local net = (chunk :: () -> any)()
	local player = {}

	net.ThrowEcho.Fire(player, {
		plot = 4,
		bounces = 255,
		reachPct = 100,
		tier = 7,
	})
	t.assertEq(captured.echo <= 16, true, "ThrowEcho stays within 16 bytes")
	t.assertEq(captured.echo > 0, true, "ThrowEcho carries the stone")

	local events = {}
	for index = 1, 60 do
		events[index] = { tMs = index, distStuds = index * 3, perfect = index % 2 }
	end
	net.ThrowResult.Fire(player, {
		tokenId = 1,
		landingStuds = 650,
		events = events,
		zone = 4,
		luck = 50,
		catch = {
			uid = 8,
			creatureId = 310,
			muts = { 1, 2 },
			shiny = true,
			huge = true,
			oneInXLog = 4000,
			autoPlaced = true,
			sold = false,
			turned = true,
		},
		slowMo = true,
		flightStart = 12.5,
	})
	net.SendEvents()
	t.assertEq(captured.reliable <= 400, true, "60-bounce ThrowResult stays within 400 bytes")
	t.assertEq(captured.reliable, 332, "60-bounce ThrowResult with two mutations")

	local above = 4294967296
	net.LeaderboardPage.Fire(player, {
		board = 2,
		scope = 1,
		page = 0,
		rows = {
			{ name = "Mika", value = above },
		},
	})
	net.SendEvents()
	-- event id, board, scope, page, row count, name length, "Mika", then the f64 score
	local encoded = buffer.readf64(captured.buff, 10)
	t.assertEq(encoded, above, "leaderboard f64 round-trips a score above 2^32")
	local below = 4294967295
	net.LeaderboardPage.Fire(player, {
		board = 2,
		scope = 1,
		page = 0,
		rows = {
			{ name = "Mika", value = below },
		},
	})
	net.SendEvents()
	t.assertEq(buffer.readf64(captured.buff, 10), below, "leaderboard f64 round-trips a score below 2^32")
end
