--!strict

-- Mix, ducks, and crossfades. Asset id 0 stays silent. No third-party audio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(ReplicatedStorage.Shared.Config.Audio)

local AudioPlan = {}

export type VoiceAsk = {
	id: string,
	priority: number,
}

export type VoiceHold = {
	on: boolean,
	at: number,
}

local DUCK_DB: { [string]: number } = {
	reveal = -3,
	slow = -2,
	menu = -2,
	banner = -2,
	tide = -2,
}

local DUCK_ATTACK: { [string]: number } = {
	reveal = 0.060,
	slow = 0.080,
	menu = 0.140,
	banner = 0.060,
	tide = 0.060,
}

local DUCK_RELEASE: { [string]: number } = {
	reveal = 0.220,
	slow = 0.220,
	menu = 0.240,
	banner = 0.220,
	tide = 0.220,
}

-- Slider 0–100 to a SoundGroup gain. NaN and negatives stay silent.
function AudioPlan.volume(slider: number): number
	if slider ~= slider or slider == math.huge or slider < 0 then
		return 0
	end
	return math.clamp(slider, 0, 100) / 100
end

-- +1 semitone per bounce, capped at +24. Index 1 is the first bounce (rate 1).
function AudioPlan.bounceRate(index: number): number
	local n = index
	if n ~= n or n < 1 then
		n = 1
	end
	local steps = math.min(n - 1, Audio.bounceCapSemitone)
	return 2 ^ (steps / 12)
end

-- Licensed id, or 0 when the cue is not uploaded yet.
function AudioPlan.asset(cue: string): number
	local id = Audio.ids[cue]
	if id == nil or id ~= id or id < 0 then
		return 0
	end
	return id
end

-- Search line for a later Roblox-licensed upload. Empty when the cue is unknown.
function AudioPlan.hint(cue: string): string
	return Audio.hints[cue] or ""
end

-- Music, SFX, or UI. Beds and stems ride Music so the music slider mutes them.
function AudioPlan.group(cue: string): string
	if cue == "horn" or cue == "gong" or cue == "coin" or cue == "claim" or cue == "index" or cue == "unlock" then
		return Audio.groups.ui
	end
	local named = Audio.bus[cue]
	if named ~= nil then
		return named
	end
	if string.sub(cue, 1, 5) == "music" then
		return Audio.groups.music
	end
	return Audio.groups.sfx
end

-- Linear gain for a dB offset. 0 dB is a Perfect plink.
function AudioPlan.db(decibels: number): number
	if decibels ~= decibels then
		return 0
	end
	return 10 ^ (decibels / 20)
end

-- Sound.Volume that lands on `targetDb` after the default group gain.
function AudioPlan.trim(targetDb: number, groupGain: number): number
	if groupGain ~= groupGain or groupGain <= 0 then
		return 0
	end
	return AudioPlan.db(targetDb) / groupGain
end

-- trim × layer × duck. Callers tween this on the Sound, not the group slider.
function AudioPlan.finalGain(trim: number, layer: number, duck: number): number
	if trim ~= trim or layer ~= layer or duck ~= duck then
		return 0
	end
	return math.max(0, trim) * math.max(0, layer) * math.max(0, duck)
end

-- Strongest duck wins. An empty list is unity. Ducks never add.
function AudioPlan.duckGain(reasons: { string }): number
	local best = 0
	for _, reason in reasons do
		local db = DUCK_DB[reason]
		if db ~= nil and db < best then
			best = db
		end
	end
	return AudioPlan.db(best)
end

-- Attack when the duck deepens, release when it lets go.
function AudioPlan.duckSeconds(fromGain: number, toGain: number, reason: string): number
	local attack = DUCK_ATTACK[reason]
	local release = DUCK_RELEASE[reason]
	if attack == nil or release == nil then
		return 0.220
	end
	if toGain < fromGain then
		return attack
	end
	return release
end

-- Travel is 1 s. Blood Moon is 0.9 s and is not beat-matched.
function AudioPlan.crossfadeSec(blood: boolean): number
	if blood then
		return 0.900
	end
	return 1
end

-- Sine InOut. 0 and 1 stay put.
function AudioPlan.sine(alpha: number): number
	local t = alpha
	if t ~= t then
		t = 0
	end
	t = math.clamp(t, 0, 1)
	return 0.5 - 0.5 * math.cos(math.pi * t)
end

-- The other of the two music slots. Values outside 1–2 still land on a slot.
function AudioPlan.otherSlot(slot: number): number
	if slot == 1 then
		return 2
	end
	return 1
end

function AudioPlan.musicCue(lakeId: number, blood: boolean): string
	if blood then
		return "musicBlood"
	end
	if lakeId == 2 then
		return "musicMistwood"
	end
	if lakeId == 3 then
		return "musicGlacier"
	end
	return "musicPebble"
end

function AudioPlan.bedCue(lakeId: number): string
	if lakeId == 2 then
		return "bedMistwood"
	end
	if lakeId == 3 then
		return "bedGlacier"
	end
	return "bedPebble"
end

-- Bed level in dBr. Pebble sits in the middle of −21 to −23.
function AudioPlan.bedDb(lakeId: number): number
	if lakeId == 2 then
		return -24
	end
	if lakeId == 3 then
		return -23
	end
	return -22
end

-- Wind lifts the air bed by at most +2 dB. Clear, Fog, and Sunshower stay put.
function AudioPlan.weatherDb(weatherId: number): number
	if weatherId == 2 then
		return 2
	end
	return 0
end

