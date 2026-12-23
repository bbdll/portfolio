--!strict

-- Server banners and the RareCatch relay (GDD §7.3). Filter failures are not shown.
-- A server publishes at most one global every 15s. Incoming globals show at most one every 20s.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MessagingService = game:GetService("MessagingService")
local TextService = game:GetService("TextService")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Social = require(ReplicatedStorage.Shared.Config.Social)
local AnnounceRules = require(script.Parent.Parent.AnnounceRules)
local SkipService = require(script.Parent.SkipService)

type Kind = "Rare" | "Global" | "Secret" | "Chain" | "ServerLuck" | "Divine"

type Relay = {
	jobId: string,
	kind: string,
	name: string,
	creatureId: number,
	muts: { number },
	oneInXLog: number,
	value: number,
}

local lastPublish = 0
local lastGlobalShow = 0

local AnnouncementService = {}

local function clipName(name: string): string
	if utf8.len(name) == nil or name == "" then
		return "Player"
	end
	if #name <= 20 then
		return name
	end
	local out = ""
	for _, codepoint in utf8.codes(name) do
		local piece = utf8.char(codepoint)
		if #out + #piece > 20 then
			break
		end
		out ..= piece
	end
	if out == "" then
		return "Player"
	end
	return out
end

local function clipMuts(muts: { number }): { number }
	local out: { number } = {}
	for _, id in muts do
		if id == id and id % 1 == 0 and id >= 0 and id <= 255 then
			table.insert(out, id)
			if #out >= 2 then
				break
			end
		end
	end
	return out
end

local function u16(value: number): number
	if value ~= value or value < 0 then
		return 0
	end
	local whole = math.floor(value)
	if whole > 65535 then
		return 65535
	end
	return whole
end

local function asKind(kind: string): Kind?
	if kind == "Rare" or kind == "Global" or kind == "Secret" or kind == "Chain" or kind == "ServerLuck" then
		return kind
	end
	return nil
end

local function filterName(player: Player): string?
	local raw = player.DisplayName
	if raw == "" then
		raw = player.Name
	end
	local clipped = clipName(raw)
	local ok, filtered = pcall(function()
		local result = TextService:FilterStringAsync(clipped, player.UserId)
		return result:GetNonChatStringForBroadcastAsync()
	end)
	if not ok or type(filtered) ~= "string" then
		return nil
	end
	local safe = clipName(filtered)
	if safe == "Player" and filtered == "" then
		return nil
	end
	if utf8.len(safe) == nil or #safe < 1 or #safe > 20 then
		return nil
	end
	return safe
end

local function show(kind: Kind, name: string, creatureId: number, muts: { number }, oneInXLog: number, value: number)
	Net.Announce.FireAll({
		kind = kind,
		name = name,
		creatureId = u16(creatureId),
		muts = clipMuts(muts),
		oneInXLog = u16(oneInXLog),
		value = u16(value),
	})
end

local function publish(kind: Kind, name: string, creatureId: number, muts: { number }, oneInXLog: number, value: number)
	local now = os.clock()
	if not AnnounceRules.allow(now, lastPublish, Social.announce.publishIntervalSec) then
		return
	end
	local payload: Relay = {
		jobId = game.JobId,
		kind = kind,
		name = name,
		creatureId = u16(creatureId),
		muts = clipMuts(muts),
		oneInXLog = u16(oneInXLog),
		value = u16(value),
	}
	local ok = pcall(function()
		MessagingService:PublishAsync(Social.announce.topic, payload)
	end)
	if ok then
		lastPublish = now
	end
end

local function showCatch(kind: Kind, name: string, note: SkipService.ThrowNote)
	show(kind, name, note.creatureId, note.muts, note.oneInXLog, 0)
	if AnnounceRules.publishesGlobal(kind) then
		publish(kind, name, note.creatureId, note.muts, note.oneInXLog, 0)
	end
end

-- Product banner. The name is filtered; a filter failure sends nothing.
-- `seconds` is the remaining Server Luck time, carried in the announce value.
function AnnouncementService.serverLuck(player: Player, seconds: number)
	local name = filterName(player)
	if name == nil then
		return
	end
	local left = seconds
	if left ~= left or left < 0 or left == math.huge then
		left = 0
	end
	left = math.floor(left)
	if left > 65535 then
		left = 65535
	end
	show("ServerLuck", name, 0, {}, 0, left)
end

-- Divine pet banner for this server. creatureId carries the pet id; value 1 marks the collection reward.
function AnnouncementService.divine(player: Player, petId: number, unlock: boolean)
	local name = filterName(player)
	if name == nil then
		return
	end
	show("Divine", name, petId, {}, 0, if unlock then 1 else 0)
end

function AnnouncementService.init() end

function AnnouncementService.start()
	SkipService.onThrow(function(player: Player, note: SkipService.ThrowNote)
		task.spawn(function()
			local name = filterName(player)
			if name == nil then
				return
			end
			local caught = AnnounceRules.kindFromLog(note.tier, note.oneInXLog)
			if caught ~= nil then
				local kind = asKind(caught)
				if kind ~= nil then
					showCatch(kind, name, note)
				end
			end
			if AnnounceRules.chainRecord(note.previousChain, note.chain) then
				show("Chain", name, 0, {}, 0, note.chain)
			end
		end)
	end)

	task.spawn(function()
		local ok, err = pcall(function()
			MessagingService:SubscribeAsync(Social.announce.topic, function(message)
				local data = message.Data
				if type(data) ~= "table" then
					return
				end
				local relay = data :: Relay
				if relay.jobId == game.JobId then
					return
				end
				local now = os.clock()
				if not AnnounceRules.allow(now, lastGlobalShow, Social.announce.showIntervalSec) then
					return
				end
				if type(relay.kind) ~= "string" or type(relay.name) ~= "string" then
					return
				end
				local kind = asKind(relay.kind)
				if kind == nil or not AnnounceRules.publishesGlobal(kind) then
					return
				end
				local name = clipName(relay.name)
				if #name < 1 or #name > 20 then
					return
				end
				local muts = if type(relay.muts) == "table" then relay.muts else {}
				lastGlobalShow = now
				show(kind, name, relay.creatureId or 0, muts, relay.oneInXLog or 0, relay.value or 0)
			end)
		end)
		if not ok then
			warn(`RareCatch subscribe failed: {err}`)
		end
	end)
end

return AnnouncementService
