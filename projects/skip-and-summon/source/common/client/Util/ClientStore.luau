--!strict

-- Client projection. Pure: callers pass the previous state and a snapshot or delta table.

local SettingsDefaults = {
	music = 60,
	sfx = 80,
	ui = 70,
	shake = 60,
	flashes = 0,
	numbers = 1,
	clipCam = 1,
	autoPlace = 0,
	skipSpeed = 1,
	autoSell = 1,
	autoSkip = 0,
	showStones = 1,
	announcements = 1,
	spooky = 0,
}

export type CreatureRow = {
	uid: number,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	lake: number,
	reserved: boolean,
	locked: boolean,
	slot: number,
}

export type QuestRow = {
	id: string,
	progress: number,
	claimed: boolean,
	goal: number?,
}

export type TankRow = {
	plot: number,
	slots: { { creatureId: number, muts: { number }, shiny: boolean, huge: boolean } },
	decor: { number },
	shells: number,
	incomePerSec: number,
}

export type ThrowNote = {
	luck: number,
	skips: number,
	perfects: number,
	chain: number,
	zone: string,
	lake: number,
	surging: number,
	weather: number,
}

export type State = {
	ready: boolean,
	restricted: boolean,
	coins: number,
	earnedCoins: number,
	incomePerSec: number,
	slots: number,
	filter: number,
	nightLight: number,
	stone: number,
	launcher: number,
	lake: number,
	streak: number,
	items: { [string]: number },
	moon: { shards: number, earned: number, owned: { number } },
	throwsDone: number,
	onboardingStep: number,
	pendingOffline: number,
	welcomeOffline: number,
	ownedStones: { number },
	ownedLaunchers: { number },
	daily: { QuestRow },
	weekly: { QuestRow },
	inventory: { CreatureRow },
	index: { [number]: number },
	unlocked: { [number]: boolean },
	plots: { TankRow },
	weather: number,
	weatherEndsAt: number,
	surging: { number },
	surgingEndsAt: number,
	tide: number,
	tideEndsAt: number,
	event: number,
	eventEndsAt: number,
	resolvedTideMult: number,
	baitSec: number,
	potionSec: number,
	superSec: number,
	earnedPotionSec: number,
	paidPotionSec: number,
	earnedSuperSec: number,
	paidSuperSec: number,
	friendMult: number,
	groupMult: number,
	serverMult: number,
	serverLuckEndsAt: number,
	music: number,
	sfx: number,
	uiVolume: number,
	shake: number,
	flashes: number,
	numbers: number,
	clipCam: number,
	autoPlace: number,
	skipSpeed: number,
	autoSell: number,
	autoSkip: number,
	showStones: number,
	announcements: number,
	spooky: number,
	autoSkipPass: boolean,
	turboPass: boolean,
	extraSlotsPass: boolean,
	doubleOfflinePass: boolean,
	doubleCoinsPass: boolean,
	bigBucketPass: boolean,
	oneTime: { [string]: boolean },
	plotId: number,
	bucketCap: number,
	throw: ThrowNote?,
	shellsGiven: { [number]: boolean },
	shellsToday: number,
}

local ClientStore = {}

local function ownedList(value: { number }?): { number }
	if value == nil then
		return {}
	end
	return table.clone(value)
end

function ClientStore.empty(): State
	return {
		ready = false,
		restricted = true,
		coins = 0,
		earnedCoins = 0,
		incomePerSec = 0,
		slots = 6,
		filter = 0,
		nightLight = 0,
		stone = 1,
		launcher = 1,
		lake = 1,
		streak = 0,
		items = {},
		moon = { shards = 0, earned = 0, owned = {} },
		throwsDone = 0,
		onboardingStep = 0,
		pendingOffline = 0,
		welcomeOffline = 0,
		ownedStones = { 1 },
		ownedLaunchers = { 1 },
		daily = {},
		weekly = {},
		inventory = {},
		index = {},
		unlocked = { [1] = true },
		plots = {},
		weather = 0,
		weatherEndsAt = 0,
		surging = {},
		surgingEndsAt = 0,
		tide = 0,
		tideEndsAt = 0,
		event = 0,
		eventEndsAt = 0,
		resolvedTideMult = 0,
		baitSec = 0,
		potionSec = 0,
		superSec = 0,
		earnedPotionSec = 0,
		paidPotionSec = 0,
		earnedSuperSec = 0,
		paidSuperSec = 0,
		friendMult = 1,
		groupMult = 1,
		serverMult = 1,
		serverLuckEndsAt = 0,
		music = SettingsDefaults.music,
		sfx = SettingsDefaults.sfx,
		uiVolume = SettingsDefaults.ui,
		shake = SettingsDefaults.shake,
		flashes = SettingsDefaults.flashes,
		numbers = SettingsDefaults.numbers,
		clipCam = SettingsDefaults.clipCam,
		autoPlace = SettingsDefaults.autoPlace,
		skipSpeed = SettingsDefaults.skipSpeed,
		autoSell = SettingsDefaults.autoSell,
		autoSkip = SettingsDefaults.autoSkip,
		showStones = SettingsDefaults.showStones,
		announcements = SettingsDefaults.announcements,
		spooky = SettingsDefaults.spooky,
		autoSkipPass = false,
		turboPass = false,
		extraSlotsPass = false,
		doubleOfflinePass = false,
		doubleCoinsPass = false,
		bigBucketPass = false,
		oneTime = {},
		plotId = 0,
		bucketCap = 50,
		throw = nil,
		shellsGiven = {},
		shellsToday = 0,
	}
