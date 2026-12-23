--!strict

-- any: runner harness
return function(t: any)
	local Audio = t.load("common/shared/Config/Audio.luau")
	local AudioPlan = t.load("common/client/Util/AudioPlan.luau")

	local function ask(id: string): { id: string, priority: number }
		return { id = id, priority = Audio.priority[id] }
	end

	local function countOn(audible: { [string]: boolean }): number
		local total = 0
		for _, open in audible do
			if open then
				total += 1
			end
		end
		return total
	end

	t.assertEq(Audio.priority.music > Audio.priority.stemDrum, true, "base music outranks stems")
	t.assertEq(Audio.priority.stemDrum > Audio.priority.stemOffbeat, true, "first stem outranks the offbeat")
	t.assertEq(Audio.priority.stemOffbeat > Audio.priority.bedPebble, true, "stems outrank the bed")
	t.assertEq(Audio.priority.bedPebble > Audio.priority.harmonyTide, true, "bed outranks harmony")
	t.assertEq(Audio.priority.harmonyTide > Audio.priority.washRain, true, "harmony outranks rain wash")
	t.assertEq(Audio.priority.washRain > Audio.priority.spotBird, true, "rain wash outranks a spot")
	t.assertEq(Audio.priority.bedPebble, Audio.priority.bedMistwood, "beds share a priority")
	t.assertEq(Audio.priority.bedPebble, Audio.priority.bedGlacier, "glacier bed matches")
	t.assertEq(Audio.priority.spotBird, Audio.priority.spotOwl, "spots share a priority")
	t.assertEq(Audio.priority.washRain, Audio.priority.washWind, "washes share a priority")
	t.assertEq(Audio.priority.plip, nil, "one-shot plips are outside the steady cap")
	t.assertEq(Audio.priority.reveal, nil, "the reveal duck is not a voice")
	t.assertEq(AudioPlan.voiceMuteSec(), 0.3, "cap mute fades over 0.3 s")
	t.assertEq(AudioPlan.voiceHoldSec(), 1, "cap hold is 1 s")

	local chain = {
		ask("music"),
		ask("stemDrum"),
		ask("stemOffbeat"),
		ask("bedPebble"),
		ask("harmonyTide"),
		ask("washRain"),
	}
	local audible, memory = AudioPlan.planVoices(chain, {}, 0, AudioPlan.voiceCap(false))
	t.assertEq(countOn(audible), 5, "chain 10 + rain + Golden Tide stays at 5")
	t.assertEq(audible.music, true, "base stays")
	t.assertEq(audible.stemDrum, true, "drum stem stays")
	t.assertEq(audible.stemOffbeat, true, "offbeat stem stays")
	t.assertEq(audible.bedPebble, true, "bed stays")
	t.assertEq(audible.harmonyTide, true, "Golden Tide harmony stays")
	t.assertEq(audible.washRain, false, "rain wash is the voice that mutes")

	local again = AudioPlan.planVoices(chain, memory, 0.2, 5)
	t.assertEq(again.washRain, false, "the same mix does not swap the muted voice")
	t.assertEq(again.harmonyTide, true, "harmony is not flipped for wash")

	local crowded = {
		ask("music"),
		ask("stemDrum"),
		ask("stemOffbeat"),
		ask("bedPebble"),
		ask("harmonyTide"),
		ask("washRain"),
		ask("spotBird"),
	}
	local full, fullMemory = AudioPlan.planVoices(crowded, {}, 0, 5)
	t.assertEq(countOn(full), 5, "spot plus rain plus tide still caps at 5")
	t.assertEq(full.spotBird, false, "spot mutes before wash")
	t.assertEq(full.washRain, false, "wash mutes before harmony")
	t.assertEq(full.harmonyTide, true, "harmony is kept over spot and wash")

	local droppedStem = {
		ask("music"),
		ask("stemDrum"),
		ask("bedPebble"),
		ask("harmonyTide"),
		ask("washRain"),
		ask("spotBird"),
	}
	local early = AudioPlan.planVoices(droppedStem, fullMemory, 0.5, 5)
	t.assertEq(early.washRain, false, "wash does not flap back on inside 1 s")
	t.assertEq(early.spotBird, false, "spot does not flap back on inside 1 s")

	local restored, restoredMemory = AudioPlan.planVoices(droppedStem, fullMemory, 1, 5)
	t.assertEq(countOn(restored), 5, "one free slot fills back to 5")
	t.assertEq(restored.washRain, true, "wash restores before the spot")
	t.assertEq(restored.spotBird, false, "spot stays muted until a later slot")

	local bothFree = {
		ask("music"),
		ask("bedPebble"),
		ask("harmonyTide"),
		ask("washRain"),
		ask("spotBird"),
	}
	local spotBack = AudioPlan.planVoices(bothFree, restoredMemory, 2, 5)
	t.assertEq(spotBack.washRain, true, "wash stays once restored")
	t.assertEq(spotBack.spotBird, true, "spot restores after wash")
	t.assertEq(countOn(spotBack), 5, "restore lands on 5")

	local traveling = AudioPlan.planVoices(chain, {}, 0, AudioPlan.voiceCap(true))
	t.assertEq(countOn(traveling), 6, "travel cap keeps base, stems, bed, harmony, and wash")

	local preempt = {
		{ id = "l1", priority = 1 },
		{ id = "l2", priority = 2 },
		{ id = "l3", priority = 3 },
		{ id = "l4", priority = 4 },
		{ id = "l5", priority = 5 },
	}
	local lows, lowMemory = AudioPlan.planVoices(preempt, {}, 0, 5)
	t.assertEq(countOn(lows), 5, "five lows fill the cap")
	local withBase = {
		{ id = "l1", priority = 1 },
		{ id = "l2", priority = 2 },
		{ id = "l3", priority = 3 },
		{ id = "l4", priority = 4 },
		{ id = "l5", priority = 5 },
		{ id = "music", priority = Audio.priority.music },
	}
	local bumped, bumpedMemory = AudioPlan.planVoices(withBase, lowMemory, 0.2, 5)
	t.assertEq(bumped.music, true, "base takes a slot inside the hold")
	t.assertEq(bumped.l1, false, "the lowest voice yields")
	t.assertEq(countOn(bumped), 5, "preempt still caps at 5")
	local held = AudioPlan.planVoices(preempt, bumpedMemory, 0.4, 5)
	t.assertEq(held.l1, false, "the yielded voice does not flap back inside 1 s")
	local yieldedBack = AudioPlan.planVoices(preempt, bumpedMemory, 1.2, 5)
	t.assertEq(yieldedBack.l1, true, "the yielded voice restores once the hold ends")

	local bedVsStem = AudioPlan.planVoices({
		ask("music"),
		ask("stemDrum"),
		ask("bedPebble"),
	}, {}, 0, 2)
	t.assertEq(bedVsStem.music, true, "base survives a cap of 2")
	t.assertEq(bedVsStem.stemDrum, true, "stem survives ahead of the bed")
	t.assertEq(bedVsStem.bedPebble, false, "bed mutes before a stem")
end
