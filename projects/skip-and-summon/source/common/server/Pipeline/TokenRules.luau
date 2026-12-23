--!strict

-- Token issue, live taps, and the reward clock (GDD §14.3, §14.5). No Roblox services.

local AntiCheat = require(script.Parent.Parent.Config.AntiCheat)
local Assist = require(script.Parent.Assist)
local Pipeline = require(game:GetService("ReplicatedStorage").Shared.Config.Pipeline)

local params = Pipeline.Skip.params

export type Reason =
	"Early"
	| "LiveToken"
	| "BucketFull"
	| "Expired"
	| "Missing"
	| "NeedPower"
	| "TooSoon"
	| "Gap"
	| "Locked"

export type Token = {
	id: number,
	seed: number,
	issuedAt: number,
	powerPeriodSec: number,
	anglePeriodSec: number,
	stoneId: number,
	launcherId: number,
	lakeId: number,
	powerArrivedAt: number?,
	angleArrivedAt: number?,
	powerAuto: boolean,
	angleAuto: boolean,
	resolving: boolean,
}

export type Clock = {
	nextRewardAt: number,
	token: Token?,
	nextId: number,
}

export type IssueInput = {
	now: number,
	bucketFree: boolean,
	seed: number,
	powerPeriodSec: number,
	anglePeriodSec: number,
	stoneId: number,
	launcherId: number,
	lakeId: number,
}

export type LockSample = {
	at: number,
	auto: boolean,
}

local TokenRules = {}

function TokenRules.newClock(): Clock
	return {
		nextRewardAt = 0,
		token = nil,
		nextId = 1,
	}
end

-- Evaluated tap time. The 0.150 s allowance never moves earlier than the issue instant.
function TokenRules.evalTime(issuedAt: number, arrivedAt: number): number
	local shifted = arrivedAt - AntiCheat.latencyAllowanceSec
	if shifted < issuedAt then
		return issuedAt
	end
	if shifted > arrivedAt then
		return arrivedAt
	end
	return shifted
end

-- Saved Skip Speed, then the throw-count unlock, then the Turbo pass.
-- 0 is 1×, 1 is 1.5× after throw 10, 2 is 2.5× only while Turbo is owned.
function TokenRules.flightSpeed(throwsCompleted: number, turbo: boolean, selection: number): number
	local unlocked = throwsCompleted >= params.freeSpeedAfterThrow
	local choice = selection
	if choice ~= 0 and choice ~= 1 and choice ~= 2 then
		choice = 0
	end
	if choice == 2 and turbo then
		return params.turboSpeed
	end
	if choice >= 1 and unlocked then
		return params.freeSpeed
	end
	return 1
end

-- Flight length at 1×. The caller divides by flightSpeed.
function TokenRules.flightSec(bounces: number): number
	return params.flightBaseSec + params.flightPerBounceSec * bounces
end

-- Periods already include launcher steadiness and the onboarding window.
function TokenRules.periods(steadiness: number, throwIndex: number): (number, number)
	local scale = Assist.meterScale(throwIndex)
	return params.meterPowerPeriod * steadiness * scale, params.meterAnglePeriod * steadiness * scale
end

-- Whole milliseconds for the token payload. Clamped to the u16 wire.
function TokenRules.periodMs(periodSec: number): number
	local ms = math.floor(periodSec * 1000 + 0.5)
	if ms < 1 then
		return 1
	end
	if ms > 65535 then
		return 65535
	end
	return ms
end

local function dropExpired(clock: Clock, now: number)
	local token = clock.token
	if token == nil or token.resolving then
		return
	end
	if now - token.issuedAt > AntiCheat.tokenTtlSec then
		clock.token = nil
	end
end

-- Early and LiveToken, before any auto-sell. A refused clock must not sell a creature.
function TokenRules.blockIssue(clock: Clock, now: number): Reason?
	dropExpired(clock, now)
	if now < clock.nextRewardAt - AntiCheat.tokenPrefetchSec then
		return "Early"
	end
	if clock.token ~= nil then
		return "LiveToken"
	end
	return nil
end

-- Issues one token. Does not move nextRewardAt. A live unused token blocks another.
function TokenRules.tryIssue(clock: Clock, input: IssueInput): (Token?, Reason?)
	local blocked = TokenRules.blockIssue(clock, input.now)
	if blocked ~= nil then
		return nil, blocked
	end
	if not input.bucketFree then
		return nil, "BucketFull"
	end
	local token: Token = {
		id = clock.nextId,
		seed = input.seed,
		issuedAt = input.now,
		powerPeriodSec = input.powerPeriodSec,
		anglePeriodSec = input.anglePeriodSec,
		stoneId = input.stoneId,
		launcherId = input.launcherId,
		lakeId = input.lakeId,
		powerArrivedAt = nil,
		angleArrivedAt = nil,
		powerAuto = false,
		angleAuto = false,
		resolving = false,
	}
	clock.nextId += 1
	clock.token = token
	return token, nil
end

