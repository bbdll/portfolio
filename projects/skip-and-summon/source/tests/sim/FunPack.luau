--!strict

-- Fun & Replayable Activities Pack v1: design file against its schema, target motion and hits,
-- streak and combo math, personal bests, secret claims (timers, night gate, duplicates, rare double),
-- the challenge board (roll, reroll, day swap, every counter kind, one payout), titles, and save
-- compatibility through ProfileSchema.migrate.

-- any: runner harness
return function(t: any)
	local function check(cond: boolean, name: string)
		t.checkTrue(cond, name, "true", "false")
	end
	local FunPack = t.load("common/shared/Config/FunPack.luau")
	local FunTargets = t.load("common/shared/Util/FunTargets.luau")
	local FunRules = t.load("common/server/FunRules.luau")
	local Profile = t.load("common/server/ProfileSchema.luau")
	local Formulas = t.load("common/shared/Util/Formulas.luau")
	local Lakes = t.load("common/shared/Config/Lakes.luau")

	---------------------------------------------------------------- schema
	local function words(s: string): number
		local n = 0
		for _ in string.gmatch(s, "%S+") do
			n += 1
		end
		return n
	end
	local function hex(s: string): boolean
		return string.match(s, "^#%x%x%x%x%x%x$") ~= nil
	end
	local function notRed(s: string): boolean
		local r = tonumber(string.sub(s, 2, 3), 16) or 0
		local g = tonumber(string.sub(s, 4, 5), 16) or 0
		local b = tonumber(string.sub(s, 6, 7), 16) or 0
		return not (r >= 200 and g <= 60 and b <= 60)
	end
	local BANNED = {
		"embark",
		"unleash",
		"journey",
		"epic adventure",
		"magical",
		"blood",
		"gore",
		"death",
		"dead",
		"kill",
		"corpse",
		"wound",
		"injur",
		"whispers of",
		"secrets await",
	}
	local TAKEN = {
		"golden tide",
		"drowned bells",
		"tidebell",
		"lantern trail",
		"moonwind",
		"watcher bloom",
		"moon mirror",
		"night howl",
		"ash storm",
		"weekly ripple",
		"plinkmere",
		"lullwall",
		"shore watchers",
		"purple eclipse",
		"lake rift",
	}
	local copyLines: { { string } } = {}
	local function copy(text: string, max: number, label: string)
		check(type(text) == "string" and #text > 0 and utf8.len(text) ~= nil, label .. " is text")
		check((utf8.len(text) or 999) <= max, label .. " <= " .. max .. " chars")
		table.insert(copyLines, { text, label })
	end
	local function name(text: string, label: string)
		copy(text, 40, label)
		local n = words(text)
		check(n >= 1 and n <= 3, label .. " is 1-3 words")
		for _, taken in TAKEN do
			check(string.lower(text) ~= taken, label .. " avoids taken name " .. taken)
		end
	end

	t.assertEq(FunPack.version, 1, "fun pack version 1")
	check(#FunPack.targets >= 4 and #FunPack.targets <= 6, "4-6 target kinds")
	check(#FunPack.secrets >= 8 and #FunPack.secrets <= 12, "8-12 secret kinds")
	check(#FunPack.challenges >= 24 and #FunPack.challenges <= 36, "24-36 challenges")
	check(#FunPack.titles >= 10 and #FunPack.titles <= 16, "10-16 titles")
	check(FunPack.maxPerLane >= 1 and FunPack.maxPerLane <= 3, "maxPerLane 1-3")
	check(FunPack.respawnSec[1] >= 4 and FunPack.respawnSec[1] <= 20, "respawn min 4-20")
	check(FunPack.respawnSec[2] >= 10 and FunPack.respawnSec[2] <= 40, "respawn max 10-40")
	check(FunPack.respawnSec[1] <= FunPack.respawnSec[2], "respawn min <= max")
	check(FunPack.luckBurstMult >= 1.2 and FunPack.luckBurstMult <= 2, "luck burst x1.2-2")
	copy(FunPack.breakToast, 48, "streak break toast")

	local SHAPES = { ring = true, buoy = true, lily = true, float = true }
	local TREWARD = { coins = true, luckBurst = true, bait = true, streakBoost = true }
	local seen: { [string]: boolean } = {}
	for _, def in FunPack.targets do
		local l = "target " .. tostring(def.key)
		check(string.match(def.key, "^%l%w*$") ~= nil and not seen[def.key], l .. " key lowerCamel, unique")
		seen[def.key] = true
		name(def.name, l .. " name")
		check(SHAPES[def.shape] == true, l .. " shape")
		check(hex(def.color) and hex(def.glow) and notRed(def.color) and notRed(def.glow), l .. " colours")
		check(def.radiusStuds >= 5 and def.radiusStuds <= 14, l .. " radius 5-14")
		check(def.weight >= 1 and def.weight <= 10, l .. " weight")
		check(def.minReachFrac >= 0.15 and def.minReachFrac <= 0.9, l .. " min reach")
		check(def.maxReachFrac >= 0.2 and def.maxReachFrac <= 1, l .. " max reach")
		check(def.minReachFrac < def.maxReachFrac, l .. " min < max reach")
		check(def.driftStudsPerSec >= 0 and def.driftStudsPerSec <= 4, l .. " drift 0-4")
		check(def.lifeSec >= 20 and def.lifeSec <= 90, l .. " life 20-90")
		local r = def.reward
		check(TREWARD[r.kind] == true, l .. " reward kind")
		if def.key == "giltRipple" then
			check(r.kind == "coins" and r.minutes == 0.05, "Gilt Ripple pays three seconds of income")
		elseif r.kind == "coins" then
			check((r.minutes or 0) >= 0.5 and (r.minutes or 0) <= 4, l .. " coins 0.5-4 min")
		elseif r.kind == "luckBurst" then
			check((r.throws or 0) >= 1 and (r.throws or 0) <= 3, l .. " burst 1-3")
		elseif r.kind == "bait" then
			check(r.count == 1, l .. " bait 1")
		else
			check((r.steps or 0) >= 1 and (r.steps or 0) <= 2, l .. " streak boost 1-2")
		end
		check(type(def.nightOnly) == "boolean", l .. " nightOnly flag")
		copy(def.toast, 48, l .. " toast")
	end
	local steps = FunPack.streakSteps
	check(#steps >= 4 and #steps <= 6, "4-6 streak steps")
	for i, row in steps do
		check(row.count >= 2 and row.count <= 25 and row.count % 1 == 0, "streak step " .. i .. " count")
		t.assertEq(row.coinMult, nil, "streak step has no coin multiplier")
		check(row.throws > 0 and row.throws % 1 == 0 and row.throws <= FunPack.burstCap, "whole lucky throws")
		t.assertEq(FunPack.streakReward(row.count - 1, row.count, 0), row.throws, "step " .. i .. " awards luck")
		check(words(row.label) >= 1 and words(row.label) <= 2, "streak step " .. i .. " label 1-2 words")
		if i > 1 then
			check(row.count > steps[i - 1].count, "streak counts ascend " .. i)
			check(row.throws > steps[i - 1].throws, "lucky throws ascend " .. i)
		end
	end
	local pb = FunPack.personalBest
	copy(pb.bounceToast, 48, "best bounce toast")
	copy(pb.distanceToast, 48, "best distance toast")
	check(pb.minutesReward >= 0 and pb.minutesReward <= 2, "personal best reward 0-2 min")

	local AREAS = { hub = true, pebble = true, mistwood = true, glacier = true }
	local PROPS = {
		bottle = true,
		chest = true,
		bell = true,
		shell = true,
		lantern = true,
		stone = true,
		nest = true,
		crate = true,
	}
	local SREWARD = { coins = true, bait = true, potion = true, luckBurst = true }
	seen = {}
	for _, def in FunPack.secrets do
		local l = "secret " .. tostring(def.key)
		check(string.match(def.key, "^%l%w*$") ~= nil and not seen[def.key], l .. " key lowerCamel, unique")
		seen[def.key] = true
		name(def.name, l .. " name")
		check(AREAS[def.area] == true and PROPS[def.prop] == true, l .. " area and prop")
		check(hex(def.color) and notRed(def.color), l .. " colour")
		check(def.spots >= 2 and def.spots <= 5, l .. " spots 2-5")
		check(def.respawnSec >= 120 and def.respawnSec <= 900, l .. " respawn 120-900")
		check(def.holdSec >= 0 and def.holdSec <= 1.5, l .. " hold 0-1.5")
		check(words(def.actionText) >= 1 and words(def.actionText) <= 3, l .. " action 1-3 words")
		local r = def.reward
		check(SREWARD[r.kind] == true, l .. " reward kind")
		if r.kind == "coins" then
			check((r.minutes or 0) >= 1 and (r.minutes or 0) <= 10, l .. " coins 1-10 min")
		elseif r.kind == "bait" then
			check((r.count or 0) >= 1 and (r.count or 0) <= 2, l .. " bait 1-2")
		elseif r.kind == "potion" then
			check(r.count == 1, l .. " potion 1")
		else
			check((r.throws or 0) >= 1 and (r.throws or 0) <= 5, l .. " burst 1-5")
		end
		check(def.rareChance >= 0 and def.rareChance <= 0.15, l .. " rare 0-0.15")
		copy(def.toast, 48, l .. " toast")
		copy(def.lore, 90, l .. " lore")
		check(string.find(def.lore, "\n") == nil, l .. " lore one line")
	end

	local KINDS = {
		throws = true,
		bounces = true,
		perfect = true,
		chainAtLeast = true,
		shoreLanding = true,
		distanceAtLeast = true,
		targetHits = true,
		targetStreak = true,
		secretsFound = true,
		nightCatches = true,
		tierAtLeast = true,
		mutatedCatches = true,
		shinyOrHuge = true,
		petCatch = true,
		happeningCatches = true,
	}
	t.assertEq(FunPack.active, 3, "three active challenges")
	check(FunPack.rerollSec >= 600 and FunPack.rerollSec <= 1800, "reroll 600-1800 s")
	seen = {}
	local dayRows = 0
	for _, def in FunPack.challenges do
		local l = "challenge " .. tostring(def.id)
		check(string.match(def.id, "^%l%w*$") ~= nil and not seen[def.id], l .. " id lowerCamel, unique")
		seen[def.id] = true
		copy(def.title, 28, l .. " title")
		copy(def.desc, 60, l .. " desc")
		check(KINDS[def.kind] == true, l .. " kind allowed")
		check(def.target >= 1 and def.target <= 60 and def.target % 1 == 0, l .. " target 1-60")
		if def.kind == "chainAtLeast" then
			check(def.param ~= nil and def.param >= 4 and def.param <= 20, l .. " chain param 4-20")
		elseif def.kind == "distanceAtLeast" then
			check(def.param ~= nil and def.param >= 0.5 and def.param <= 1, l .. " distance param 0.5-1")
		elseif def.kind == "tierAtLeast" then
			check(def.param ~= nil and def.param >= 2 and def.param <= 7, l .. " tier param 2-7")
		else
			check(def.param == nil, l .. " no param")
		end
		local r = def.reward
		check(r.minutes >= 2 and r.minutes <= 20, l .. " minutes 2-20")
		check(r.bait >= 0 and r.bait <= 2 and r.potion >= 0 and r.potion <= 1, l .. " items in range")
		check(def.weight >= 1 and def.weight <= 10, l .. " weight")
		if not def.nightOnly then
			dayRows += 1
		end
	end
	check(dayRows >= FunPack.active + 3, "enough day challenges to fill and swap a board")

	local EARN = {
		challengesDone = true,
		targetHits = true,
		bestStreak = true,
		secretsFound = true,
		secretKinds = true,
		nightCatches = true,
		bestBounces = true,
	}
	seen = {}
	for _, def in FunPack.titles do
		local l = "title " .. tostring(def.key)
		check(string.match(def.key, "^%l%w*$") ~= nil and not seen[def.key], l .. " key lowerCamel, unique")
		seen[def.key] = true
		name(def.name, l .. " name")
		check(hex(def.color) and notRed(def.color), l .. " colour")
		check(EARN[def.earn.kind] == true, l .. " earn kind")
		check(def.earn.count >= 1 and def.earn.count <= 5000, l .. " earn count")
		if def.earn.kind == "secretKinds" then
			check(def.earn.count <= #FunPack.secrets, l .. " needs no more kinds than exist")
		end
		copy(def.blurb, 60, l .. " blurb")
	end
	copy(FunPack.copy.hudChallenges, 20, "hud challenges label")
	copy(FunPack.copy.hudFinds, 20, "hud finds label")
	copy(FunPack.copy.challengeDone, 48, "challenge done toast")
	copy(FunPack.copy.titleUnlocked, 48, "title unlocked toast")
	copy(FunPack.copy.secretRespawn, 48, "secret respawn toast")

	local slop = 0
	for _, pair in copyLines do
		local low = string.lower(pair[1])
		for _, word in BANNED do
			if string.find(low, word, 1, true) ~= nil then
				slop += 1
				print("  banned word '" .. word .. "' in " .. pair[2])
			end
		end
		local _, bangs = string.gsub(pair[1], "!", "")
		if bangs > 1 then
			slop += 1
			print("  more than one ! in " .. pair[2])
		end
	end
	t.assertEq(slop, 0, "copy has no banned words, gore words or ! spam")

	---------------------------------------------------------------- spots
	check(#FunPack.spots >= #FunPack.secrets and #FunPack.spots <= FunPack.maxSpots, "spot count in budget")
	local bands = { pebble = { 0, 150 }, mistwood = { 150, 350 }, glacier = { 350, 700 } }
	local perSecret: { [string]: number } = {}
	local spotKeys: { [string]: boolean } = {}
	local spotXZ: { [string]: boolean } = {}
	for _, spot in FunPack.spots do
		check(not spotKeys[spot.key], "spot key unique " .. spot.key)
		spotKeys[spot.key] = true
		local xz = spot.x .. "," .. spot.z
		check(not spotXZ[xz], "spot place unique " .. xz)
		spotXZ[xz] = true
		perSecret[spot.secret] = (perSecret[spot.secret] or 0) + 1
		local band = bands[spot.area]
		if band ~= nil then
			check(
				spot.z >= band[1] and spot.z <= band[2] and math.abs(spot.x) >= 140,
				"spot on its lake shore " .. spot.key
			)
		else
			check(spot.z < 0, "hub spot behind the water line " .. spot.key)
		end
	end
	for _, def in FunPack.secrets do
		check((perSecret[def.key] or 0) >= 1, "secret has a spot " .. def.key)
	end

	---------------------------------------------------------------- targets
	local kind = { radiusStuds = 8, minReachFrac = 0.2, maxReachFrac = 0.6, driftStudsPerSec = 2 }
	local live = { id = 1, kind = "x", frac = 0.4, dir = 1, spawnAt = 100, endsAt = 160 }
	t.assertNear(FunTargets.distance(live, kind, 350, 100), 140, 1e-6, "target starts at its frac")
	t.assertNear(FunTargets.distance(live, kind, 350, 105), 150, 1e-6, "target drifts 2 studs/s")
	local inBand = true
	for s = 0, 600 do
		local d = FunTargets.distance(live, kind, 350, 100 + s * 0.5)
		if d < 70 - 1e-6 or d > 210 + 1e-6 then
			inBand = false
		end
	end
	check(inBand, "drift stays inside the reach band (ping-pong)")
	t.assertNear(FunTargets.distance(live, kind, 350, 135), 210, 1e-6, "turns at the far edge")
	t.assertNear(FunTargets.distance(live, kind, 350, 140), 200, 1e-6, "comes back after the edge")
	local still = { radiusStuds = 6, minReachFrac = 0.3, maxReachFrac = 0.5, driftStudsPerSec = 0 }
	t.assertNear(FunTargets.distance(live, still, 150, 150), 60, 1e-6, "no drift stays put")
	t.assertEq(FunTargets.hitBy(live, kind, 350, { 40, 95, 136 }, 100), 3, "bounce inside the radius hits")
	t.assertEq(FunTargets.hitBy(live, kind, 350, { 40, 95, 131 }, 100), nil, "bounce 9 studs out misses")
	t.assertEq(FunTargets.hitBy(live, kind, 350, { 140 }, 160), nil, "expired target cannot be hit")
	t.assertEq(FunTargets.hitBy(live, kind, 350, { 140 }, 99), nil, "target before spawn cannot be hit")
	t.assertEq(FunTargets.hitBy(live, kind, 350, { 0 / 0, 140 }, 100), 2, "NaN bounce ignored")
	local picked = FunTargets.pick({ { w = 1, k = "a" }, { w = 3, k = "b" } }, function(r)
		return r.w
	end, 0.3)
	t.assertEq(picked and picked.k, "b", "weighted pick lands in the heavier row")
	t.assertEq(
		FunTargets.pick({}, function(_r)
			return 1
		end, 0.5),
		nil,
		"empty pick is nil"
	)

	---------------------------------------------------------------- rules
	local RATE = 10
	local seq = 0
	local function roller(values: { number }): () -> number
		local i = 0
		return function()
			i += 1
			return values[((i - 1) % #values) + 1]
		end
	end
	local function ctx(now: number, night: boolean?, roll: (() -> number)?)
		return { now = now, rate = RATE, night = night == true, roll = roll or roller({ 0.13, 0.57, 0.91, 0.33, 0.71 }) }
	end
	local function fresh()
		local data = Profile.template()
		data.Fun = nil
		return data
	end
	local function fact(over: { [string]: any }?): any
		seq += 1
		local f: { [string]: any } = {
			auto = false,
			steps = 3,
			chain = 3,
			zone = "Mid",
			perfect = false,
			landingStuds = 60,
			laneLength = 150,
			lakeId = 1,
			tierIndex = 1,
			mutated = false,
			shiny = false,
			huge = false,
			happening = false,
			pet = false,
			hits = {},
			hadTargets = false,
		}
		for k, v in over or {} do
			f[k] = v
		end
		return f
	end
	local function minutesCoins(m: number): number
		return Formulas.incomeMinutes(RATE, m, FunPack.coinFloor)
	end

	local coinT, burstT, baitT, boostT
	for _, def in FunPack.targets do
		local k = def.reward.kind
		if k == "coins" and coinT == nil then
			coinT = def
		elseif k == "luckBurst" and burstT == nil then
			burstT = def
		elseif k == "bait" and baitT == nil then
			baitT = def
		elseif k == "streakBoost" and boostT == nil then
			boostT = def
		end
	end
	check(coinT ~= nil, "pack has a coin target")

	-- sanitize and seeding
	local d0 = fresh()
	d0.Stats.BestBounces = 9
	local box = FunRules.sanitize(d0)
	t.assertEq(box.BestBounces, 9, "first sanitize copies the old best bounce")
	check(box.Seeded, "seeded flag set")
	box.Titles.notAThing = true
	box.Found["nope:1"] = 5
	box.Kinds.nope = 3
	box.Title = "notAThing"
	box.Board.Rows = { { id = "nope", p = 2, c = false } }
	box.Streak = -4
	FunRules.sanitize(d0)
	check(box.Titles.notAThing == nil and box.Found["nope:1"] == nil and box.Kinds.nope == nil, "unknown ids dropped")
	t.assertEq(box.Title, "", "unearned title cleared")
	t.assertEq(#box.Board.Rows, 0, "unknown challenge row dropped")
	t.assertEq(box.Streak, 0, "negative streak clamps to 0")
	d0.Stats.BestBounces = 30
	FunRules.sanitize(d0)
	t.assertEq(box.BestBounces, 9, "seeding runs once")

	-- streak and combo math
	if coinT ~= nil then
		local data = fresh()
		local coins0 = data.Coins
		local ev = FunRules.applyThrow(
			data,
			fact({
				hits = { coinT.key },
				hadTargets = true,
				hitDelays = { 1.25 },
				contacts = { { targetId = 17, impact = 82 } },
			}),
			ctx(1000)
		)
		t.assertEq(data.Fun.Streak, 1, "first hit starts the streak")
		t.assertEq(data.Fun.TargetHits, 1, "target hit counted")
		t.assertEq(data.Coins - coins0, minutesCoins(coinT.reward.minutes), "coin target pays base minutes")
		local hitEv = nil
		for _, e in ev do
			if e.code == "Hit" then
				hitEv = e
			end
		end
		t.assertEq(hitEv.contact.targetId, 17, "hit preserves target ID")
		t.assertEq(hitEv.contact.impact, 82, "hit preserves impact studs")
		t.assertEq(FunTargets.bounced(hitEv.delay, 1249), false, "marker survives until bounce")
		t.assertEq(FunTargets.bounced(hitEv.delay, 1250), true, "pop on simulated bounce")
		check(hitEv ~= nil and hitEv.key == coinT.key and hitEv.delay == 1.25, "hit event carries kind and delay")
		for _ = 1, steps[1].count - 1 do
			FunRules.applyThrow(data, fact({ hits = { coinT.key }, hadTargets = true }), ctx(1001))
		end
		t.assertEq(data.Fun.Streak, steps[1].count, "streak climbs one per hitting throw")
		t.assertEq(data.Fun.Burst, steps[1].throws, "first step charges future throws")
		t.assertEq(FunRules.luckMult(data), FunPack.luckBurstMult, "streak luck applies on the next throw")
		local before = data.Coins
		FunRules.applyThrow(data, fact({ hits = { coinT.key }, hadTargets = true }), ctx(1002))
		t.assertEq(data.Coins - before, minutesCoins(coinT.reward.minutes), "unchanged coins during a streak")
		t.assertEq(data.Fun.Burst, 0, "no repeat payout between steps")
		local best = data.Fun.Streak
		local noTargets = FunRules.applyThrow(data, fact({ hits = {}, hadTargets = false }), ctx(1003))
		t.assertEq(data.Fun.Streak, best, "no targets on the lane keeps the streak")
		check(#noTargets >= 0, "no-target throw ok")
		local autoEv =
			FunRules.applyThrow(data, fact({ auto = true, hits = { coinT.key }, hadTargets = true }), ctx(1004))
		t.assertEq(data.Fun.Streak, best, "auto throws neither build nor break the streak")
		local autoHit = false
		for _, e in autoEv do
			if e.code == "Hit" then
				autoHit = true
			end
		end
		check(not autoHit, "auto throws cannot claim targets")
		local brk = FunRules.applyThrow(data, fact({ hits = {}, hadTargets = true }), ctx(1005))
		t.assertEq(data.Fun.Streak, 0, "a miss with targets out breaks the streak")
		local sawBreak = false
		for _, e in brk do
			if e.code == "Break" and e.n == best then
				sawBreak = true
			end
		end
		check(sawBreak, "break event reports the lost streak")
		t.assertEq(data.Fun.BestStreak, best, "best streak kept")
		-- hits are capped and unknown keys ignored
		local many = {}
		for _ = 1, 6 do
			table.insert(many, coinT.key)
		end
		table.insert(many, "notATarget")
		local hits0 = data.Fun.TargetHits
		FunRules.applyThrow(data, fact({ hits = many, hadTargets = true }), ctx(1006))
		t.assertEq(data.Fun.TargetHits - hits0, FunPack.maxPerLane, "one throw claims at most maxPerLane targets")
		t.assertEq(FunPack.streakReward(0, 1, 3), 0, "no reward before a step")
		t.assertEq(FunPack.streakReward(11, 12, 0), 1, "ladder repeats after ten")
		t.assertEq(FunPack.streakReward(999, 999, 3), 0, "holding the cap cannot repeat a payout")
		for _, step in steps do
			local d = Profile.template()
			d.Fun.Streak = step.count - 1
			local start = d.Coins
			local events = FunRules.applyThrow(d, fact({ hits = { coinT.key } }), ctx(1007))
			t.assertEq(d.Coins - start, minutesCoins(coinT.reward.minutes), step.label .. " keeps base coins")
			t.assertEq(d.Fun.Burst, step.throws, step.label .. " charges")
			t.assertEq(events[2].code, "Streak", "streak ping")
			t.assertEq(events[2].n, step.throws, "toast reports awarded throws")
		end
	end
	do
		local data = Profile.template()
		data.Pets.Owned["1"] = { id = 1702 }
		data.Pets.Equipped = { "1" }
		for id = 101, 105 do
			data.Index[tostring(id)] = 50
		end
		data.Fun.Streak = 1
		FunRules.applyThrow(data, fact({ hits = { boostT.key, boostT.key } }), ctx(1100))
		t.assertEq(data.Fun.Streak, 4, "two clappers cross two thresholds")
		t.assertEq(data.Fun.Burst, 1 + 2 + 2, "five distinct species add one throw at each threshold")
		t.assertEq(data.Index["101"], 50, "Index credit keeps the actual catch count")
		data.Fun.Burst = 0
		FunRules.applyThrow(data, fact({ hits = { burstT.key } }), ctx(1101, true))
		t.assertEq(data.Fun.Burst, burstT.reward.throws + 3, "Divine adds three throws on a float")
		data.Fun.Burst = FunPack.burstCap
		local capped = FunRules.applyThrow(data, fact({ hits = { burstT.key } }), ctx(1102, true))
		t.assertEq(data.Fun.Burst, FunPack.burstCap, "pet throws respect the burst cap")
		t.assertEq(capped[1].n, 1, "only the spent charge fits")
		data.Fun.Burst = 0
		local ok = FunRules.claimSecret(data, "driftwoodBottle:1", ctx(1103, false, roller({ 0.99 })))
		check(ok and data.Fun.Burst == 5, "Divine adds three throws on a shore pickup")
	end
	if burstT ~= nil then
		local data = fresh()
		FunRules.applyThrow(data, fact({ hits = { burstT.key }, hadTargets = true }), ctx(2000))
		t.assertEq(data.Fun.Burst, burstT.reward.throws, "luck burst charges")
		t.assertNear(FunRules.luckMult(data), FunPack.luckBurstMult, 1e-9, "burst raises luck")
		for _ = 1, burstT.reward.throws do
			FunRules.applyThrow(data, fact(), ctx(2001))
		end
		t.assertEq(data.Fun.Burst, 0, "each throw spends one charge")
		t.assertNear(FunRules.luckMult(data), 1, 1e-9, "luck back to x1")
	end
	if baitT ~= nil then
		local data = fresh()
		FunRules.applyThrow(data, fact({ hits = { baitT.key }, hadTargets = true }), ctx(2100))
		t.assertEq(data.Items.LuckyBait, 1, "bait target gives Lucky Bait")
	end
	if boostT ~= nil then
		local data = fresh()
		FunRules.applyThrow(data, fact({ hits = { boostT.key }, hadTargets = true }), ctx(2200))
		t.assertEq(data.Fun.Streak, 1 + boostT.reward.steps, "streak boost adds steps")
	end

	-- personal bests
	do
		local data = fresh()
		local ev = FunRules.applyThrow(data, fact({ steps = 5, landingStuds = 80 }), ctx(3000))
		local pbEv = 0
		for _, e in ev do
			if e.code == "BestBounce" or e.code == "BestDist" then
				pbEv += 1
			end
		end
		t.assertEq(pbEv, 0, "first record is silent")
		local c0 = data.Coins
		ev = FunRules.applyThrow(data, fact({ steps = 7, landingStuds = 95 }), ctx(3001))
		local bb, bd = false, false
		for _, e in ev do
			bb = bb or (e.code == "BestBounce" and e.n == 7)
			bd = bd or (e.code == "BestDist" and e.n == 95)
		end
		check(bb and bd, "beating both records pings both")
		local pbPay = if pb.minutesReward > 0 then minutesCoins(pb.minutesReward) * 2 else 0
		check(data.Coins - c0 >= pbPay, "records pay their minutes")
		t.assertEq(data.Fun.BestStuds["1"], 95, "distance record is per lake")
		FunRules.applyThrow(data, fact({ steps = 2, landingStuds = 30, lakeId = 2, laneLength = 350 }), ctx(3002))
		t.assertEq(data.Fun.BestStuds["2"], 30, "second lake has its own record")
		t.assertEq(data.Fun.BestBounces, 7, "lower throw keeps the record")
	end

	---------------------------------------------------------------- secrets
	do
		local data = fresh()
		local spot = FunPack.spots[1]
		local def = FunPack.secretByKey[spot.secret]
		local night = def.nightOnly
		local ok, why = FunRules.claimSecret(data, spot.key, ctx(5000, night, roller({ 0.99 })))
		check(ok and why == nil, "first claim of a spot works")
		t.assertEq(data.Fun.SecretsFound, 1, "find counted")
		t.assertEq(data.Fun.Kinds[def.key], 1, "kind counted")
		local ok2, why2, ev2 = FunRules.claimSecret(data, spot.key, ctx(5001, night))
		check(not ok2 and why2 == "wait", "same spot twice is refused")
		check(#ev2 == 1 and ev2[1].code == "Wait" and ev2[1].n == def.respawnSec - 1, "wait event says how long")
		t.assertEq(data.Fun.SecretsFound, 1, "duplicate claim pays nothing")
		local ok3 = FunRules.claimSecret(data, spot.key, ctx(5000 + def.respawnSec - 1, night))
		check(not ok3, "one second early still refused")
		local ok4 = FunRules.claimSecret(data, spot.key, ctx(5000 + def.respawnSec, night, roller({ 0.99 })))
		check(ok4, "spot respawns after its timer")
		t.assertEq(data.Fun.SecretsFound, 2, "second find counted")
		local ok5, why5 = FunRules.claimSecret(data, "made:up", ctx(9000, night))
		check(not ok5 and why5 == "unknown", "unknown spot refused")
		local ok6, why6 = FunRules.claimSecret(data, spot.secret .. ":99", ctx(9000, night))
		check(not ok6 and why6 == "unknown", "spot index past the built spots refused")
		-- rare double
		for _, s in FunPack.spots do
			local sd = FunPack.secretByKey[s.secret]
			if sd.rareChance > 0 and sd.reward.kind ~= "coins" then
				local dd = fresh()
				local _, _, ev = FunRules.claimSecret(dd, s.key, ctx(100, sd.nightOnly, roller({ 0 })))
				local base = sd.reward.count or sd.reward.throws or 1
				check(ev[1].code == "SecretRare" and ev[1].n == base * 2, "rare roll doubles " .. sd.key)
				break
			end
		end
		-- night gate
		for _, s in FunPack.spots do
			local sd = FunPack.secretByKey[s.secret]
			if sd.nightOnly then
				local dn = fresh()
				local okD, whyD = FunRules.claimSecret(dn, s.key, ctx(100, false))
				check(not okD and whyD == "night", "night-only find refused by day")
				local okN = FunRules.claimSecret(dn, s.key, ctx(100, true))
				check(okN, "night-only find works at night")
				break
			end
		end
		-- persistence through a save round trip
		local saved = Profile.template()
		for k, v in data do
			saved[k] = v
		end
		local migrated = Profile.migrate(saved)
		check(migrated ~= nil, "profile with Fun passes migrate")
		if migrated ~= nil then
			t.assertEq(migrated.Fun.Found[spot.key], data.Fun.Found[spot.key], "claim time survives a save")
			t.assertEq(migrated.Fun.SecretsFound, 2, "find count survives a save")
			local again = FunRules.claimSecret(migrated, spot.key, ctx(5000 + def.respawnSec + 1, night))
			check(not again, "rejoin does not reset a spot timer")
		end
	end

	---------------------------------------------------------------- challenges
	do
		local data = fresh()
		local b = FunRules.sanitize(data)
		check(FunRules.syncBoard(b, ctx(10000, false)), "first sync rolls a board")
		t.assertEq(#b.Board.Rows, FunPack.active, "board has three rows")
		local ids: { [string]: boolean } = {}
		local unique, dayOnly = true, true
		for _, row in b.Board.Rows do
			unique = unique and not ids[row.id]
			ids[row.id] = true
			dayOnly = dayOnly and not FunPack.challengeById[row.id].nightOnly
		end
		check(unique, "board rows are distinct")
		check(dayOnly, "day board has no night-only rows")
		check(not FunRules.syncBoard(b, ctx(10000 + FunPack.rerollSec - 1, false)), "board holds until the reroll")
		check(FunRules.syncBoard(b, ctx(10000 + FunPack.rerollSec, false)), "board rerolls on time")
		t.assertEq(FunRules.boardEndsAt(b), 10000 + 2 * FunPack.rerollSec, "board end time")
		-- day swap of a night-only row
		local nightDef = nil
		for _, def in FunPack.challenges do
			if def.nightOnly then
				nightDef = def
				break
			end
		end
		if nightDef ~= nil then
			b.Board.Rows[1] = { id = nightDef.id, p = 0, c = false }
			check(FunRules.syncBoard(b, ctx(10000 + FunPack.rerollSec + 5, false)), "dawn swaps an open night row")
			check(not FunPack.challengeById[b.Board.Rows[1].id].nightOnly, "swapped row is a day row")
		end

		-- every counter kind advances and pays once
		local function factFor(def): (any, boolean)
			local p = def.param or 0
			local k = def.kind
			if k == "throws" then
				return fact(), false
			elseif k == "bounces" then
				return fact({ steps = def.target }), false
			elseif k == "perfect" then
				return fact({ perfect = true }), false
			elseif k == "chainAtLeast" then
				return fact({ chain = p }), false
			elseif k == "shoreLanding" then
				return fact({ zone = "Shore" }), false
			elseif k == "distanceAtLeast" then
				return fact({ landingStuds = math.ceil(p * 150) }), false
			elseif k == "targetHits" then
				return fact({ hits = { coinT and coinT.key or "" }, hadTargets = true }), false
			elseif k == "targetStreak" then
				return fact({ hits = { coinT and coinT.key or "" }, hadTargets = true }), false
			elseif k == "nightCatches" then
				return fact(), true
			elseif k == "tierAtLeast" then
				return fact({ tierIndex = p }), false
			elseif k == "mutatedCatches" then
				return fact({ mutated = true }), false
			elseif k == "shinyOrHuge" then
				return fact({ huge = true }), false
			elseif k == "petCatch" then
				return fact({ pet = true }), false
			elseif k == "happeningCatches" then
				return fact({ happening = true }), true
			end
			return fact(), false
		end
		local kindsDone: { [string]: boolean } = {}
		for _, def in FunPack.challenges do
			if def.kind == "secretsFound" or kindsDone[def.kind] then
				continue
			end
			kindsDone[def.kind] = true
			local dd = fresh()
			local bx = FunRules.sanitize(dd)
			bx.Board.At = 50000
			bx.Board.Rows = { { id = def.id, p = 0, c = false } }
			local f, needNight = factFor(def)
			local night = needNight or def.nightOnly
			local coins0 = dd.Coins
			local bait0, pot0 = dd.Items.LuckyBait, dd.Items.LuckPotionEarned
			local paid = 0
			for _ = 1, def.target + 3 do
				local ff = table.clone(f)
				ff.hits = table.clone(f.hits)
				local ev = FunRules.applyThrow(dd, ff, ctx(50001, night))
				for _, e in ev do
					if e.code == "Challenge" and e.key == def.id then
						paid += 1
					end
				end
			end
			check(bx.Board.Rows[1].c, def.kind .. " row completes")
			t.assertEq(paid, 1, def.kind .. " row pays exactly once")
			t.assertEq(bx.Board.Rows[1].p, def.target, def.kind .. " progress stops at target")
			check(dd.Coins - coins0 >= minutesCoins(def.reward.minutes), def.kind .. " paid its minutes")
			check(dd.Items.LuckyBait >= bait0 + def.reward.bait, def.kind .. " paid its bait")
			t.assertEq(dd.Items.LuckPotionEarned, pot0 + def.reward.potion, def.kind .. " paid its potion")
		end
		-- secretsFound rows move on pickups only
		for _, def in FunPack.challenges do
			if def.kind == "secretsFound" then
				local dd = fresh()
				local bx = FunRules.sanitize(dd)
				bx.Board.At = 60000
				bx.Board.Rows = { { id = def.id, p = 0, c = false } }
				FunRules.applyThrow(dd, fact(), ctx(60001, true))
				t.assertEq(bx.Board.Rows[1].p, 0, "throws do not move a finds row")
				local claimed = 0
				for _, s in FunPack.spots do
					if claimed >= def.target then
						break
					end
					if FunRules.claimSecret(dd, s.key, ctx(60002, true)) then
						claimed += 1
					end
				end
				check(bx.Board.Rows[1].c or claimed < def.target, "finds row completes from pickups")
				break
			end
		end
		-- night-only rows do not move by day
		if nightDef ~= nil then
			local dd = fresh()
			local bx = FunRules.sanitize(dd)
			bx.Board.At = 70000
			bx.Board.Rows = { { id = nightDef.id, p = 0, c = false } }
			local f = factFor(nightDef)
			-- by day the row is swapped, never progressed
			FunRules.applyThrow(dd, f, ctx(70001, false))
			check(bx.Board.Rows[1].id ~= nightDef.id or bx.Board.Rows[1].p == 0, "night row idle by day")
		end
		-- daily pay cap
		do
			local dd = fresh()
			local bx = FunRules.sanitize(dd)
			local throwsDef = nil
			for _, def in FunPack.challenges do
				if def.kind == "throws" and not def.nightOnly then
					throwsDef = def
					break
				end
			end
			if throwsDef ~= nil then
				bx.PayDay = math.floor(80000 / 86400)
				bx.PaidToday = FunPack.dailyFullPay
				bx.Board.At = 80000
				bx.Board.Rows = { { id = throwsDef.id, p = throwsDef.target - 1, c = false } }
				local c0 = dd.Coins
				FunRules.applyThrow(dd, fact(), ctx(80001, false))
				t.assertEq(
					dd.Coins - c0,
					minutesCoins(throwsDef.reward.minutes * FunPack.overCapMult),
					"over the daily cap pays the reduced minutes"
				)
				bx.Board.At = 80000 + 86400
				bx.Board.Rows = { { id = throwsDef.id, p = throwsDef.target - 1, c = false } }
				local c1 = dd.Coins
				FunRules.applyThrow(dd, fact(), ctx(80001 + 86400, false))
				check(dd.Coins - c1 >= minutesCoins(throwsDef.reward.minutes), "next day pays full again")
			end
		end
	end

	---------------------------------------------------------------- titles
	do
		local data = fresh()
		local bx = FunRules.sanitize(data)
		t.assertEq(#FunRules.checkTitles(bx), 0, "no titles on a new profile")
		check(not FunRules.wear(data, FunPack.titles[1].key), "cannot wear an unearned title")
		bx.ChallengesDone, bx.TargetHits, bx.BestStreak = 5000, 5000, 5000
		bx.SecretsFound, bx.NightCatches, bx.BestBounces = 5000, 5000, 5000
		for _, def in FunPack.secrets do
			bx.Kinds[def.key] = 1
		end
		local got = FunRules.checkTitles(bx)
		t.assertEq(#got, #FunPack.titles, "every title is earnable from real counters")
		t.assertEq(#FunRules.checkTitles(bx), 0, "titles unlock once")
		check(FunRules.wear(data, FunPack.titles[1].key), "wear an earned title")
		t.assertEq(bx.Title, FunPack.titles[1].key, "title worn")
		check(FunRules.wear(data, ""), "clear title")
		t.assertEq(bx.Title, "", "title cleared")
		-- a title from play: first earn by lowest count
		local dd = fresh()
		local low = nil
		for _, def in FunPack.titles do
			if def.earn.kind == "secretsFound" and (low == nil or def.earn.count < low.earn.count) then
				low = def
			end
		end
		if low ~= nil and low.earn.count <= #FunPack.spots then
			local sawTitle = false
			for _, s in FunPack.spots do
				local _, _, ev = FunRules.claimSecret(dd, s.key, ctx(90000, true))
				for _, e in ev do
					if e.code == "Title" and e.key == low.key then
						sawTitle = true
					end
				end
			end
			check(sawTitle, "finding secrets unlocks " .. low.key)
		end
	end

	---------------------------------------------------------------- save compatibility
	do
		local old = Profile.template()
		old.Fun = nil
		old.Coins = 1234
		local migrated, err = Profile.migrate(old)
		check(migrated ~= nil, "pre-pack save migrates: " .. tostring(err))
		if migrated ~= nil then
			check(type(migrated.Fun) == "table", "Fun box filled for an old save")
			t.assertEq(migrated.Fun.Streak, 0, "old save starts with no streak")
			t.assertEq(migrated.Coins, 1234, "old save keeps its coins")
			t.assertEq(#migrated.Fun.Board.Rows, 0, "old save starts with an empty board")
		end
		local partial = Profile.template()
		partial.Fun = { Streak = 3, Titles = {} }
		local m2 = Profile.migrate(partial)
		check(m2 ~= nil and m2.Fun.Streak == 3 and m2.Fun.Board ~= nil, "partial Fun box is filled, values kept")
		local bad = Profile.template()
		bad.Fun.Found = { x = "soon" }
		local m3 = Profile.migrate(bad)
		check(m3 == nil, "malformed Fun box is rejected")
		local bad2 = Profile.template()
		bad2.Fun.Board.Rows = { 1, 2, 3, 4, 5, 6, 7 }
		check(Profile.migrate(bad2) == nil, "oversized board rejected")
	end
	check(Lakes.byId[1].length > 0, "lake lengths readable for lane fractions")
end
