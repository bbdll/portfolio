--!strict

-- Onboarding floors, forced catches, and the funnel order (GDD §2.9, §9.3).

local Onboarding = require(game:GetService("ReplicatedStorage").Shared.Config.Onboarding)

export type AssistThrow = Onboarding.AssistThrow

local STEPS = {
	"Spawned",
	"PowerLocked",
	"FirstThrow",
	"FirstCatch",
	"FirstPlace",
	"FirstIncome",
	"FirstRare",
	"FirstUpgrade",
	"FirstSlot",
	"DailyClaimed",
	"SocialPrompt",
	"FirstLegendary",
	"Lake2Unlocked",
}

local Assist = {
	steps = STEPS,
}

-- Assist row for this 1-based lifetime throw, or nil after throw 3.
function Assist.forIndex(throwIndex: number): AssistThrow?
	for _, row in Onboarding.throws do
		if row.index == throwIndex then
			return row
		end
	end
	return nil
end

-- Meter period scale. Throws 1–3 run at half speed (period ×2). Throws 4–10 are ×1.5.
function Assist.meterScale(throwIndex: number): number
	if throwIndex <= 3 then
		return Onboarding.windowScaleThrows1To3
	end
	if throwIndex <= 10 then
		return Onboarding.windowScaleThrows4To10
	end
	return 1
end

-- Throws 1 and 3 are the forced catches. Those records cannot be gifted.
function Assist.isOnboardingCatch(throwIndex: number): boolean
	local row = Assist.forIndex(throwIndex)
	return row ~= nil and row.creatureId ~= nil
end

-- Chain and bounce records ignore throws 1–3.
function Assist.countsForBoards(throwIndex: number): boolean
	return throwIndex > Onboarding.leaderboardExcludeThroughThrow
end

-- Stone and launcher buys are step 8. A slot buy is step 9 and does not record FirstUpgrade.
function Assist.purchaseStep(kind: string): number?
	if kind == "Stone" or kind == "Launcher" then
		return 8
	end
	if kind == "Slot" then
		return 9
	end
	return nil
end

-- Funnel steps advance one at a time. A repeated or skipped step stays put.
function Assist.advance(current: number, requested: number): number
	if requested == current + 1 and requested >= 1 and requested <= #STEPS then
		return requested
	end
	return current
end

return Assist
