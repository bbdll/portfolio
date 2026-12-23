--!strict

-- Token issue, tap timing, and the reward clock (GDD §14.3, §14.5).

-- any: runner harness
return function(t: any)
	local TokenRules = t.load("common/server/Pipeline/TokenRules.luau")
	local MeterThrow = t.load("common/server/Pipeline/MeterThrow.luau")
	local Meter = t.load("common/shared/Util/Meter.luau")

	local function issue(clock, now: number, free: boolean)
		return TokenRules.tryIssue(clock, {
			now = now,
			bucketFree = free,
			seed = 0,
			powerPeriodSec = 1.8,
			anglePeriodSec = 1.6,
			stoneId = 1,
			launcherId = 1,
			lakeId = 1,
		})
	end

	local clock = TokenRules.newClock()
	local token = issue(clock, 0, true)
	t.assertEq(token.id, 1, "first token id")
	t.assertEq(clock.nextRewardAt, 0, "issuing a token does not move nextRewardAt")
	local second, live = issue(clock, 0, true)
	t.assertEq(second, nil, "one live token")
	t.assertEq(live, "LiveToken", "second request is refused")

	TokenRules.clear(clock)
	clock.nextRewardAt = 10
	t.assertEq(TokenRules.blockIssue(clock, 9.69), "Early", "the clock refuses before any auto-sell")
	local early, earlyReason = issue(clock, 9.69, true)
	t.assertEq(early, nil, "token earlier than the 0.3 s prefetch")
	t.assertEq(earlyReason, "Early", "prefetch reject")
	t.assertEq(clock.nextRewardAt, 10, "a rejected prefetch leaves the reward clock")
	local prefetched = issue(clock, 9.7, true)
	t.assertEq(prefetched ~= nil, true, "token at nextRewardAt − 0.3 s")
	t.assertEq(clock.nextRewardAt, 10, "prefetch does not grant the catch early")

	local full = TokenRules.newClock()
	local blocked, blockedReason = issue(full, 0, false)
	t.assertEq(blocked, nil, "full bucket refuses the token")
	t.assertEq(blockedReason, "BucketFull", "bucket reason")

	local taps = TokenRules.newClock()
	issue(taps, 0, true)
	local beforePower, needPower = TokenRules.tryLockAngle(taps, 1, 0.2)
	t.assertEq(beforePower, nil, "angle before power")
	t.assertEq(needPower, "NeedPower", "angle-before-power reason")

	local power = TokenRules.tryLockPower(taps, 1, 1)
	t.assertEq(power.auto, false, "a tap before 12 s is manual")
	t.assertNear(power.at, 1 - 0.150, 1e-9, "power eval backs up 150 ms")
	local gap, gapReason = TokenRules.tryLockAngle(taps, 1, 1.05)
	t.assertEq(gap, nil, "angle inside 120 ms")
	t.assertEq(gapReason, "Gap", "gap reason")
	taps.nextRewardAt = 5
	local soon, soonReason = TokenRules.tryLockAngle(taps, 1, 1.2)
	t.assertEq(soon, nil, "angle before nextRewardAt")
	t.assertEq(soonReason, "TooSoon", "reward-clock reason")
	local angle = TokenRules.tryLockAngle(taps, 1, 5)
	t.assertEq(angle ~= nil, true, "angle at nextRewardAt")
	t.assertNear(angle.at, 5 - 0.150, 1e-9, "angle eval backs up 150 ms")

	local lateClock = TokenRules.newClock()
	issue(lateClock, 0, true)
	local late = TokenRules.tryLockPower(lateClock, 1, 12)
	t.assertEq(late.auto, true, "a lock at 12 s is the AFK auto-lock")
	local expiredClock = TokenRules.newClock()
	issue(expiredClock, 0, true)
	local expired, expiredReason = TokenRules.tryLockPower(expiredClock, 1, 20.001)
	t.assertEq(expired, nil, "token older than 20 s")
	t.assertEq(expiredReason, "Expired", "expired reason")
	local again = issue(expiredClock, 20.001, true)
	t.assertEq(again.id, 2, "an expired token can be replaced")

	t.assertEq(TokenRules.evalTime(100, 100), 100, "eval time never precedes the issue")
	t.assertEq(TokenRules.flightSpeed(9, false, 1), 1, "1.5× stays locked through throw 10")
	t.assertEq(TokenRules.flightSpeed(10, false, 1), 1.5, "free 1.5× after throw 10")
	t.assertEq(TokenRules.flightSpeed(0, true, 2), 2.5, "turbo is 2.5×")
	t.assertEq(TokenRules.flightSpeed(20, true, 0), 1, "a turbo owner who selected 1× stays at 1×")
	t.assertEq(TokenRules.flightSpeed(20, true, 1), 1.5, "a turbo owner who selected 1.5× stays at 1.5×")
	t.assertEq(TokenRules.flightSpeed(9, false, 2), 1, "2.5× before the unlock and without the pass is 1×")
	t.assertEq(TokenRules.flightSpeed(10, false, 2), 1.5, "2.5× without the pass falls back to 1.5×")

	local claimed = TokenRules.newClock()
	issue(claimed, 0, true)
	TokenRules.tryLockPower(claimed, 1, 1)
	local sample = TokenRules.tryLockAngle(claimed, 1, 1.2)
	t.assertEq(sample ~= nil, true, "a tap claims the token")
	local afkToken = TokenRules.tryAutoLock(claimed, 12)
	t.assertEq(afkToken, nil, "AFK cannot take a claimed tap")
	local still, stillReason = TokenRules.revalidateClaim(claimed, 1, 2)
	t.assertEq(still ~= nil, true, "the claim survives the policy wait")
	t.assertEq(stillReason, nil, "a live claim has no failure reason")
	TokenRules.scheduleReward(claimed, 5, 6, 1)
	t.assertNear(claimed.nextRewardAt, 5 + 1.68, 1e-9, "the flight clock starts at commit, not at the tap")

	local expiredClaim = TokenRules.newClock()
	issue(expiredClaim, 0, true)
	TokenRules.tryLockPower(expiredClaim, 1, 1)
	TokenRules.tryLockAngle(expiredClaim, 1, 1.2)
	local kept, keptReason = TokenRules.revalidateClaim(expiredClaim, 1, 20.001)
	t.assertEq(kept ~= nil, true, "a resolving token survives expiry")
	t.assertEq(keptReason, nil, "expiry after the tap is not a failed claim")
	t.assertEq(expiredClaim.token ~= nil, true, "the claim stays until commit or cancel")
	t.assertEq(TokenRules.hasLive(expiredClaim, 20.001), true, "a resolving token stays live past 20 s")
	local blockedIssue, liveReason = issue(expiredClaim, 20.001, true)
	t.assertEq(blockedIssue, nil, "issueToken cannot replace a claimed token")
	t.assertEq(liveReason, "LiveToken", "the claim still occupies the slot")
	local powerPeriod, anglePeriod = TokenRules.periods(1, 1)
	t.assertNear(powerPeriod, 3.6, 1e-9, "throws 1–3 double the power period")
	t.assertNear(anglePeriod, 3.2, 1e-9, "throws 1–3 double the angle period")
	local midPower, midAngle = TokenRules.periods(1, 4)
	t.assertNear(midPower, 2.7, 1e-9, "throws 4–10 stretch power by 1.5")
	t.assertNear(midAngle, 2.4, 1e-9, "throws 4–10 stretch angle by 1.5")
	local reward = TokenRules.newClock()
	TokenRules.scheduleReward(reward, 5, 6, 1)
	t.assertNear(reward.nextRewardAt, 5 + 1.68, 1e-9, "flight for 6 bounces is 1.68 s")
	TokenRules.scheduleReward(reward, 5, 6, 2.5)
	t.assertNear(reward.nextRewardAt, 5 + 1.68 / 2.5, 1e-9, "turbo divides the flight")

	local good = MeterThrow.resolve({
		seed = 0,
		powerPeriodSec = 1.8,
		anglePeriodSec = 1.6,
		issuedAt = 0,
		goodGood = true,
	}, { powerAt = 0, angleAt = 0, powerAuto = false, angleAuto = false })
	t.assertEq(good.power, 60, "Auto Skip power is the Good/Good reference")
	t.assertEq(good.angle, 12, "Auto Skip angle is Good")
	t.assertEq(good.pQ, 0.5, "Auto Skip power quality is Good")
	t.assertEq(good.aQ, 0.5, "Auto Skip angle quality is Good")

	local sampledNow = MeterThrow.resolve({
		seed = 0,
		powerPeriodSec = 1.8,
		anglePeriodSec = 1.6,
		issuedAt = 0,
		goodGood = false,
	}, { powerAt = 0, angleAt = 0, powerAuto = false, angleAuto = false })
	t.assertNear(sampledNow.power, Meter.power(0, 1.8, 0), 1e-9, "power lock uses the server sample")
	t.assertEq(sampledNow.pQ, 1, "seed 0 at t = 0 is Perfect power")
	t.assertEq(sampledNow.aQ, 1, "seed 0 at t = 0 is Perfect angle")
	local half = MeterThrow.resolve({
		seed = 0,
		powerPeriodSec = 1.8,
		anglePeriodSec = 1.6,
		issuedAt = 0,
		goodGood = false,
	}, { powerAt = 0.9, angleAt = 0.9, powerAuto = false, angleAuto = false })
	t.assertEq(half.pQ, 0, "half a power cycle is Weak")
	local auto = MeterThrow.resolve({
		seed = 0,
		powerPeriodSec = 1.8,
		anglePeriodSec = 1.6,
		issuedAt = 0,
		goodGood = false,
	}, { powerAt = 0, angleAt = 0, powerAuto = true, angleAuto = true })
	t.assertEq(auto.pQ, 0.5, "AFK auto-lock is not a Perfect power")
	t.assertEq(auto.aQ, 0.5, "AFK auto-lock is not a Perfect angle")

	local eval = TokenRules.evalTime(1000, 1000.9)
	local sampled = MeterThrow.resolve({
		seed = 4,
		powerPeriodSec = 1.8,
		anglePeriodSec = 1.6,
		issuedAt = 1000,
		goodGood = false,
	}, { powerAt = eval, angleAt = eval, powerAuto = false, angleAuto = false })
	local ms = (eval - 1000) * 1000
	t.assertNear(sampled.power, Meter.power(4, 1.8, ms), 1e-9, "meter time is the latency-adjusted sample")

	local BucketHold = t.load("common/server/Pipeline/BucketHold.luau")
	local Catch = t.load("common/server/Pipeline/CatchToAquarium.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")

	local Loadout = t.load("common/server/Pipeline/Loadout.luau")
	local Shop = t.load("common/server/ShopRules.luau")
	local menu = TokenRules.newClock()
	local gear = ProfileSchema.template()
	gear.Coins = 200
	gear.Lakes.Unlocked["2"] = true
	local aim = issue(menu, 10, true)
	local aimHold = BucketHold.place(aim.id, 30)
	t.assertEq(Loadout.midFlight(menu, 12), true, "live aim blocks equip before cancellation")
	local cancelled = TokenRules.cancelAim(menu)
	t.assertEq(cancelled, aim.id, "menu cancels unused aim")
	t.assertEq(BucketHold.release(aimHold, cancelled), nil, "cancel releases owner hold")
	t.assertEq(TokenRules.tryAutoLock(menu, 23), nil, "AFK timer cannot throw under menu")
	t.assertEq(Shop.buy(gear, "Stone", 2, Loadout.midFlight(menu, 23)), true, "buy after cancelling aim")
	t.assertEq(gear.Gear.Stone, 2, "Flat Slate auto equips")
	t.assertEq(Loadout.equip(gear, "Stone", 1, Loadout.midFlight(menu, 23)), true, "equip allowed in menu")
	t.assertEq(Loadout.travel(gear, 2, Loadout.midFlight(menu, 23)), true, "travel allowed in menu")
	local resumed = issue(menu, 24, true)
	TokenRules.tryLockPower(menu, resumed.id, 25)
	t.assertEq(TokenRules.cancelAim(menu), resumed.id, "menu cancels unthrown angle")
	local flight = issue(menu, 26, true)
	TokenRules.tryLockPower(menu, flight.id, 27)
	TokenRules.tryLockAngle(menu, flight.id, 28)
	t.assertEq(flight.resolving, true, "angle claims the throw")
	t.assertEq(TokenRules.cancelAim(menu), nil, "menu cannot cancel claimed throw")
	TokenRules.scheduleReward(menu, 28, 8, 1)
	TokenRules.clear(menu)
	t.assertEq(TokenRules.cancelAim(menu), nil, "menu cannot cancel committed flight")
	t.assertEq(Loadout.travel(gear, 1, Loadout.midFlight(menu, 28)), false, "flight still blocks travel")
	t.assertEq(Loadout.equip(gear, "Stone", 2, Loadout.midFlight(menu, 28)), false, "flight still blocks equip")
	t.assertEq(issue(menu, menu.nextRewardAt, true) ~= nil, true, "resume after real flight")

	local function commitClaim(claimedClock, slot, tokenId: number, at: number)
		local claimedToken, claimReason = TokenRules.revalidateClaim(claimedClock, tokenId, at)
		if claimedToken == nil then
			return nil, BucketHold.release(slot, tokenId), claimReason
		end
		TokenRules.clear(claimedClock)
		return claimedToken, BucketHold.release(slot, tokenId), nil
	end

	local function fullTank()
		local data = ProfileSchema.template()
		for index = 1, 50 do
			data.Creatures[tostring(index)] = {
				id = 101,
				m = {},
				s = false,
				h = false,
				t = 1,
				lake = 1,
				ob = false,
			}
		end
		data.Aquarium.Placed[1] = 1
		data.NextUid = 51
		return data
	end

	local claimedHold = TokenRules.newClock()
	local first = issue(claimedHold, 0, true)
	TokenRules.tryLockPower(claimedHold, first.id, 1)
	local claimedSample = TokenRules.tryLockAngle(claimedHold, first.id, 1.2)
	t.assertEq(claimedSample ~= nil, true, "the tap claims the token inside the TTL")
	local hold = BucketHold.place(first.id, math.huge)
	local now = 21
	local replacement, replaceReason = issue(claimedHold, now, true)
	t.assertEq(replacement, nil, "issueToken after 20 s does not replace the claim")
	t.assertEq(replaceReason, "LiveToken", "the resolving token blocks the new issue")
	local reserved, liveHold = BucketHold.count(hold, now)
	t.assertEq(reserved, 1, "the resolving token keeps its bucket hold")
	t.assertEq(Catch.unplace(fullTank(), 1, false, reserved), false, "unplace refuses while that hold is up")

	local newHold = BucketHold.place(2, now + 20)
	local committed, afterCommit, commitReason = commitClaim(claimedHold, newHold, first.id, now)
	t.assertEq(committed ~= nil, true, "commitClaim still accepts the old id")
	t.assertEq(commitReason, nil, "an in-TTL tap is not Expired at commit")
	local newReserved = BucketHold.count(afterCommit, now)
	t.assertEq(newReserved, 1, "commitClaim of the old id leaves the new hold at 1")
	t.assertEq(Catch.unplace(fullTank(), 1, false, newReserved), false, "unplace still refuses")
	t.assertEq(liveHold ~= nil, true, "the original hold record was stored")

	local flags = 0
	for _ = 1, 5 do
		if TokenRules.cheatReason("Expired", true) ~= nil then
			flags += 1
		end
	end
	t.assertEq(flags, 0, "five in-TTL expirations do not flag")
	t.assertEq(TokenRules.cheatReason("Expired", false), "expired token", "a tap after the TTL still flags")
end
