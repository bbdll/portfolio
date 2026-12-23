--!strict

-- Presentation numbers from GDD §7.5, §11.1, §12, and §14.3/§14.5.
-- Kick thresholds stay on the server. These are the timings the client has to display.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Plots = require(ReplicatedStorage.Shared.Config.Plots)

local PondRegions = require(ReplicatedStorage.Shared.Config.PondRegions)

local Presentation = {
	latencySec = 0.150,
	angleGapSec = 0.120,
	tokenTtlSec = 20,
	prefetchSec = 0.3,
	slowMoScale = 0.35,
	slowMoTail = 3,
	slowMoMaxSec = 6,
	letterbox = 0.08,
	chainFovDrop = 5,
	chainScaleFrom = 5,
	chainScaleStep = 0.10,
	slowMoChainScale = 2,
	chainGold = 10,
	replayChain = 12,
	replayOfferSec = 10,
	replayPlaySec = 8,
	replayAngles = 3,
	splashRings = 12,
	skipButtonPx = 150,
	minTouchPx = 44,
	gapPx = 8,
	strokePx = 2,
	revealHeight = 0.60,
	revealPortraitWidth = 0.80,
	revealLandscapeWidth = 0.46,
	hitPauseSec = 0.060,
	shakeMinStuds = 0.15,
	shakeMaxStuds = 0.30,
	hopStuds = 2,
	splashLifeSec = 0.45,
	dockPitch = Plots.pitch,
	dockCenterIndex = Plots.center,
	plotCount = Plots.plots,
	waterY = PondRegions.waterTop,
	panel = "#241E33",
	border = "#5C4E7A",
	ink = "#1A1423",
	perfect = "#6EE07A",
	overcharge = "#E23B4E",
	good = "#F2B33D",
	weak = "#B9AFC9",
	paper = "#F4F1EA",
}

table.freeze(Presentation)
return Presentation
