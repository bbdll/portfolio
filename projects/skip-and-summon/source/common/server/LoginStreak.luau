--!strict

-- 7-day login loop. One missed day in a cycle keeps the run. Two misses restart at day 1 (GDD §8.2).
-- Best and owned cosmetics stay. Rewards are earned items and income, never a like or a favorite.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Login = require(ReplicatedStorage.Shared.Config.Login)
local Formulas = require(ReplicatedStorage.Shared.Util.Formulas)
local TimeUtil = require(ReplicatedStorage.Shared.Util.TimeUtil)
local EconomyService = require(script.Parent.Services.EconomyService)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData

local ITEM_CAP = 99

local LoginStreak = {}

local function giveItem(data: Profile, key: "LuckyBait" | "LuckPotionEarned" | "SuperLuckEarned", count: number?)
	if count == nil or count <= 0 then
		return
	end
	local nextCount = data.Items[key] + count
	if nextCount > ITEM_CAP then
		nextCount = ITEM_CAP
	end
	data.Items[key] = nextCount
end

local function rewardFor(day: number): Login.LoginReward?
	for _, reward in Login.days do
		if reward.day == day then
			return reward
		end
	end
	return nil
end

local function grant(data: Profile, rewardDay: number, rate: number): boolean
	local reward = rewardFor(rewardDay)
	if reward == nil then
		return false
	end
	giveItem(data, "LuckyBait", reward.luckyBait)
	giveItem(data, "LuckPotionEarned", reward.luckPotion)
	giveItem(data, "SuperLuckEarned", reward.superLuck)
	local cosmetic = reward.cosmetic
	if cosmetic ~= nil and data.Cosmetics.Owned[cosmetic] == true and reward.cosmeticRepeat ~= nil then
		cosmetic = reward.cosmeticRepeat
	end
	if cosmetic ~= nil then
		data.Cosmetics.Owned[cosmetic] = true
	end
	local minutes = reward.minutes
	if minutes == nil or minutes <= 0 then
		return true
	end
	local income = rate
	if income ~= income or income < 0 or income == math.huge then
		income = 0
	end
	local coins = Formulas.incomeMinutes(income, minutes, Login.incomeFloor)
	return EconomyService.creditCoins(data, coins, "Login", `Day {rewardDay}`)
end

-- The menu and the grant use the same UTC boundary and grace day.
local function advance(data: Profile, today: number): (number, boolean)
	local login = data.Login
	local streak, grace = login.Streak, login.GraceUsedCycle
	local gap = if login.LastDay == 0 then 1 else today - login.LastDay

	-- Day 7, 14, … closes the cycle. The next miss belongs to the new cycle.
	if streak > 0 and streak % Login.cycle == 0 then
		grace = false
	end

	if login.LastDay == 0 or gap >= 3 or (gap == 2 and grace) then
		streak = 1
		grace = false
	elseif gap == 2 then
		streak += 1
		grace = true
	else
		streak += 1
		if (streak - 1) % Login.cycle == 0 then
			grace = false
		end
	end

	if streak < 1 then
		streak = 1
	end
	return streak, grace
end

function LoginStreak.available(data: Profile, now: number): number
	local today = TimeUtil.dayId(now)
	if data.Login.LastDay ~= 0 and today <= data.Login.LastDay then
		return 0
	end
	local streak = advance(data, today)
	return (streak - 1) % Login.cycle + 1
end

-- Claims today's reward. Returns the 1..7 reward day, or nil when today was already claimed.
function LoginStreak.claim(data: Profile, now: number, rate: number): number?
	if now ~= now or now < 0 or now == math.huge then
		return nil
	end
	local today = TimeUtil.dayId(now)
	local login = data.Login
	if login.LastDay ~= 0 and today <= login.LastDay then
		return nil
	end

	local savedStreak = login.Streak
	local savedBest = login.Best
	local savedLast = login.LastDay
	local savedGrace = login.GraceUsedCycle
	login.Streak, login.GraceUsedCycle = advance(data, today)
	if login.Best < login.Streak then
		login.Best = login.Streak
	end
	login.LastDay = today

	local rewardDay = ((login.Streak - 1) % Login.cycle) + 1
	local coins = data.Coins
	local life = data.LifetimeCoins
	local bait = data.Items.LuckyBait
	local potion = data.Items.LuckPotionEarned
	local superLuck = data.Items.SuperLuckEarned
	local owned = table.clone(data.Cosmetics.Owned)
	if not grant(data, rewardDay, rate) then
		login.Streak = savedStreak
		login.Best = savedBest
		login.LastDay = savedLast
		login.GraceUsedCycle = savedGrace
		data.Coins = coins
		data.LifetimeCoins = life
		data.Items.LuckyBait = bait
		data.Items.LuckPotionEarned = potion
		data.Items.SuperLuckEarned = superLuck
		data.Cosmetics.Owned = owned
		return nil
	end
	return rewardDay
end

return LoginStreak
