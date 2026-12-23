--!strict

-- ThrowResult payload: a fixed 60-bounce array and zone ids 1–4 (GDD §14.3).

local Pipeline = require(game:GetService("ReplicatedStorage").Shared.Config.Pipeline)

local HARD_CAP = Pipeline.Skip.params.bounceHardCap

local ZONE_ID = {
	Near = 1,
	Mid = 2,
	Far = 3,
	Shore = 4,
}

export type WireEvent = {
	tMs: number,
	distStuds: number,
	perfect: number,
}

export type WireCatch = {
	uid: number,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	oneInXLog: number,
	autoPlaced: boolean,
	sold: boolean,
	turned: boolean,
}

export type WireThrow = {
	tokenId: number,
	landingStuds: number,
	events: { WireEvent },
	zone: number,
	luck: number,
	catch: WireCatch,
	slowMo: boolean,
	flightStart: number,
}

export type WireEcho = {
	plot: number,
	bounces: number,
	reachPct: number,
	tier: number,
}

export type ChainEvent = {
	tMs: number,
	distStuds: number,
	perfect: boolean,
}

export type ChainView = {
	landingStuds: number,
	zone: string,
	events: { ChainEvent },
}

local Wire = {}

local function u16(n: number): number
	if n ~= n or n <= 0 or n == math.huge then
		return 0
	end
	local whole = math.floor(n + 0.5)
	if whole > 65535 then
		return 65535
	end
	return whole
end

-- Pads unused bounces with zeros. Perfect is 0 or 1, never a boolean.
-- `slowMo` is part of the ThrowResult payload ThrowResult.Fire sends.
function Wire.pad(chain: ChainView): { WireEvent }
	local events: { WireEvent } = table.create(HARD_CAP)
	for index = 1, HARD_CAP do
		local source = chain.events[index]
		if source == nil then
			events[index] = { tMs = 0, distStuds = 0, perfect = 0 }
		else
			events[index] = {
				tMs = u16(source.tMs),
				distStuds = u16(source.distStuds),
				perfect = if source.perfect then 1 else 0,
			}
		end
	end
	return events
end

function Wire.throwResult(
	tokenId: number,
	chain: ChainView,
	luck: number,
	catchInfo: WireCatch,
	slowMo: boolean,
	flightStart: number?
): WireThrow
	local events = Wire.pad(chain)
	local startAt = flightStart or 0
	if startAt ~= startAt or startAt < 0 or startAt == math.huge then
		startAt = 0
	end
	local zone = ZONE_ID[chain.zone]
	if zone == nil then
		zone = 1
	end
	local shown = luck
	if shown ~= shown or shown == math.huge or shown == -math.huge then
		shown = 0
	end
	local muts: { number } = {}
	for index = 1, math.min(#catchInfo.muts, 2) do
		muts[index] = catchInfo.muts[index]
	end
	return {
		tokenId = tokenId,
		landingStuds = u16(chain.landingStuds),
		events = events,
		zone = zone,
		luck = shown,
		catch = {
			uid = catchInfo.uid,
			creatureId = catchInfo.creatureId,
			muts = muts,
			shiny = catchInfo.shiny,
			huge = catchInfo.huge,
			oneInXLog = u16(catchInfo.oneInXLog),
			autoPlaced = catchInfo.autoPlaced,
			sold = catchInfo.sold,
			turned = catchInfo.turned == true,
		},
		slowMo = slowMo,
		flightStart = startAt,
	}
end

-- Other players' stones. The owner keeps the 60-row path on ThrowResult.
function Wire.echo(plot: number, chain: ChainView, reachPct: number, tier: number): WireEcho
	local bounces = #chain.events
	if bounces > 255 then
		bounces = 255
	end
	local reach = math.floor(reachPct + 0.5)
	if reach < 0 then
		reach = 0
	elseif reach > 100 then
		reach = 100
	end
	local shownTier = tier
	if shownTier < 1 then
		shownTier = 1
	elseif shownTier > 7 then
		shownTier = 7
	end
	local shownPlot = plot
	if shownPlot < 1 then
		shownPlot = 1
	elseif shownPlot > 8 then
		shownPlot = 8
	end
	return {
		plot = shownPlot,
		bounces = bounces,
		reachPct = reach,
		tier = shownTier,
	}
end

return Wire
