--!strict

-- Two music slots crossfade. Beds ride the Music group. Asset id 0 stays silent.
-- Steady loops share a cap of 5 (6 while traveling). One-shots and the reveal duck do not.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(ReplicatedStorage.Shared.Config.Audio)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local AudioPlan = require(script.Parent.Parent.Util.AudioPlan)
local ZoneLook = require(script.Parent.Parent.Util.ZoneLook)

local SoundController = {}

local groups: { [string]: SoundGroup } = {}
local slots: { Sound } = {}
local slotCue: { string } = { "", "" }
local slotBase: { number } = { 0, 0 }
local activeSlot = 1
local ducks: { [string]: boolean } = {}
local tweens: { [Sound]: Tween } = {}
local bed: Sound? = nil
local wash: Sound? = nil
local spot: Sound? = nil
local stems: { Sound } = {}
local harmony: Sound? = nil
local bedCue = ""
local washOn = false
local spotToken = 0
local spotLake = 0
local stemsLockedUntil = 0
local lastChain = 0
local tideWas = false
local travelUntil = 0

local VOICES = 4

type SteadyRow = {
	sound: Sound,
	gain: number,
	seconds: number,
	priority: number,
}

local steady: { [string]: SteadyRow } = {}
local applied: { [string]: number } = {}
local voiceMemory: { [string]: AudioPlan.VoiceHold } = {}
local voicePool: { [string]: { Sound } } = {}
local liveShots: { Sound } = {}
local voiceNext: { [string]: number } = {}

local function groupFor(cue: string): SoundGroup?
	return groups[AudioPlan.group(cue)]
end

local function duckList(): { string }
	local names: { string } = {}
	for name, on in ducks do
		if on then
			table.insert(names, name)
		end
	end
	return names
end

local function fade(sound: Sound, volume: number, seconds: number)
	local existing = tweens[sound]
	if existing ~= nil then
		existing:Cancel()
		tweens[sound] = nil
	end
	local goal = math.clamp(volume, 0, 1)
	if seconds <= 0 then
		sound.Volume = goal
		return
	end
	local tween = TweenService:Create(
		sound,
		TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ Volume = goal }
	)
	tweens[sound] = tween
	tween:Play()
end

local function musicTrim(): number
	return AudioPlan.trim(AudioPlan.musicDb(), Audio.mix.music)
end

local function ducked(base: number): number
	return AudioPlan.finalGain(base, 1, AudioPlan.duckGain(duckList()))
end

local function traveling(): boolean
	return slotBase[1] > 0 and slotBase[2] > 0
end

local function steadyPriority(cue: string): number
	local value = Audio.priority[cue]
	if value == nil or value ~= value then
		return 0
	end
	return value
end

local function layerGain(cue: string, gain: number): number
	if gain ~= gain or gain <= 0 or AudioPlan.asset(cue) == 0 then
		return 0
	end
	return gain
end

local function setSteady(id: string, sound: Sound, gain: number, seconds: number, priority: number)
	steady[id] = {
		sound = sound,
		gain = gain,
		seconds = seconds,
		priority = priority,
	}
end

-- Fades steady loops to the planner's set. A capped voice fades out over voiceMuteSec.
local function commitSteady()
	local wanted: { AudioPlan.VoiceAsk } = {}
	for id, row in steady do
		if row.gain > 0 then
			table.insert(wanted, { id = id, priority = row.priority })
		end
	end
	local previous = voiceMemory
	local audible, nextMemory = AudioPlan.planVoices(wanted, previous, os.clock(), AudioPlan.voiceCap(traveling()))
	voiceMemory = nextMemory
	for id, row in steady do
		local open = audible[id] == true
		local target = if open then row.gain else 0
		local before = applied[id]
		if before ~= nil and math.abs(before - target) < 1e-4 then
			continue
		end
		if before == nil and target <= 0.001 and row.sound.Volume <= 0.001 then
			applied[id] = 0
			continue
		end
		local seconds = row.seconds
		local prior = previous[id]
		local capped = row.gain > 0 and not open
		local restored = row.gain > 0 and open and prior ~= nil and not prior.on
		if capped or restored then
			seconds = AudioPlan.voiceMuteSec()
		end
		applied[id] = target
		fade(row.sound, target, seconds)
	end
end

local function applySlots(seconds: number)
	for index, sound in slots do
		setSteady(`music{index}`, sound, ducked(slotBase[index]), seconds, steadyPriority("music"))
	end
	commitSteady()
end

local function ensureLoop(name: string): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.Looped = true
	sound.Volume = 0
	local group = groups[Audio.groups.music]
	if group ~= nil then
		sound.SoundGroup = group
	end
	sound.Parent = SoundService
	return sound
end