end

local function copy(state: State): State
	local next = table.clone(state)
	next.ownedStones = table.clone(state.ownedStones)
	next.ownedLaunchers = table.clone(state.ownedLaunchers)
	next.daily = table.clone(state.daily)
	next.weekly = table.clone(state.weekly)
	next.inventory = table.clone(state.inventory)
	next.plots = table.clone(state.plots)
	next.surging = table.clone(state.surging)
	next.index = table.clone(state.index)
	next.unlocked = table.clone(state.unlocked)
	next.shellsGiven = table.clone(state.shellsGiven)
	next.oneTime = table.clone(if state.oneTime ~= nil then state.oneTime else {})
	return next
end

local function has(list: { number }, id: number): boolean
	for _, owned in list do
		if owned == id then
			return true
		end
	end
	return false
end

function ClientStore.ownsStone(state: State, id: number): boolean
	return has(state.ownedStones, id)
end

function ClientStore.ownsLauncher(state: State, id: number): boolean
	return has(state.ownedLaunchers, id)
end

local function pick(value: number?, fallback: number): number
	if value == nil then
		return fallback
	end
	return value
end

-- Eligible potion seconds. Restricted policy pauses the paid timer and keeps the earned one.
local function shownSec(restricted: boolean, earned: number, paid: number): number
	if restricted then
		return earned
	end
	return math.max(earned, paid)
end

local function indexMap(rows: { { creatureId: number, count: number } }): { [number]: number }
	local index: { [number]: number } = {}
	for _, row in rows do
		index[row.creatureId] = row.count
	end
	return index
end

local function unlockMap(ids: { number }): { [number]: boolean }
	local unlocked: { [number]: boolean } = {}
	for _, id in ids do
		unlocked[id] = true
	end
	return unlocked
end

