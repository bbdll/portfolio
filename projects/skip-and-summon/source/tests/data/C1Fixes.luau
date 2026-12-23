--!strict

-- Policy, luck plumbing, loadout, warnings, and rollback (GDD §5.6, §10.4, §14.3).

-- any: runner harness
return function(t: any)
	local PolicyCache = t.load("common/server/PolicyCache.luau")
	local PolicyDecision = t.load("common/server/PolicyDecision.luau")
	local WarnGate = t.load("common/server/Util/WarnGate.luau")
	local RateLimiter = t.load("common/server/Util/RateLimiter.luau")
	local Snapshot = t.load("common/server/Util/Snapshot.luau")
	local LiveLuck = t.load("common/server/Pipeline/LiveLuck.luau")
	local Loadout = t.load("common/server/Pipeline/Loadout.luau")
	local TokenRules = t.load("common/server/Pipeline/TokenRules.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local Luck = t.load("common/shared/Util/Luck.luau")
	local Boosts = t.load("common/shared/Config/Boosts.luau")
	local Events = t.load("common/shared/Config/Events.luau")
	local Stones = t.load("common/shared/Config/Stones.luau")
	local Launchers = t.load("common/shared/Config/Launchers.luau")

	local cache = PolicyCache.new()
	local first = PolicyCache.begin(cache)
	local second = PolicyCache.begin(cache)
	t.assertEq(PolicyCache.canReceivePaidLuck(cache), false, "paid luck stays closed while a refresh is pending")
	t.assertEq(PolicyCache.canTrade(cache), false, "trading stays closed while a refresh is pending")
	t.assertEq(PolicyCache.finish(cache, first, "eligible", "eligible"), false, "an older refresh cannot write")
	t.assertEq(cache.paid, "failed", "a stale success does not replace the closed state")
	t.assertEq(PolicyCache.canReceivePaidLuck(cache), false, "one refresh is still pending")
	t.assertEq(PolicyCache.finish(cache, second, "restricted", "restricted"), true, "the newest refresh writes")
	t.assertEq(PolicyCache.canReceivePaidLuck(cache), false, "restricted stays closed")
	t.assertEq(PolicyCache.canTrade(cache), false, "restricted trading stays closed")

	local open = PolicyCache.new()
	local ticket = PolicyCache.begin(open)
	t.assertEq(PolicyCache.finish(open, ticket, "eligible", "eligible"), true, "the only refresh writes")
	t.assertEq(PolicyCache.canReceivePaidLuck(open), true, "a finished eligible refresh opens paid luck")
	t.assertEq(PolicyCache.canTrade(open), true, "a finished eligible refresh opens trading")

	t.assertEq(PolicyDecision.allowGift(false, "failed"), true, "a decline releases even when the lookup fails")
	t.assertEq(PolicyDecision.allowGift(true, "failed"), false, "a failed lookup blocks the accept")
	t.assertEq(PolicyDecision.allowGift(true, "restricted"), false, "a restricted player cannot accept")
	t.assertEq(PolicyDecision.allowGift(true, "eligible"), true, "an eligible accept goes through")

	local gate = {}
	t.assertEq(WarnGate.note(gate, "1:rejected:Equip", 0, 5), 1, "the first rejection warns")
	t.assertEq(WarnGate.note(gate, "1:rejected:Equip", 1, 5), nil, "a repeat inside the window stays quiet")
	t.assertEq(WarnGate.note(gate, "1:rejected:Equip", 2, 5), nil, "another repeat stays quiet")
	t.assertEq(WarnGate.note(gate, "1:rejected:Equip", 6, 5), 3, "the next window reports the repeated count")
	WarnGate.note(gate, "9:rejected:Equip", 0, 5)
	WarnGate.clearPrefix(gate, "9:")
	t.assertEq(WarnGate.note(gate, "9:rejected:Equip", 1, 5), 1, "a departed player warns again")

	-- any: the limiter only uses the player as a table key.
	local who = {} :: any
	local took = 0
	for _ = 1, 4 do
		if RateLimiter.take(who, "Equip", 100) then
			took += 1
		end
	end
	t.assertEq(took, 4, "Equip bursts to 4")
	t.assertEq(RateLimiter.take(who, "Equip", 100), false, "the fifth Equip in the same instant is limited")
	RateLimiter.clear(who)
	t.assertEq(RateLimiter.take(who, "Equip", 100), true, "clearing the player resets the rate bucket")

	local data = { Coins = 1, Creatures = { ["1"] = { id = 1 } } }
	local applied = Snapshot.apply(data, function(live)
		live.Coins = 9
		live.Creatures["2"] = { id = 2 }
		error("placement")
	end)
	t.assertEq(applied, false, "a thrown mutation rolls back")
	t.assertEq(data.Coins, 1, "rollback restores coins")
	t.assertEq(data.Creatures["2"], nil, "rollback drops the partial creature")
	t.assertEq(data.Creatures["1"].id, 1, "rollback keeps the original creature")

	local profile = ProfileSchema.template()
	local slate = Stones.byId[2]
	local sling = Launchers.byId[2]
	profile.Gear.Stones[slate.name] = true
	profile.Gear.Launchers[sling.name] = true
	profile.Lakes.Unlocked["2"] = true
	t.assertEq(Loadout.equip(profile, "Stone", 2, false), true, "an owned stone equips")
	t.assertEq(profile.Gear.Stone, 2, "the equipped stone is stored")
	t.assertEq(Loadout.equip(profile, "Stone", 3, false), false, "an unowned stone does not equip")
	t.assertEq(profile.Gear.Stone, 2, "a refused equip leaves the stone")
	t.assertEq(Loadout.equip(profile, "Launcher", 2, false), true, "an owned launcher equips")
	t.assertEq(profile.Gear.Launcher, 2, "the equipped launcher is stored")
	t.assertEq(Loadout.equip(profile, "Stone", 2, true), false, "equip refuses during flight")
	t.assertEq(Loadout.travel(profile, 2, false), true, "an unlocked lake can be traveled")
	t.assertEq(profile.Lakes.Current, 2, "travel stores the current lake")
	t.assertEq(Loadout.travel(profile, 3, false), false, "a locked lake cannot be traveled")
	t.assertEq(profile.Lakes.Current, 2, "a refused travel leaves the lake")
	t.assertEq(Loadout.travel(profile, 1, true), false, "travel refuses during flight")

	local clock = TokenRules.newClock()
	t.assertEq(Loadout.midFlight(clock, 0), false, "idle is not mid-flight")
	TokenRules.scheduleReward(clock, 10, 6, 1)
	t.assertEq(Loadout.midFlight(clock, 11), true, "flight continues until nextRewardAt")
	t.assertEq(Loadout.midFlight(clock, 10 + 1.68), false, "flight is over at nextRewardAt")
	local aiming = TokenRules.newClock()
	TokenRules.tryIssue(aiming, {
		now = 0,
		bucketFree = true,
		seed = 0,
		powerPeriodSec = 1.8,
		anglePeriodSec = 1.6,
		stoneId = 1,
		launcherId = 1,
		lakeId = 1,
	})
	t.assertEq(Loadout.midFlight(aiming, 1), true, "a live token is still mid-flight")

	local chain = { steps = 0, perfectSteps = 0, bestChain = 0, zone = "Near" }
	local stone = { luck = 1 }
	local launcher = { luck = 1 }
	local bare = Luck.finalLuck(chain, stone, launcher, 50, nil)
	local eligible = LiveLuck.boostInput(profile, true, { serverLuck = true, eventId = 1 })
	local restricted = LiveLuck.boostInput(profile, false, { serverLuck = true, eventId = 1 })
	t.assertNear(
		Luck.boostMult(eligible),
		Boosts.serverLuck.mult * Events.byId[1].luckMult,
		1e-9,
		"eligible Server Luck and Blood Moon multiply"
	)
	t.assertNear(
		Luck.finalLuck(chain, stone, launcher, 50, eligible),
		bare * Boosts.serverLuck.mult * Events.byId[1].luckMult,
		1e-9,
		"those multipliers reach finalLuck"
	)
	t.assertNear(
		Luck.boostMult(restricted),
		Events.byId[1].luckMult,
		1e-9,
		"Server Luck drops for a restricted thrower"
	)
	local tide = LiveLuck.boostInput(profile, false, { goldenTide = true, serverLuck = true })
	t.assertNear(
		Luck.boostMult(tide),
		Boosts.goldenTide.mult,
		1e-9,
		"Golden Tide still applies when paid luck is closed"
	)
	local social = LiveLuck.boostInput(profile, false, {
		friendMult = 1 + Boosts.friend.perFriend,
		groupMult = 1 + Boosts.group.bonus,
	})
	t.assertNear(
		Luck.boostMult(social),
		(1 + Boosts.friend.perFriend) * (1 + Boosts.group.bonus),
		1e-9,
		"friend and group luck multiply"
	)
	local idle = LiveLuck.boostInput(profile, false, nil)
	t.assertEq(Luck.boostMult(idle), 1, "missing boost sources stay at 1×")
	local adminTide = LiveLuck.boostInput(profile, true, {
		goldenTide = true,
		serverLuck = true,
		adminServerLuck = Events.byId[2].luckMult,
	})
	t.assertEq(Luck.boostMult(adminTide), 3, "admin Golden Tide shares the server/tide slot")
	t.assertEq(adminTide.eventMult, 1, "admin Golden Tide is not a second event multiplier")
	t.assertEq(adminTide.adminServerLuck, 3, "admin Golden Tide is the server/tide slot")
end