-- Rain may add a wash. Other weathers do not.
function AudioPlan.rainWash(weatherId: number): boolean
	return weatherId == 1
end

function AudioPlan.spotCue(lakeId: number): string
	if lakeId == 2 then
		return "spotOwl"
	end
	if lakeId == 1 then
		return "spotBird"
	end
	return ""
end

-- Seconds until the next one-shot. Glacier has no periodic spot. `unit` is 0–1.
function AudioPlan.spotDelay(lakeId: number, unit: number): number
	if lakeId ~= 1 and lakeId ~= 2 then
		return 0
	end
	local u = unit
	if u ~= u then
		u = 0
	end
	u = math.clamp(u, 0, 1)
	if lakeId == 2 then
		return 18 + (32 - 18) * u
	end
	return 12 + (22 - 12) * u
end

-- 0, 1 at chain 5, 2 at chain 10.
function AudioPlan.stemCount(chain: number): number
	local n = chain
	if n ~= n or n < Audio.chainAt then
		return 0
	end
	if n >= Audio.chainStemAt then
		return 2
	end
	return 1
end

-- Stem 1 is −9 dB against the loop. Stem 2 is −12 dB.
function AudioPlan.stemDb(index: number): number
	if index >= 2 then
		return -12
	end
	return -9
end

function AudioPlan.musicDb(): number
	return -12
end

function AudioPlan.stemInSec(): number
	return 0.250
end

function AudioPlan.stemOutSec(): number
	return 0.200
end

function AudioPlan.weatherSec(): number
	return 1.200
end

-- Steady cap is 5. Travel may use 6.
function AudioPlan.voiceCap(traveling: boolean): number
	if traveling then
		return 6
	end
	return 5
end

-- Cap mute and restore fade. Never a hard cut.
function AudioPlan.voiceMuteSec(): number
	return 0.3
end

-- A steady voice does not reverse on/off again inside this window.
function AudioPlan.voiceHoldSec(): number
	return 1
end

local function finitePriority(value: number): number
	if value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	return value
end

local function finiteNow(now: number): number
	if now ~= now or now == math.huge or now == -math.huge then
		return 0
	end
	return now
end

-- One-shots and the reveal duck are not passed in. Higher priority stays.
-- A voice muted here stays muted for voiceHoldSec so it cannot flap, then restores if a slot is free.
function AudioPlan.planVoices(
	wanted: { VoiceAsk },
	memory: { [string]: VoiceHold },
	now: number,
	cap: number
): ({ [string]: boolean }, { [string]: VoiceHold })
	local clock = finiteNow(now)
	local limit = cap
	if limit ~= limit or limit == math.huge or limit < 0 then
		limit = 0
	end
	limit = math.floor(limit)
	local hold = AudioPlan.voiceHoldSec()

	local ranked: { VoiceAsk } = {}
	local indexOf: { [string]: number } = {}
	for _, voice in wanted do
		local priority = finitePriority(voice.priority)
		local existing = indexOf[voice.id]
		if existing == nil then
			table.insert(ranked, { id = voice.id, priority = priority })
			indexOf[voice.id] = #ranked
		elseif priority > ranked[existing].priority then
			ranked[existing] = { id = voice.id, priority = priority }
		end
	end
	table.sort(ranked, function(a: VoiceAsk, b: VoiceAsk): boolean
		if a.priority ~= b.priority then
			return a.priority > b.priority
		end
		return a.id < b.id
	end)

	local prevOn: { [string]: boolean } = {}
	local prevAt: { [string]: number } = {}
	for id, row in memory do
		prevOn[id] = row.on
		prevAt[id] = row.at
	end

	local function held(id: string): boolean
		local at = prevAt[id]
		if at == nil then
			return false
		end
		local dt = clock - at
		if dt ~= dt then
			return false
		end
		return dt >= 0 and dt < hold
	end

	local audible: { [string]: boolean } = {}
	local count = 0
	for index, voice in ranked do
		local open = index <= limit
		if held(voice.id) and (prevOn[voice.id] == true) ~= open then
			open = prevOn[voice.id] == true
		end
		audible[voice.id] = open
		if open then
			count += 1
		end
	end

	local function lowestOpen(): string?
		local victim: string? = nil
		local victimPriority = math.huge
		local victimId = ""
		for _, voice in ranked do
			if audible[voice.id] then
				local worse = voice.priority < victimPriority
					or (voice.priority == victimPriority and voice.id > victimId)
				if victim == nil or worse then
					victim = voice.id
					victimPriority = voice.priority
					victimId = voice.id
				end
			end
		end
		return victim
	end

	while count > limit do
		local victim = lowestOpen()
		if victim == nil then
			break
		end
		audible[victim] = false
		count -= 1
	end

	for _, voice in ranked do
		if count >= limit then
			break
		end
		if not audible[voice.id] then
			local blocked = held(voice.id) and prevOn[voice.id] ~= true
			if not blocked then
				audible[voice.id] = true
				count += 1
			end
		end
	end

	local nextMemory: { [string]: VoiceHold } = {}
	for _, voice in ranked do
		local open = audible[voice.id] == true
		local at = clock
		local priorAt = prevAt[voice.id]
		if priorAt ~= nil and (prevOn[voice.id] == true) == open then
			at = priorAt
		end
		nextMemory[voice.id] = { on = open, at = at }
	end
	return audible, nextMemory
end

function AudioPlan.tideOn(endsAt: number, now: number): boolean
	if endsAt ~= endsAt or now ~= now then
		return false
	end
	return endsAt > now
end

return AudioPlan