local function playId(sound: Sound, cue: string, looped: boolean)
	local asset = AudioPlan.asset(cue)
	sound.Looped = looped
	if asset == 0 then
		sound.SoundId = ""
		sound:Stop()
		return false
	end
	sound.SoundId = `rbxassetid://{asset}`
	if not sound.IsPlaying then
		sound:Play()
	end
	return true
end

local function oneShotVolume(cue: string): number
	if cue == "ting" or cue == "tingFifth" then
		return AudioPlan.trim(-2, Audio.mix.ui)
	end
	if AudioPlan.group(cue) == Audio.groups.ui then
		return AudioPlan.trim(-5, Audio.mix.ui)
	end
	return AudioPlan.trim(0, Audio.mix.sfx)
end

local function takeVoice(cue: string, rate: number)
	local asset = AudioPlan.asset(cue)
	if asset == 0 then
		return
	end
	local list = voicePool[cue]
	if list == nil then
		list = {}
		voicePool[cue] = list
		voiceNext[cue] = 1
	end
	local index = voiceNext[cue] or 1
	local sound = list[index]
	if sound == nil then
		sound = Instance.new("Sound")
		sound.Name = cue
		sound.SoundId = `rbxassetid://{asset}`
		sound.Looped = false
		local group = groupFor(cue)
		if group ~= nil then
			sound.SoundGroup = group
		end
		sound.Parent = SoundService
		list[index] = sound
	end
	voiceNext[cue] = (index % VOICES) + 1
	sound.Volume = oneShotVolume(cue)
	sound.PlaybackSpeed = rate
	sound.TimePosition = 0
	sound:Play()
end

local function alignStems()
	local music = slots[activeSlot]
	if music == nil then
		return
	end
	for _, stem in stems do
		if stem.Volume <= 0.001 and music.IsPlaying then
			stem.TimePosition = music.TimePosition
		end
	end
end

local function applyStems(chain: number)
	local want = AudioPlan.stemCount(chain)
	if os.clock() < stemsLockedUntil or os.clock() < travelUntil then
		want = 0
	end
	local trim = musicTrim()
	local gain = AudioPlan.duckGain(duckList())
	for index, stem in stems do
		local cue = if index == 1 then "stemDrum" else "stemOffbeat"
		local base = if index <= want then AudioPlan.finalGain(trim, AudioPlan.db(AudioPlan.stemDb(index)), gain) else 0
		base = layerGain(cue, base)
		if base > 0 then
			playId(stem, cue, true)
			if stem.Volume <= 0.001 then
				alignStems()
			end
		end
		local seconds = if base > stem.Volume then AudioPlan.stemInSec() else AudioPlan.stemOutSec()
		setSteady(cue, stem, base, seconds, steadyPriority(cue))
	end
	commitSteady()
end

local function scheduleSpot(lakeId: number)
	spotToken += 1
	local token = spotToken
	spotLake = lakeId
	local waitSec = AudioPlan.spotDelay(lakeId, math.random())
	if waitSec <= 0 then
		return
	end
	task.delay(waitSec, function()
		if token ~= spotToken then
			return
		end
		local cue = AudioPlan.spotCue(lakeId)
		local sound = spot
		if cue ~= "" and sound ~= nil and not traveling() then
			if cue == "spotOwl" then
				sound.RollOffMode = Enum.RollOffMode.Inverse
				sound.RollOffMinDistance = 14
				sound.RollOffMaxDistance = 55
			end
			sound.Volume = AudioPlan.trim(-26, Audio.mix.music)
			playId(sound, cue, false)
		end
		if token == spotToken then
			scheduleSpot(lakeId)
		end
	end)
end

local function applyBed(lakeId: number, weatherId: number)
	local cue = AudioPlan.bedCue(lakeId)
	local sound = bed
	local rain = wash
	if sound == nil or rain == nil then
		return
	end
	local db = AudioPlan.bedDb(lakeId) + AudioPlan.weatherDb(weatherId)
	local trim = layerGain(cue, AudioPlan.trim(db, Audio.mix.music))
	if cue ~= bedCue then
		bedCue = cue
		playId(sound, cue, true)
	end
	setSteady("bed", sound, trim, AudioPlan.weatherSec(), steadyPriority(cue))
	local useWash = AudioPlan.rainWash(weatherId)
	local washGain = if useWash then layerGain("washRain", AudioPlan.trim(-26, Audio.mix.music)) else 0
	if useWash ~= washOn then
		washOn = useWash
		if washGain > 0 then
			playId(rain, "washRain", true)
		end
	elseif washGain > 0 and not rain.IsPlaying then
		playId(rain, "washRain", true)
	end
	setSteady("washRain", rain, washGain, AudioPlan.weatherSec(), steadyPriority("washRain"))
	commitSteady()
	if lakeId ~= spotLake then
		scheduleSpot(lakeId)
	end
	local spotName = if lakeId == 2 then "SpotOwl" elseif lakeId == 1 then "SpotBird" else ""
	local parent: Instance? = nil
	if spotName ~= "" then
		local map = Workspace:FindFirstChild("Map")
		local host = if map ~= nil then map:FindFirstChild(spotName, true) else nil
		local attachment = if host ~= nil then host:FindFirstChild("Spot") else nil
		if attachment ~= nil and attachment:IsA("Attachment") then
			parent = attachment
		end
	end
	SoundController.bindSpot(parent)
