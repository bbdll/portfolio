--!strict

-- Fun & Replayable Activities Pack v1: lake targets, shore secrets, mini-goals and titles.
-- Design data (names, copy, tuning) is Codex's, generated into FunPackData.luau. This file adds lookups,
-- spot placement and the engineering limits the server and client share.

local Data = require(script.Parent.FunPackData)

export type Reward = {
	kind: string,
	minutes: number?,
	throws: number?,
	count: number?,
	steps: number?,
}

export type TargetDef = {
	key: string,
	name: string,
	shape: string,
	color: string,
	glow: string,
	radiusStuds: number,
	weight: number,
	minReachFrac: number,
	maxReachFrac: number,
	driftStudsPerSec: number,
	lifeSec: number,
	reward: Reward,
	nightOnly: boolean,
	toast: string,
}

export type StreakStep = { count: number, throws: number, label: string }

export type SecretDef = {
	key: string,
	name: string,
	area: string,
	prop: string,
	color: string,
	spots: number,
	respawnSec: number,
	holdSec: number,
	actionText: string,
	reward: Reward,
	rareChance: number,
	nightOnly: boolean,
	toast: string,
	lore: string,
}

export type ChallengeDef = {
	id: string,
	title: string,
	desc: string,
	kind: string,
	target: number,
	param: number?,
	nightOnly: boolean,
	reward: { minutes: number, bait: number, potion: number },
	weight: number,
}

export type TitleDef = {
	key: string,
	name: string,
	color: string,
	earn: { kind: string, count: number },
	blurb: string,
}

export type Spot = {
	index: number,
	key: string,
	secret: string,
	secretIndex: number,
	slot: number,
	area: string,
	x: number,
	z: number,
}

local raw = Data :: any

local targets: { TargetDef } = raw.targets.kinds
local secrets: { SecretDef } = raw.secrets
local challenges: { ChallengeDef } = raw.challenges.list
local titles: { TitleDef } = raw.titles
local steps: { StreakStep } = raw.targets.streak.steps

-- Spot candidates (X, Z) per area. Hub: walkways between the four pavilions and behind them.
-- Lakes: the shore strip just past the water on both banks, inside each lake's Z band
-- (Pebble 0-150, Plinkwillow 150-350, Blinkfrost 350-700). Y comes from a ground ray at build time.
local AREAS: { [string]: { { number } } } = {
	hub = {
		{ 0, -14 },
		{ -64, -16 },
		{ 64, -16 },
		{ -128, -14 },
		{ 128, -14 },
		{ -64, -54 },
		{ 64, -54 },
		{ 0, -54 },
		{ -150, -30 },
		{ 150, -30 },
		{ -128, -54 },
		{ 128, -54 },
	},
	pebble = {
		{ -146, 28 },
		{ 146, 40 },
		{ -150, 72 },
		{ 150, 86 },
		{ -146, 118 },
		{ 146, 132 },
		{ -158, 50 },
		{ 158, 104 },
		{ -158, 140 },
		{ 158, 18 },
		{ -150, 96 },
		{ 150, 60 },
	},
	mistwood = {
		{ -148, 172 },
		{ 148, 190 },
		{ -152, 226 },
		{ 152, 244 },
		{ -148, 282 },
		{ 148, 300 },
		{ -156, 330 },
		{ 156, 336 },
		{ -152, 200 },
		{ 152, 214 },
		{ -148, 258 },
		{ 148, 268 },
	},
	glacier = {
		{ -150, 380 },
		{ 150, 410 },
		{ -152, 452 },
		{ 152, 488 },
		{ -150, 530 },
		{ 150, 566 },
		{ -154, 604 },
		{ 154, 640 },
		{ -150, 672 },
		{ 150, 690 },
		{ -152, 420 },
		{ 152, 520 },
	},
}