-- Applies a Snapshot payload. Omitted settings stay as last set, and 0 is a real value.
-- any: the Zap snapshot is a generated table; this reducer reads only the fields it copies.
function ClientStore.applySnapshot(state: State, snap: any): State
	local next = copy(state)
	local data = snap.data
	next.ready = true
	next.coins = snap.coins or 0
	next.earnedCoins = snap.earnedCoins or 0
	next.incomePerSec = snap.incomePerSec or 0
	if data ~= nil then
		next.slots = data.slots or next.slots
		next.filter = data.filter or 0
		next.nightLight = data.nightLight or 0
		next.stone = data.stone or 1
		next.launcher = data.launcher or 1
		next.lake = data.lake or 1
		next.streak = data.streak or 0
		next.items = data.items or {}
		next.moon = data.moon or next.moon
		next.throwsDone = data.throwsDone or 0
		next.onboardingStep = if data.onboardingStep == nil then next.onboardingStep else data.onboardingStep
		next.autoSkip = data.autoSkip or 0
		next.skipSpeed = data.skipSpeed or 0
		next.autoSell = data.autoSell or 0
		next.showStones = if data.showStones == nil then 1 else data.showStones
		next.announcements = if data.announcements == nil then 1 else data.announcements
		next.pendingOffline = data.pendingOffline or 0
		next.ownedStones = ownedList(data.ownedStones)
		next.ownedLaunchers = ownedList(data.ownedLaunchers)
		next.daily = if data.quests ~= nil and data.quests.daily ~= nil then data.quests.daily else {}
		next.weekly = if data.quests ~= nil and data.quests.weekly ~= nil then data.quests.weekly else {}
	end
	next.inventory = if snap.inventory == nil then {} else snap.inventory
	next.index = if snap.index == nil then {} else indexMap(snap.index)
	next.unlocked = if snap.unlockedLakes == nil then {} else unlockMap(snap.unlockedLakes)
	next.plots = if snap.plots == nil then {} else snap.plots
	local world = snap.world
	if world ~= nil then
		next.weather = pick(world.weather, 0)
		next.weatherEndsAt = pick(world.weatherEndsAt, 0)
		next.surging = if world.surging == nil then {} else world.surging
		next.surgingEndsAt = pick(world.surgingEndsAt, 0)
		next.tide = pick(world.tide, 0)
		next.tideEndsAt = pick(world.tideEndsAt, 0)
		next.event = pick(world.event, 0)
		next.eventEndsAt = pick(world.eventEndsAt, 0)
		next.resolvedTideMult = pick(world.resolvedTideMult, 0)
	end
	local boosts = snap.boosts
	if boosts ~= nil then
		next.baitSec = pick(boosts.earnedBaitSec, 0)
		next.earnedPotionSec = pick(boosts.earnedPotionSec, 0)
		next.paidPotionSec = pick(boosts.paidPotionSec, 0)
		next.earnedSuperSec = pick(boosts.earnedSuperSec, 0)
		next.paidSuperSec = pick(boosts.paidSuperSec, 0)
		next.potionSec = shownSec(next.restricted, next.earnedPotionSec, next.paidPotionSec)
		next.superSec = shownSec(next.restricted, next.earnedSuperSec, next.paidSuperSec)
		next.friendMult = pick(boosts.friendMult, 1)
		next.groupMult = pick(boosts.groupMult, next.groupMult)
		next.serverMult = pick(boosts.serverLuckMult, 1)
		next.serverLuckEndsAt = pick(boosts.serverLuckEndsAt, next.serverLuckEndsAt)
	end
	if snap.clipCam ~= nil then
		next.clipCam = snap.clipCam
	end
	if snap.flashes ~= nil then
		next.flashes = snap.flashes
	end
	if snap.shake ~= nil then
		next.shake = snap.shake
	end
	if snap.numbers ~= nil then
		next.numbers = snap.numbers
	end
	if snap.music ~= nil then
		next.music = snap.music
	end
	if snap.sfx ~= nil then
		next.sfx = snap.sfx
	end
	if snap.ui ~= nil then
		next.uiVolume = snap.ui
	end
	if snap.autoPlace ~= nil then
		next.autoPlace = snap.autoPlace
	end
	if snap.spooky ~= nil then
		next.spooky = snap.spooky
	end
	next.autoSkipPass = snap.autoSkipPass == true
	next.turboPass = snap.turboPass == true
	next.extraSlotsPass = snap.extraSlotsPass == true
	next.doubleOfflinePass = snap.doubleOfflinePass == true
	next.doubleCoinsPass = snap.doubleCoinsPass == true
	next.bigBucketPass = snap.bigBucketPass == true
	next.plotId = snap.plotId or 0
	next.bucketCap = snap.bucketCap or next.bucketCap
	local oneTime: { [string]: boolean } = {}
	if snap.oneTimeStarter == true then
		oneTime.StarterPack = true
	end
	if snap.oneTimeRestricted == true then
		oneTime.RestrictedStarter = true
	end
	next.oneTime = oneTime
	return next
end

-- any: Zap StateDelta. Only the fields present on the wire are copied.
function ClientStore.applyDelta(state: State, delta: any): State
	local next = copy(state)
	next.items = delta.items or next.items
	next.moon = delta.moon or next.moon
	next.filter = delta.filter or next.filter
	next.nightLight = delta.nightLight or next.nightLight
	next.streak = delta.streak or next.streak
	if delta.coins ~= nil then
		next.coins = delta.coins
		next.earnedCoins = delta.earnedCoins or next.earnedCoins
	end
	if delta.incomePerSec ~= nil then
		next.incomePerSec = delta.incomePerSec
	end
	if delta.slots ~= nil then
		next.slots = delta.slots
	end
	if delta.welcomeOffline ~= nil then
		next.welcomeOffline = delta.welcomeOffline
		next.pendingOffline = delta.welcomeOffline
	end
	if delta.gear ~= nil then
		if delta.gear.stone ~= nil then
			next.stone = delta.gear.stone
		end
		if delta.gear.launcher ~= nil then
			next.launcher = delta.gear.launcher
		end
	end
	if delta.quests ~= nil then
		if delta.quests.daily ~= nil then
			next.daily = delta.quests.daily
		end
		if delta.quests.weekly ~= nil then
			next.weekly = delta.quests.weekly
		end
	end
	if delta.lake ~= nil then
		next.lake = delta.lake
	end
	if delta.unlockedLakes ~= nil then
		next.unlocked = unlockMap(delta.unlockedLakes)
	end
	if delta.throwsDone ~= nil then
		next.throwsDone = delta.throwsDone
	end
	if delta.inventory ~= nil then
		next.inventory = delta.inventory
	end
	if delta.index ~= nil then
		next.index = indexMap(delta.index)
	end
	if delta.shellPlot ~= nil and next.shellsGiven[delta.shellPlot] ~= true then
		next.shellsGiven[delta.shellPlot] = true
		next.shellsToday += 1
	end
	return next