end

-- Parents the owl or bird spot. A nil parent keeps it 2D under SoundService.
function SoundController.bindSpot(parent: Instance?)
	local sound = spot
	if sound == nil then
		return
	end
	sound.Parent = if parent ~= nil then parent else SoundService
end

local function crossfade(cue: string, blood: boolean)
	if slotCue[activeSlot] == cue then
		return
	end
	local incoming = AudioPlan.otherSlot(activeSlot)
	local previous = slots[activeSlot]
	local nextSound = slots[incoming]
	if nextSound == nil or previous == nil then
		return
	end
	local asset = AudioPlan.asset(cue)
	local trim = if asset > 0 then musicTrim() else 0
	local wasPlaying = slotBase[activeSlot] > 0 and trim > 0
	local seconds = AudioPlan.crossfadeSec(blood or cue == "musicBlood")
	slotCue[incoming] = cue
	slotBase[incoming] = trim
	slotBase[activeSlot] = 0
	activeSlot = incoming
	if wasPlaying then
		travelUntil = os.clock() + seconds
	end
	if blood or cue == "musicBlood" or slotCue[AudioPlan.otherSlot(incoming)] == "musicBlood" then
		stemsLockedUntil = os.clock() + AudioPlan.crossfadeSec(true)
	end
	playId(nextSound, cue, true)
	applySlots(seconds)
	applyStems(0)
	if wasPlaying then
		local sound = spot
		if sound ~= nil then
			sound:Stop()
		end
	end
end

function SoundController.init()
	for _, name in { Audio.groups.music, Audio.groups.sfx, Audio.groups.ui } do
		local existing = SoundService:FindFirstChild(name)
		local group = if existing ~= nil and existing:IsA("SoundGroup") then existing else Instance.new("SoundGroup")
		group.Name = name
		group.Parent = SoundService
		groups[name] = group
	end
	for index = 1, Audio.slots do
		local sound = ensureLoop(`Music{index}`)
		sound.Looped = true
		slots[index] = sound
		slotBase[index] = 0
		slotCue[index] = ""
	end
	bed = ensureLoop("Bed")
	wash = ensureLoop("Wash")
	spot = ensureLoop("Spot")
	local spotSound = spot
	if spotSound ~= nil then
		spotSound.Looped = false
	end
	stems[1] = ensureLoop("StemDrum")
	stems[2] = ensureLoop("StemOffbeat")
	harmony = ensureLoop("Harmony")
end

function SoundController.setVolumes(musicVolume: number, sfx: number, ui: number)
	local musicGroup = groups[Audio.groups.music]
	local sfxGroup = groups[Audio.groups.sfx]
	local uiGroup = groups[Audio.groups.ui]
	if musicGroup ~= nil then
		musicGroup.Volume = AudioPlan.volume(musicVolume)
	end
	if sfxGroup ~= nil then
		sfxGroup.Volume = AudioPlan.volume(sfx)
	end
	if uiGroup ~= nil then
		uiGroup.Volume = AudioPlan.volume(ui)
	end
end

local lastClick = -math.huge
local lastCoin = -math.huge

function SoundController.play(cue: string, rate: number?)
	-- Input and the action handler can both request the same click.
	if cue == "click" then
		if os.clock() - lastClick < 0.09 then
			return
		end
		lastClick = os.clock()
	elseif cue == "coin" or cue == "chaching" then
		if os.clock() - lastCoin < 1 / Audio.coinTicksPerSec then
			return
		end
		lastCoin = os.clock()
	end
	if string.sub(cue, 1, 5) == "music" then
		crossfade(cue, cue == "musicBlood")
		return
	end
	if cue == "plip" or cue == "plink" then
		takeVoice(cue, rate or 1)
		return
	end
	local asset = AudioPlan.asset(cue)
	if asset == 0 then
		return
	end
	local group = groupFor(cue)
	local sound = Instance.new("Sound")
	sound.Name = cue
	sound.SoundId = `rbxassetid://{asset}`
	sound.PlaybackSpeed = rate or 1
	sound.Volume = oneShotVolume(cue)
	sound.Looped = false
	if group ~= nil then
		sound.SoundGroup = group
	end
	sound.Parent = SoundService
	table.insert(liveShots, sound)
	sound.Ended:Connect(function()
		local at = table.find(liveShots, sound)
		if at ~= nil then
			table.remove(liveShots, at)
		end
		sound:Destroy()
	end)
	sound:Play()
