--!strict

-- Pure juice: caps, device tier, D2 reveal timings, splash and chain curves.

-- any: runner harness
return function(t: any)
	local Vfx = t.load("common/shared/Config/Vfx.luau")
	local CameraPlan = t.load("common/client/Util/CameraPlan.luau")
	local AudioPlan = t.load("common/client/Util/AudioPlan.luau")

	t.assertEq(Vfx.liveCap, 150, "live particle cap is 150")
	t.assertEq(Vfx.budget("full").particles, 150, "full tier keeps 150")
	t.assertEq(Vfx.budget("low").particles, 72, "low-end tier keeps 72")
	t.assertEq(Vfx.budget("low").lights, 0, "low-end tier has no light")
	t.assertEq(Vfx.budget("full").lights, 1, "full tier allows one light")
	t.assertEq(Vfx.emitterCap, 24, "emitter pool is 24")

	local fullRings = Vfx.ringPlan("full")
	t.assertEq(fullRings.total, 12, "twelve rings")
	t.assertEq(fullRings.reserved, 2, "two rings stay for the final splash")
	t.assertEq(fullRings.bounce, 10, "ten rings are free for bounces")
	local lowRings = Vfx.ringPlan("low")
	t.assertEq(lowRings.total, 6, "low-end rings")
	t.assertEq(lowRings.bounce, 4, "low-end bounce rings")

	t.assertEq(Vfx.qualityTier(0), "full", "automatic quality is full")
	t.assertEq(Vfx.qualityTier(1), "low", "quality level 1 is low")
	t.assertEq(Vfx.qualityTier(5), "low", "quality level 5 is low")
	t.assertEq(Vfx.qualityTier(6), "full", "quality level 6 is full")
	t.assertEq(Vfx.qualityTier(21), "full", "quality level 21 is full")
	t.assertEq(Vfx.qualityTier(0 / 0), "low", "NaN quality fails low")

	local input = {
		{ id = 1, count = 10, priority = Vfx.priority.remote, untilMs = 5000 },
	}
	local granted = Vfx.allocate(input, 0, 5, Vfx.priority.bounce, 150, 2, 1000)
	t.assertEq(input[1].count, 10, "allocator does not mutate the caller")
	t.assertEq(granted.granted, 5, "a small burst fits")
	t.assertEq(granted.live, 15, "live count includes the grant")

	local packed = {
		{ id = 7, count = 150, priority = Vfx.priority.remote, untilMs = 9000 },
	}
	local evict = Vfx.allocate(packed, 0, 8, Vfx.priority.reveal, 150, 8, 2000)
	t.assertEq(evict.granted, 8, "a local reveal evicts remote particles")
	t.assertEq(evict.evicted[1], 7, "the remote slot is the one evicted")
	t.assertEq(evict.live, 150, "eviction keeps the pool at the cap")
	t.assertEq(packed[1].count, 150, "eviction copies slots")

	local same = {
		{ id = 3, count = 150, priority = Vfx.priority.reveal, untilMs = 9000 },
	}
	local blocked = Vfx.allocate(same, 0, 10, Vfx.priority.reveal, 150, 4, 2000)
	t.assertEq(blocked.granted, 0, "equal priority is not evicted")
	t.assertEq(#blocked.evicted, 0, "nothing is evicted")

	local stale = {
		{ id = 9, count = 40, priority = Vfx.priority.bounce, untilMs = 10 },
	}
	local fresh = Vfx.allocate(stale, 10, 4, Vfx.priority.bounce, 150, 10, 80)
	t.assertEq(fresh.live, 4, "expired slots do not count")
	t.assertEq(fresh.granted, 4, "the new burst is the only live one")

	local empty = Vfx.allocate({}, 0, 0 / 0, Vfx.priority.bounce, 150, 1, 10)
	t.assertEq(empty.granted, 0, "a NaN request grants nothing")
	local none = Vfx.allocate({}, 0, 20, Vfx.priority.bounce, 0, 1, 10)
	t.assertEq(none.granted, 0, "a zero cap grants nothing")
	local clipped = Vfx.allocate({}, 0, 200, Vfx.priority.reveal, 150, 1, 10)
	t.assertEq(clipped.granted, 150, "a request larger than the cap is clipped")

	local ledger = {}
	for n = 1, 15 do
		table.insert(ledger, { id = n, count = 10, priority = Vfx.priority.bounce, untilMs = 9000 })
	end
	local replaced = Vfx.allocate(ledger, 0, 150, Vfx.priority.reveal, 150, 100, 2000)
	t.assertEq(replaced.granted, 150, "a full reveal replaces the bounce ledger")
	t.assertEq(replaced.live, 150, "emitted count matches live")
	local marks = {}
	for _, id in replaced.evicted do
		table.insert(marks, { id = id, busy = true })
	end
	local idle = Vfx.evictHosts(marks, replaced.evicted)
	t.assertEq(#idle, 15, "every bounce host was listed")
	for _, host in idle do
		t.assertEq(host.busy, false, "an evicted host is idle")
	end
	t.assertEq(Vfx.sameToken(3, 3), true, "a matching release token still runs")
	t.assertEq(Vfx.sameToken(4, 3), false, "a bumped token no-ops the release")
	t.assertEq(Vfx.isFirstCatch(0), true, "power lock before any throw is the first catch")
	t.assertEq(Vfx.isFirstCatch(1), false, "throwsDone 1 is not the first catch")

	local expect = {
		Common = { 400, 620, 820, 1000, 6, 3, 0.6, 3, 0, 0, 220, 0, false, 0, 0 },
		Uncommon = { 450, 700, 920, 1200, 7, 4, 0.65, 3.8, 0, 0, 260, 1, false, 0, 0 },
		Rare = { 600, 960, 1200, 1800, 8, 5, 0.7, 4.5, 0.3, 200, 330, 2, false, 0, 0 },
		Epic = { 750, 1250, 1500, 2200, 9, 6, 0.75, 5.3, 0.5, 240, 420, 3, false, 0, 0 },
		Legendary = { 950, 1550, 1790, 3500, 10, 7, 0.8, 6, 0.8, 320, 560, 4, false, 0, 0 },
		Mythic = { 1150, 2000, 2250, 4500, 11, 8, 0.9, 7, 1, 380, 680, 5, true, 180, 8 },
		Secret = { 1500, 2520, 2800, 6000, 12, 8, 1, 8, 1.2, 420, 850, 6, true, 220, 7 },
	}
	for tier, row in expect do
		local got = Vfx.reveal(tier)
		t.assertEq(got.riseMs, row[1], tier .. " rise")
		t.assertEq(got.cardMs, row[2], tier .. " card")
		t.assertEq(got.actionsMs, row[3], tier .. " actions")
		t.assertEq(got.endMs, row[4], tier .. " end")
		t.assertEq(got.mist, row[5], tier .. " mist")
		t.assertEq(got.flecks, row[6], tier .. " flecks")
		t.assertNear(got.columnW, row[7], 1e-9, tier .. " column width")
		t.assertNear(got.columnH, row[8], 1e-9, tier .. " column height")
		t.assertNear(got.pushStuds, row[9], 1e-9, tier .. " push")
		t.assertEq(got.pushMs, row[10], tier .. " push duration")
		t.assertEq(got.jingleMs, row[11], tier .. " jingle length")
		t.assertEq(got.steps, row[12], tier .. " semitones")
		t.assertEq(got.shake, row[13], tier .. " shake flag")
		t.assertEq(got.shakeMs, row[14], tier .. " shake length")
		t.assertEq(got.shakeHz, row[15], tier .. " shake rate")
		t.assertNear(Vfx.semitoneRate(got.steps), 2 ^ (got.steps / 12), 1e-9, tier .. " playback rate")
		t.assertEq(Vfx.flashOpacity(tier, true, false), 0, tier .. " reduced flashes hide the flash")
		t.assertEq(Vfx.flashOpacity(tier, false, true), 0, tier .. " reduced motion hides the flash")
		local opacity = Vfx.flashOpacity(tier, false, false)
		t.assertEq(opacity > 0 and Vfx.flashGapSec >= 0.5, true, tier .. " pulse at most twice per second")
		t.assertEq(opacity <= Vfx.flashCap, true, tier .. " flash stays under the cap")
		t.assertEq(opacity <= 0.28, true, tier .. " flash is not a whiteout")
		local beats = Vfx.beats(tier, false)
		t.assertEq(beats[1].atMs, 0, tier .. " splash beat")
		t.assertEq(beats[3].atMs, got.riseMs, tier .. " rise beat")
		t.assertEq(beats[5].atMs, got.cardMs, tier .. " card beat")
		t.assertEq(beats[7].atMs, got.endMs, tier .. " end beat")
		local addon = Vfx.addonMs(tier)
		t.assertEq(addon >= got.riseMs and addon <= got.cardMs, true, tier .. " add-on sits inside the rise")
		local mist, flecks, sparks = Vfx.revealCounts(tier, true, false)
		t.assertEq(mist + flecks + sparks <= 26, true, tier .. " shiny reveal stays within 26")
		t.assertEq(sparks <= 6, true, tier .. " shiny sparks stay at 6")
	end

	t.assertEq(Vfx.endMs("Uncommon", true), 2000, "first uncommon catch holds to 2000")
	t.assertEq(Vfx.endMs("Uncommon", false), 1200, "later uncommon catches end at 1200")
	t.assertEq(Vfx.reveal("Secret").tint, "#4FD1C5", "secret tint")
	t.assertNear(Vfx.reveal("Secret").tintOpacity, 0.08, 1e-9, "secret tint opacity")
	t.assertEq(Vfx.reveal("Secret").tintMs, 2000, "secret tint holds 2 s")
	t.assertEq(Vfx.reveal("Legendary").shake, false, "legendary does not shake")
	t.assertEq(Vfx.reveal("Common").light, false, "common has no light")
	t.assertEq(Vfx.reveal("Legendary").light, true, "legendary can light")
	t.assertNear(Vfx.reveal("Common").outline, 0.65, 1e-9, "common outline")
	t.assertNear(Vfx.reveal("Secret").outline, 0.40, 1e-9, "secret outline")

	local secretMist, secretFlecks, secretSparks = Vfx.revealCounts("Secret", true, false)
	t.assertEq(secretMist + secretFlecks + secretSparks, 26, "secret with shiny is 26 particles")
	local commonMist, commonFlecks, commonSparks = Vfx.revealCounts("Common", true, false)
	t.assertEq(commonMist + commonFlecks + commonSparks, 15, "common with shiny is 15 particles")
	local lowMist = Vfx.revealCounts("Secret", false, true)
	t.assertEq(lowMist, 6, "low-end halves the secret mist")

	t.assertEq(Vfx.flashPulses, 1, "one screen flash per reveal")
	t.assertEq(Vfx.flashMs, 150, "flash window is 150 ms")
	local secret = Vfx.reveal("Secret")
	local secretRate = Vfx.flashPulses / (secret.endMs / 1000)
	t.assertEq(secretRate < 3, true, "secret flash is under 3 Hz")

	local startD, endD, life = Vfx.splashSpan(1, false)
	t.assertNear(startD, 0.7, 1e-9, "first bounce starts at 0.7")
	t.assertNear(endD, 4, 1e-9, "first bounce ends at 4")
	t.assertEq(life, 260, "first bounce ring is 260 ms")
	local perfectStart, perfectEnd, perfectLife = Vfx.splashSpan(1, true)
	t.assertNear(perfectStart, 0.9, 1e-9, "perfect ring starts at 0.9")
	t.assertNear(perfectEnd, 5, 1e-9, "perfect ring ends at 5")
	t.assertEq(perfectLife, 330, "perfect ring is 330 ms")
	t.assertNear(Vfx.bounceMul(1), 1, 1e-9, "bounce 1 is unscaled")
	t.assertNear(Vfx.bounceMul(25), 1.48, 1e-9, "bounce scale caps with the pitch cap")
	local _lateStart, lateEnd = Vfx.splashSpan(25, true)
	t.assertNear(lateEnd, 5 * 1.48, 1e-9, "a long chain widens the perfect ring")
	t.assertNear(Vfx.diameter(0.7, 4, 0, 260, "quadOut"), 0.7, 1e-9, "ring starts at the small diameter")
	t.assertNear(Vfx.diameter(0.7, 4, 260, 260, "quadOut"), 4, 1e-9, "ring finishes at the large diameter")
	t.assertNear(Vfx.rippleDiameter(0), 2, 1e-9, "ripple starts at 2")
	t.assertNear(Vfx.rippleDiameter(460), 7, 1e-9, "ripple ends at 7")
	t.assertNear(Vfx.swirlDiameter(0), 2, 1e-9, "swirl starts at 2")
	t.assertNear(Vfx.swirlDiameter(380), 6, 1e-9, "swirl ends at 6")
	local delay, whiteLife = Vfx.perfectRing(false)
	t.assertEq(delay, 35, "white ring waits 35 ms")
	t.assertEq(delay + whiteLife, 300, "white ring is done by 300 ms")
	local _noDelay, hiddenLife = Vfx.perfectRing(true)
	t.assertEq(hiddenLife, 0, "reduced flashes suppresses the white ring")

	t.assertEq(Vfx.droplets(1, false), 4, "four droplets on the first bounce")
	t.assertEq(Vfx.droplets(1, true), 2, "low-end halves the droplets")
	t.assertEq(Vfx.sparkles(true, false, false), 3, "perfect sparkle")
	t.assertEq(Vfx.sparkles(true, true, false), 0, "reduced flashes drops the sparkle")
	t.assertEq(Vfx.shoreCount(false), 8, "shore spray")
	t.assertEq(Vfx.shoreCount(true), 4, "low-end shore spray")

	t.assertEq(Vfx.zone(0.39), "Near", "0.39 is Near")
	t.assertEq(Vfx.zone(0.40), "Mid", "0.40 is Mid")
	t.assertEq(Vfx.zone(0.70), "Far", "0.70 is Far")
	t.assertEq(Vfx.zone(0.95), "Shore", "0.95 is Shore")
	t.assertEq(Vfx.zoneColor("Mid"), "#3E7BD6", "mid ring is blue")
	t.assertEq(Vfx.zoneColor("Far"), "#F2B33D", "far ring is gold")
	t.assertEq(Vfx.zoneColor("Near"), "#F7F4EE", "near ring is white")

	t.assertNear(Vfx.chainScale(4, false), 1, 1e-9, "chain 4 stays at 1")
	t.assertNear(Vfx.chainScale(5, false), 1.1, 1e-9, "chain 5 grows 10%")
	t.assertNear(Vfx.chainScale(10, false), 1.6, 1e-9, "chain 10 reaches 1.6")
	t.assertNear(Vfx.chainScale(14, false), 1.6, 1e-9, "chain growth caps at 1.6")
	t.assertNear(Vfx.chainScale(3, true), 2, 1e-9, "slow-mo chain is 2×")
	t.assertNear(Vfx.chainShown(4, 70, false), 1.12, 1e-9, "skip counter peaks at 1.12")
	t.assertNear(Vfx.chainShown(4, 0, false), 1, 1e-9, "skip pop starts at 1")
	t.assertNear(Vfx.chainShown(4, 140, false), 1, 1e-9, "skip pop ends at 1")
	t.assertNear(Vfx.chainShown(5, 160, false), 1.1, 1e-9, "chain 5 settles at 1.1")
	t.assertNear(Vfx.chainShown(5, 80, false), 1.075 * 1.08, 1e-9, "chain 5 pulses on the way up")
	t.assertNear(Vfx.chainShown(8, 0, true), 2, 1e-9, "slow-mo skips the grow-in")
	t.assertNear(Vfx.breakScale(1.6, 0), 1.6, 1e-9, "a broken chain starts at the old size")
	t.assertNear(Vfx.breakScale(1.6, 90), 1, 1e-9, "a broken chain returns to 1 in 90 ms")

	local xz, y = Vfx.bounceSquash(45)
	t.assertNear(xz, 1.08, 1e-9, "bounce squash widens to 1.08")
	t.assertNear(y, 0.84, 1e-9, "bounce squash flattens to 0.84")
	local flatX, flatY = Vfx.bounceSquash(95)
	t.assertNear(flatX, 1, 1e-9, "bounce squash recovers X")
	t.assertNear(flatY, 1, 1e-9, "bounce squash recovers Y")
	t.assertNear(Vfx.plunkSquash(0), 0.72, 1e-9, "plunk starts at 0.72")
	t.assertNear(Vfx.plunkSquash(120), 1, 1e-9, "plunk recovers in 120 ms")

	t.assertNear(Vfx.bounceRate(1), 1, 1e-9, "first plip is the root")
	t.assertNear(Vfx.bounceRate(13), 2, 1e-9, "twelve semitones is an octave")
	t.assertNear(Vfx.bounceRate(25), 4, 1e-9, "the pitch cap is two octaves")
	t.assertNear(Vfx.bounceRate(40), Vfx.bounceRate(25), 1e-9, "pitch stays capped past bounce 25")
	t.assertNear(Vfx.bounceRate(13), AudioPlan.bounceRate(13), 1e-9, "plip pitch matches the audio plan")
	t.assertNear(Vfx.plinkRate(1), 2 ^ (4 / 12), 1e-9, "plink sits a major third above the plip")
	t.assertNear(Vfx.duckGain(), 10 ^ (-3 / 20), 1e-12, "music ducks 3 dB")

	t.assertNear(CameraPlan.shakeStuds(60), 0.24, 1e-9, "default shake slider is 0.24 studs")
	t.assertEq(CameraPlan.shakeStuds(0), 0, "slider 0 is still")
	t.assertEq(Vfx.shakeOffset(CameraPlan.shakeStuds(0), 0.05, 0.18, 8), 0, "a still slider does not move")
	t.assertEq(Vfx.shakeOffset(0.24, 0, 0.18, 8), 0, "shake starts at zero")
	t.assertEq(Vfx.shakeOffset(0.24, 0.18, 0.18, 8), 0, "shake ends at the duration")
	local elapsed = 1 / 32
	local decay = (1 - elapsed / 0.18) * (1 - elapsed / 0.18)
	t.assertNear(Vfx.shakeOffset(0.24, elapsed, 0.18, 8), 0.24 * decay, 1e-9, "side shake decays with (1-t)²")
	t.assertEq(Vfx.remoteStuds(0), 0, "a remote ping respects slider 0")
	t.assertNear(Vfx.remoteStuds(100), 0.05, 1e-9, "a remote ping peaks at 0.05 studs")
	t.assertNear(Vfx.remoteStuds(60), 0.03, 1e-9, "a remote ping scales with the slider")
	t.assertEq(Vfx.allowShake(0, false), false, "slider 0 disables shake")
	t.assertEq(Vfx.allowShake(60, true), false, "reduced motion disables shake")
	t.assertEq(Vfx.hitPauseMs, 60, "perfect hit-pause is 60 ms")
	t.assertNear(Vfx.hugeFrame, 1.6, 1e-9, "huge framing pulls back")
	t.assertEq(Vfx.cameraPush(1.2, 0, 1500, 420, 2800, false), 0, "secret push is 0 at the splash")
	t.assertNear(Vfx.cameraPush(1.2, 1920, 1500, 420, 2800, false), 1.2, 1e-6, "secret push peaks at 1.2")
	t.assertEq(Vfx.cameraPush(1.2, 2800, 1500, 420, 2800, false), 0, "secret push is 0 at the actions beat")
	t.assertEq(Vfx.cameraPush(1.2, 1920, 1500, 420, 2800, true), 0, "reduced motion keeps the dolly at 0")
	t.assertEq(Vfx.reveal("Secret").wipeMs, 420, "secret wipe is 420 ms")
	t.assertEq(Vfx.reveal("Common").wipeMs, 0, "other tiers have no wipe")
	t.assertNear(Vfx.swirlYaw(0), 0, 1e-9, "the swirl starts unturned")
	t.assertNear(Vfx.swirlYaw(Vfx.swirlMs), math.pi / 2, 1e-6, "the swirl ends at a quarter turn")
	t.assertEq(AudioPlan.group("horn"), "UI", "horn rides the UI bus")
	t.assertEq(AudioPlan.group("gong"), "UI", "gong rides the UI bus")
	t.assertEq(AudioPlan.group("coin"), "UI", "coin rides the UI bus")
	t.assertEq(AudioPlan.group("claim"), "UI", "claim rides the UI bus")
	t.assertNear(Vfx.columnHeight("Secret", 0), 0, 1e-9, "the column starts at the water")
	t.assertNear(Vfx.columnHeight("Secret", 1020), 8, 1e-9, "the secret column finishes at 8")

	t.assertEq(Vfx.trail(1).lifeMs, 110, "pebble trail is 110 ms")
	t.assertEq(Vfx.trail(1).color, "#8A8175", "pebble trail colour")
	t.assertEq(Vfx.trail(8).color, "#4FD1C5", "aurora trail colour")
	t.assertEq(Vfx.trail(99).color, Vfx.trail(1).color, "unknown stones use the pebble trail")
	t.assertEq(Vfx.mutationColor(2), "#C4A15A", "golden tint")
	t.assertEq(Vfx.mutationColor(6), "#A45DE0", "shadow rim")
	t.assertEq(Vfx.mutationColor(8), "#5B2A86", "purple blood mutation tint")
	t.assertEq(Vfx.hsvHex(0, 1, 1), "#FF0000", "hue 0 is red")
	t.assertEq(Vfx.hsvHex(1 / 3, 1, 1), "#00FF00", "hue 1/3 is green")
	t.assertEq(Vfx.hsvHex(2 / 3, 1, 1), "#0000FF", "hue 2/3 is blue")

	local seen = 0
	for name, cue in Vfx.cues do
		seen += 1
		t.assertEq(cue.assetId, 0, name .. " placeholder id")
		t.assertEq(cue.name, name, name .. " cue key")
		local bus = cue.group == "UI" or cue.group == "SFX" or cue.group == "Music"
		t.assertEq(bus, true, name .. " uses a SoundService group")
	end
	t.assertEq(seen >= 22, true, "the cue list covers the throw and the reveal")
	t.assertEq(Vfx.cue("click").group, "UI", "locks sit on the UI bus")
	t.assertEq(Vfx.cue("coin").group, "UI", "income sits on the UI bus")
	t.assertEq(Vfx.cue("horn").group, "UI", "banners sit on the UI bus")
	t.assertEq(Vfx.cue("gong").group, "UI", "mythic banners sit on the UI bus")
	t.assertEq(Vfx.cue("plip").group, "SFX", "bounces sit on the SFX bus")
	t.assertEq(Vfx.cue("whoosh").group, "SFX", "the throw sits on the SFX bus")
	t.assertEq(Vfx.cue("plunk").audio, "plip", "plunk reuses the plip")
	t.assertEq(Vfx.cue("plunk").steps, -3, "plunk is a duller plip")
	t.assertEq(Vfx.spec("droplets").cap, 32, "droplet live cap")
	t.assertEq(Vfx.spec("sparkle").cap, 12, "sparkle live cap")
	t.assertEq(Vfx.spec("shore").cap, 8, "shore live cap")
	t.assertEq(Vfx.spec("shore").color, "#2FD6C3", "teal shore spray")
	t.assertEq(Vfx.spec("shore").edge, "#B44CFF", "purple shore spray edge")
	t.assertEq(Vfx.spec("mist").cap, 36, "mist live cap")
	t.assertEq(Vfx.spec("flecks").cap, 24, "fleck live cap")
	t.assertEq(Vfx.spec("addon").cap, 20, "add-on live cap")
end
