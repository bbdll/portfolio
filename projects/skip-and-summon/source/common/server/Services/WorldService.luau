--!strict

-- Shared weather, Surging roster, and the Blood Moon / admin event byte (GDD §6.3, §6.4, §8.4).
-- Rain, Wind, and Sunshower keep Clear lighting. Each client sets fog from its own lake.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Boosts = require(ReplicatedStorage.Shared.Config.Boosts)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local BoostService = require(script.Parent.BoostService)
local SkipService = require(script.Parent.SkipService)
local FogPreset = require(script.Parent.Parent.FogPreset)
local WorldClock = require(script.Parent.Parent.WorldClock)

local ADMIN_GOLDEN = 2
local BLOOD_MOON = 1

local adminId = 0
local adminEnds = 0

local WorldService = {}

local function clock(): number
	local now = workspace:GetServerTimeNow()
	if now ~= now or now < 0 or now == math.huge then
		return os.time()
	end
	return now
end

local function lightingName(weatherId: number): string
	if weatherId == 3 then
		return "Fog"
	end
	return "Clear"
end

local LAKE_FOLDER = {
	[1] = "PebblePond",
	[2] = "MistwoodLake",
	[3] = "GlacierMirror",
}

local function paint(target: Instance, lakeId: number, weatherId: number)
	local startDist, endDist = FogPreset.distances(lakeId, weatherId)
	target:SetAttribute("FogStart", startDist)
	target:SetAttribute("FogEnd", endDist)
end

local function applyLighting(weatherId: number, eventId: number)
	local presets = Lighting:FindFirstChild("Presets")
	if presets == nil then
		return
	end
	presets:SetAttribute("Weather", lightingName(weatherId))
	if eventId == BLOOD_MOON then
		presets:SetAttribute("Event", "Blood Moon")
	elseif eventId == ADMIN_GOLDEN then
		presets:SetAttribute("Event", "Golden Tide")
	else
		presets:SetAttribute("Event", "")
	end
	local kind = lightingName(weatherId)
	for id, name in LAKE_FOLDER do
		local folder = presets:FindFirstChild(name)
		if folder ~= nil then
			paint(folder, id, weatherId)
			local child = folder:FindFirstChild(kind)
			if child ~= nil then
				paint(child, id, weatherId)
			end
		end
	end
end

-- Wire event. 1 during a Blood Moon phase, 2 while an admin Golden Tide is up.
-- Throw luck does not read this byte. Blood Moon stays on the lake callback; id 2 is adminServerLuck.
local function wireEvent(now: number): number
	if adminId == ADMIN_GOLDEN and now < adminEnds then
		return ADMIN_GOLDEN
	end
	if WorldClock.bloodMoonPhase(now) then
		return BLOOD_MOON
	end
	return 0
end

local function u16(value: number): number
	if value ~= value or value < 0 then
		return 0
	end
	local whole = math.floor(value)
	if whole > 65535 then
		return 65535
	end
	return whole
end

-- True for a clock window, or for an admin event that has not ended.
function WorldService.eventActive(id: number): boolean
	local now = clock()
	if id == adminId and now < adminEnds then
		return true
	end
	return WorldClock.eventActive(id, now)
end

-- Dev trigger for Golden Tide (event id 2). `endsAt` is unix time.
function WorldService.setAdmin(id: number, endsAt: number)
	if id ~= id or endsAt ~= endsAt or endsAt < 0 or endsAt == math.huge then
		return
	end
	adminId = id
	adminEnds = endsAt
end

local function payload(now: number): {
	weather: number,
	weatherEndsAt: number,
	surging: { number },
	surgingEndsAt: number,
	tide: number,
	tideEndsAt: number?,
	event: number,
	eventEndsAt: number,
	resolvedTideMult: number,
}
	local weather = WorldClock.weatherId(now)
	if weather < 0 or weather > 4 then
		weather = 0
	end
	local roster = WorldClock.roster(now)
	local points, tideEnds = BoostService.worldTide(now)
	local eventId = wireEvent(now)
	local meterOn = tideEnds ~= nil and tideEnds > now
	local adminOn = eventId == ADMIN_GOLDEN
	local meterMult = if meterOn then Boosts.goldenTide.mult else 1
	local adminMult = if adminOn then Events.byId[2].luckMult else 1
	local resolved = if meterOn and adminOn then math.max(meterMult, adminMult) else 0
	return {
		weather = weather,
		weatherEndsAt = WorldClock.weatherEndsAt(now),
		surging = { u16(roster[1] or 0), u16(roster[2] or 0), u16(roster[3] or 0) },
		surgingEndsAt = WorldClock.surgingEndsAt(now),
		tide = u16(points),
		tideEndsAt = if tideEnds == nil then 0 else tideEnds,
		event = eventId,
		eventEndsAt = if adminOn then adminEnds else 0,
		resolvedTideMult = resolved,
	}
end

function WorldService.payload(now: number)
	return payload(now)
end

-- GDD §3.5 eventIncomeMult. No event in Config/Events publishes an income
-- multiplier, so resolved tank income stays ×1 until one does.
function WorldService.incomeMult(): number
	return 1
end

local function broadcast(now: number)
	local world = payload(now)
	applyLighting(world.weather, world.event)
	Net.World.FireAll(world)
	if world.event == BLOOD_MOON then
		local Metrics = require(script.Parent.Metrics)
		for _, player in Players:GetPlayers() do
			Metrics.funnel(player, "BloodMoon", 1, true)
		end
	end
end

function WorldService.init() end

function WorldService.start()
	SkipService.setWeatherId(function()
		return WorldClock.weatherId(clock())
	end)
	BoostService.setAdminLuck(function(): number?
		local now = clock()
		if adminId == ADMIN_GOLDEN and now < adminEnds then
			return Events.byId[2].luckMult
		end
		return nil
	end)
	SkipService.setLakeContext(function(lakeId: number): (number?, number?)
		local now = clock()
		return WorldClock.surging(lakeId, now), WorldClock.luckEventId(now)
	end)

	task.spawn(function()
		local last = ""
		while true do
			local now = clock()
			local weather = WorldClock.weatherId(now)
			local roster = WorldClock.roster(now)
			local points, tideEnds = BoostService.worldTide(now)
			local eventId = wireEvent(now)
			local key =
				`{weather}|{WorldClock.weatherEndsAt(now)}|{roster[1]}|{roster[2]}|{roster[3]}|{WorldClock.surgingEndsAt(
					now
				)}|{points}|{tideEnds or 0}|{eventId}`
			if key ~= last then
				last = key
				broadcast(now)
			end
			task.wait(1)
		end
	end)
end

return WorldService