end

local goreSounds: { Sound } = {}
local goreCursor = 1

-- Fixed pool sized to the steady voice cap. Asset id 0 stays silent.
function SoundController.gore(cues: { string }, rates: { number })
	if #goreSounds == 0 then
		local cap = AudioPlan.voiceCap(false)
		for index = 1, cap do
			local voice = Instance.new("Sound")
			voice.Name = `Gore{index}`
			voice.Looped = false
			local group = groups[Audio.groups.sfx]
			if group ~= nil then
				voice.SoundGroup = group
			end
			voice.Parent = SoundService
			goreSounds[index] = voice
		end
	end
	local cap = #goreSounds
	local count = math.min(#cues, cap)
	for index = 1, count do
		local asset = AudioPlan.asset(cues[index])
		if asset ~= 0 then
			local voice = goreSounds[goreCursor]
			goreCursor = (goreCursor % cap) + 1
			if voice ~= nil then
				voice.SoundId = `rbxassetid://{asset}`
				voice.PlaybackSpeed = rates[index] or 1
				voice.Volume = oneShotVolume(cues[index])
				voice.TimePosition = 0
				voice:Play()
			end
		end
	end
end

-- Stops one-shots and voice plips. Music loops stay.
function SoundController.stopTransient()
	for _, sound in liveShots do
		sound:Stop()
		sound:Destroy()
	end
	table.clear(liveShots)
	for _, list in voicePool do
		for _, sound in list do
			sound:Stop()
		end
	end
end

function SoundController.cue(name: string, steps: number?)
	local spec = Vfx.cue(name)
	if spec == nil then
		return
	end
	local shift = if steps ~= nil then steps else spec.steps
	SoundController.play(spec.audio, Vfx.semitoneRate(shift))
end

-- Reveal duck. Released by the caller when the card ends or is skipped.
function SoundController.duck(on: boolean)
	SoundController.duckReason("reveal", on)
end

-- One duck at a time wins. Turning one off releases toward the next-strongest, or to full.
function SoundController.duckReason(reason: string, on: boolean)
	local before = AudioPlan.duckGain(duckList())
	ducks[reason] = on
	local after = AudioPlan.duckGain(duckList())
	if math.abs(before - after) < 1e-4 then
		return
	end
	applySlots(AudioPlan.duckSeconds(before, after, reason))
	applyStems(lastChain)
end

function SoundController.bounce(index: number, perfect: boolean, kind: string?)
	if kind == "shore" then
		SoundController.cue("fanfare")
		return
	end
	if kind == "plunk" then
		SoundController.cue("plunk")
		return
	end
	SoundController.cue("plip", Vfx.bounceSteps(index))
	if perfect then
		SoundController.cue("plink", Vfx.bounceSteps(index) + Vfx.plinkSteps)
	end
end

function SoundController.chain(chain: number)
	lastChain = chain
	applyStems(chain)
end

function SoundController.resetChain()
	lastChain = 0
	applyStems(0)
end

-- Lake loop, bed, weather, and the Golden Tide duck. Safe to call on every snapshot.
function SoundController.sync(lakeId: number, eventId: number, weatherId: number, tideEndsAt: number, now: number)
	local blood = eventId == 1
	local cue = AudioPlan.musicCue(lakeId, blood)
	crossfade(cue, blood)
	applyBed(lakeId, weatherId)
	local tide = AudioPlan.tideOn(tideEndsAt, now)
	local pad = harmony
	local harmonyGain = 0
	local harmonySec = 0.75
	if tide and not blood then
		harmonyGain = layerGain("harmonyTide", AudioPlan.trim(-14, Audio.mix.music))
		harmonySec = 0.5
	end
	if pad ~= nil then
		if harmonyGain > 0 then
			playId(pad, "harmonyTide", true)
		end
		setSteady("harmonyTide", pad, harmonyGain, harmonySec, steadyPriority("harmonyTide"))
	end
	if tide ~= tideWas then
		tideWas = tide
		SoundController.duckReason("tide", tide)
		if tide and not blood then
			SoundController.play("swell")
		end
	end
	commitSteady()
end

function SoundController.start() end

-- Zone id for a later ambient bed. Hub or PebblePond (map v4). No sound id yet.
function SoundController.ambientZone(): string
	return ZoneLook.current()
end

return SoundController