local function owned(clock: Clock, tokenId: number, now: number): (Token?, Reason?)
	local token = clock.token
	if token == nil or token.id ~= tokenId then
		dropExpired(clock, now)
		return nil, "Missing"
	end
	if token.resolving then
		return nil, "Locked"
	end
	if now - token.issuedAt > AntiCheat.tokenTtlSec then
		clock.token = nil
		return nil, "Expired"
	end
	return token, nil
end

-- Records the power tap. A tap at or after 12 s is the AFK auto-lock and is not Perfect.
function TokenRules.tryLockPower(clock: Clock, tokenId: number, now: number): (LockSample?, Reason?)
	local token, reason = owned(clock, tokenId, now)
	if token == nil then
		return nil, reason
	end
	if token.powerArrivedAt ~= nil then
		return nil, "Locked"
	end
	token.powerArrivedAt = now
	token.powerAuto = now - token.issuedAt >= params.afkAutoLockSec
	return {
		at = TokenRules.evalTime(token.issuedAt, now),
		auto = token.powerAuto,
	}, nil
end

-- Records the angle tap. Rejects before the reward clock and inside 120 ms of the power tap.
function TokenRules.tryLockAngle(clock: Clock, tokenId: number, now: number): (LockSample?, Reason?)
	local token, reason = owned(clock, tokenId, now)
	if token == nil then
		return nil, reason
	end
	if token.powerArrivedAt == nil then
		return nil, "NeedPower"
	end
	if token.angleArrivedAt ~= nil then
		return nil, "Locked"
	end
	if now < clock.nextRewardAt then
		return nil, "TooSoon"
	end
	if now - token.powerArrivedAt < AntiCheat.lockAngleMinGapSec then
		return nil, "Gap"
	end
	token.angleArrivedAt = now
	token.angleAuto = now - token.issuedAt >= params.afkAutoLockSec
	token.resolving = true
	return {
		at = TokenRules.evalTime(token.issuedAt, now),
		auto = token.angleAuto,
	}, nil
end

-- Server AFK lock. Returns the angle sample only when the reward clock already allows the throw.
function TokenRules.tryAutoLock(clock: Clock, now: number): (Token?, LockSample?, LockSample?)
	dropExpired(clock, now)
	local token = clock.token
	if token == nil or token.resolving then
		return nil, nil, nil
	end
	if token.powerArrivedAt == nil then
		token.powerArrivedAt = now
		token.powerAuto = true
	end
	if now < clock.nextRewardAt then
		return token, nil, nil
	end
	if token.angleArrivedAt ~= nil then
		return token, nil, nil
	end
	if now - (token.powerArrivedAt :: number) < AntiCheat.lockAngleMinGapSec then
		return token, nil, nil
	end
	token.angleArrivedAt = now
	token.angleAuto = true
	token.resolving = true
	local powerAt = TokenRules.evalTime(token.issuedAt, token.powerArrivedAt :: number)
	local angleAt = TokenRules.evalTime(token.issuedAt, now)
	return token, {
		at = powerAt,
		auto = token.powerAuto,
	}, {
		at = angleAt,
		auto = true,
	}
end

-- The tap already claimed this token. It stays until this returns it or TokenRules.clear.
-- A clock past the 20 s TTL does not drop a resolving token.
function TokenRules.revalidateClaim(clock: Clock, tokenId: number, now: number): (Token?, Reason?)
	if now ~= now or now == math.huge or now == -math.huge then
		return nil, "Missing"
	end
	local token = clock.token
	if token == nil or token.id ~= tokenId or not token.resolving then
		return nil, "Missing"
	end
	return token, nil
end

-- Cheat-log text for a refused tap. An expiry after a tap that was inside the TTL is not one.
function TokenRules.cheatReason(reason: string, afterClaim: boolean): string?
	if reason == "Expired" and afterClaim then
		return nil
	end
	if reason == "Expired" then
		return "expired token"
	end
	if reason == "NeedPower" then
		return "angle lock before power"
	end
	if reason == "TooSoon" then
		return "angle lock before nextRewardAt"
	end
	if reason == "Gap" then
		return "impossible meter timing"
	end
	return nil
end

-- True while an unused token is still inside the 20 s window.
function TokenRules.hasLive(clock: Clock, now: number): boolean
	dropExpired(clock, now)
	return clock.token ~= nil
end

-- Drops the live token after a grant or a failed resolve. Does not move nextRewardAt.
function TokenRules.clear(clock: Clock)
	clock.token = nil
end

function TokenRules.cancelAim(clock: Clock): number?
	local token = clock.token
	if not token or token.resolving or token.angleArrivedAt ~= nil then
		return nil
	end
	TokenRules.clear(clock)
	return token.id
end

-- nextRewardAt = now + flight / speed. A token issued 0.3 s early does not call this.
function TokenRules.scheduleReward(clock: Clock, now: number, bounces: number, speed: number)
	local pace = if speed > 0 then speed else 1
	clock.nextRewardAt = now + TokenRules.flightSec(bounces) / pace
end

return TokenRules