end

-- Copies one world broadcast. 0 is clear weather, an empty tide, or no event.
-- any: Zap WorldState. Nil fields stay as they were; a present 0 replaces the previous value.
function ClientStore.applyWorld(state: State, world: any): State
	local next = copy(state)
	next.weather = pick(world.weather, next.weather)
	next.weatherEndsAt = pick(world.weatherEndsAt, next.weatherEndsAt)
	if world.surging ~= nil then
		next.surging = world.surging
	end
	next.surgingEndsAt = pick(world.surgingEndsAt, next.surgingEndsAt)
	next.tide = pick(world.tide, next.tide)
	next.tideEndsAt = pick(world.tideEndsAt, next.tideEndsAt)
	next.event = pick(world.event, next.event)
	next.eventEndsAt = pick(world.eventEndsAt, next.eventEndsAt)
	next.resolvedTideMult = pick(world.resolvedTideMult, next.resolvedTideMult)
	return next
end

-- Replaces one plot's public tank. Shells of 0 still replace the previous count.
-- any: Zap TankSnapshot.
function ClientStore.applyTank(state: State, tank: any): State
	local next = copy(state)
	local reported = tank.incomePerSec
	if type(reported) ~= "number" or reported ~= reported or reported < 0 or reported == math.huge then
		reported = 0
	end
	local row: TankRow = {
		plot = tank.plot,
		slots = if tank.slots == nil then {} else tank.slots,
		decor = if tank.decor == nil then {} else tank.decor,
		shells = pick(tank.shells, 0),
		incomePerSec = reported,
	}
	local plots = table.clone(state.plots)
	local found = false
	for index, plot in plots do
		if plot.plot == row.plot then
			plots[index] = row
			found = true
			break
		end
	end
	if not found then
		table.insert(plots, row)
	end
	next.plots = plots
	return next
end

-- Drops one plot's public tank. Callers clear that plot's models and income badge.
function ClientStore.dropPlot(state: State, plot: number): State
	if type(plot) ~= "number" or plot ~= plot or plot % 1 ~= 0 or plot < 1 then
		return state
	end
	local next = copy(state)
	local plots: { TankRow } = {}
	for _, row in state.plots do
		if row.plot ~= plot then
			table.insert(plots, row)
		end
	end
	next.plots = plots
	return next
end

-- Plot indexes in 1..total that have no tank row. Those badges and models should clear.
function ClientStore.absentPlots(state: State, total: number): { number }
	local live: { [number]: boolean } = {}
	for _, row in state.plots do
		live[row.plot] = true
	end
	local missing: { number } = {}
	local count = total
	if count ~= count or count < 1 then
		return missing
	end
	if count > 8 then
		count = 8
	end
	count = math.floor(count)
	for plot = 1, count do
		if live[plot] ~= true then
			table.insert(missing, plot)
		end
	end
	return missing
end

function ClientStore.applySetting(state: State, key: string, value: number): State
	local next = copy(state)
	if key == "Music" then
		next.music = value
	elseif key == "SFX" then
		next.sfx = value
	elseif key == "UI" then
		next.uiVolume = value
	elseif key == "Shake" then
		next.shake = value
	elseif key == "Flashes" then
		next.flashes = value
	elseif key == "Numbers" then
		next.numbers = value
	elseif key == "ClipCam" then
		next.clipCam = value
	elseif key == "AutoPlace" then
		next.autoPlace = value
	elseif key == "SkipSpeed" then
		next.skipSpeed = value
	elseif key == "AutoSell" then
		next.autoSell = value
	elseif key == "AutoSkip" then
		next.autoSkip = value
	elseif key == "ShowStones" then
		next.showStones = value
	elseif key == "Announcements" then
		next.announcements = value
	elseif key == "Spooky" then
		next.spooky = value
	end
	return next
end

function ClientStore.noteThrow(state: State, note: ThrowNote): State
	local next = copy(state)
	next.throw = note
	return next
end

function ClientStore.setRestricted(state: State, restricted: boolean): State
	local next = copy(state)
	next.restricted = restricted
	next.potionSec = shownSec(restricted, next.earnedPotionSec, next.paidPotionSec)
	next.superSec = shownSec(restricted, next.earnedSuperSec, next.paidSuperSec)
	return next
end

local current = ClientStore.empty()
local listeners: { (State) -> () } = {}

function ClientStore.get(): State
	return current
end

function ClientStore.commit(state: State)
	current = state
	for _, listener in listeners do
		listener(state)
	end
end

function ClientStore.subscribe(listener: (State) -> ()): () -> ()
	table.insert(listeners, listener)
	return function()
		local index = table.find(listeners, listener)
		if index ~= nil then
			table.remove(listeners, index)
		end
	end
end

return ClientStore