local FunPack = {
	version = raw.version :: number,
	targets = targets,
	secrets = secrets,
	challenges = challenges,
	titles = titles,
	streakSteps = steps,
	breakToast = raw.targets.streak.breakToast :: string,
	maxPerLane = raw.targets.maxPerLane :: number,
	respawnSec = raw.targets.respawnSec :: { number },
	luckBurstMult = raw.targets.luckBurstMult :: number,
	personalBest = raw.personalBest :: { bounceToast: string, distanceToast: string, minutesReward: number },
	active = raw.challenges.active :: number,
	rerollSec = raw.challenges.rerollSec :: number,
	copy = raw.copy :: {
		burstChip: string,
		burstFull: string,
		luckyThrow: string,
		luckyThrows: string,
		hudChallenges: string,
		hudFinds: string,
		challengeDone: string,
		titleUnlocked: string,
		secretRespawn: string,
	},

	-- Engineering limits (not design): reach for a secret claim, claim spacing, coin floors, caps.
	areas = AREAS,
	maxSpots = 40,
	claimReach = 16,
	claimGapSec = 0.4,
	coinFloor = 20,
	itemCap = 99,
	burstCap = 10,
	streakCap = 999,
	dailyFullPay = 24,
	overCapMult = 0.5,
	maxBoardRows = 6,
	-- Server tick for spawning and expiring lake targets.
	tickSec = 0.5,

	targetByKey = {} :: { [string]: TargetDef },
	targetIndex = {} :: { [string]: number },
	secretByKey = {} :: { [string]: SecretDef },
	secretIndex = {} :: { [string]: number },
	challengeById = {} :: { [string]: ChallengeDef },
	challengeIndex = {} :: { [string]: number },
	titleByKey = {} :: { [string]: TitleDef },
	titleIndex = {} :: { [string]: number },
	spots = {} :: { Spot },
	spotByKey = {} :: { [string]: Spot },
}

for i, def in targets do
	FunPack.targetByKey[def.key] = def
	FunPack.targetIndex[def.key] = i
end
for i, def in secrets do
	FunPack.secretByKey[def.key] = def
	FunPack.secretIndex[def.key] = i
end
for i, def in challenges do
	FunPack.challengeById[def.id] = def
	FunPack.challengeIndex[def.id] = i
end
for i, def in titles do
	FunPack.titleByKey[def.key] = def
	FunPack.titleIndex[def.key] = i
end

-- Deterministic spot list: secrets in file order, each taking the next free candidate in its area.
-- Stops at maxSpots so the runtime part count stays small (2 parts per spot).
do
	local used: { [string]: number } = {}
	for secretIndex, def in secrets do
		local pool = AREAS[def.area]
		if pool == nil then
			continue
		end
		for slot = 1, def.spots do
			if #FunPack.spots >= FunPack.maxSpots then
				break
			end
			local nextFree = (used[def.area] or 0) + 1
			local xz = pool[nextFree]
			if xz == nil then
				break
			end
			used[def.area] = nextFree
			local spot: Spot = {
				index = #FunPack.spots + 1,
				key = def.key .. ":" .. tostring(slot),
				secret = def.key,
				secretIndex = secretIndex,
				slot = slot,
				area = def.area,
				x = xz[1],
				z = xz[2],
			}
			table.insert(FunPack.spots, spot)
			FunPack.spotByKey[spot.key] = spot
		end
	end
end

-- Repeat the ladder on long streaks. A Copper Clapper can cross more than one step.
function FunPack.streakReward(previous: number, streak: number, extra: number): number
	local throws = 0
	for count = previous + 1, streak do
		local step = (count - 1) % steps[#steps].count + 1
		for _, row in steps do
			if step == row.count then
				throws += row.throws + extra
				break
			end
		end
	end
	return throws
end

-- "{n}" / "{title}" / "{name}" fill for toasts and descriptions.
function FunPack.fill(text: string, key: string, value: string): string
	local out = string.gsub(text, "{" .. key .. "}", function()
		return value
	end)
	return out
end

return FunPack
