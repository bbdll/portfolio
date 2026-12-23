--!strict

-- One-way gifts. Reserve, deliver under the recipient's NextUid, then finalize (GDD §7.2, §14.5).
-- The offer arms first. Reserve waits until the 3s hold. Accept rechecks IsFriendsWith.
-- Each step saves. An offline recipient is not in the inbox: expiry and resume release the reserve.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Social = require(ReplicatedStorage.Shared.Config.Social)
local Income = require(ReplicatedStorage.Shared.Util.Income)
local Notices = require(script.Parent.Parent.Config.Notices)
local GiftHold = require(script.Parent.Parent.GiftHold)
local GiftRules = require(script.Parent.Parent.GiftRules)
local ProfileSchema = require(script.Parent.Parent.ProfileSchema)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)
local LoginService = require(script.Parent.LoginService)
local PolicyGate = require(script.Parent.PolicyGate)
local SkipService = require(script.Parent.SkipService)

type Creature = ProfileSchema.CreatureRecord

local U32 = 4294967295
local seq = 0

type Armed = {
	at: number,
	plot: number,
	uid: number,
	to: number,
	serial: number,
}

local busy: { [string]: boolean } = {}
local closed: { [string]: boolean } = {}
local prompted: { [string]: boolean } = {}
local holding: { [Player]: Armed } = {}
local offerSerial = 0

local GiftService = {}

local function reject(player: Player)
	Net.Notice.Fire(player, { code = Notices.Rejected })
end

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
	local copy: { number } = {}
	for _, id in muts do
		if id == id and id % 1 == 0 and id >= 0 and id <= 255 then
			table.insert(copy, id)
			if #copy >= 2 then
				break
			end
		end
	end
	return copy
end

local function oneInXLog(rec: Creature): number
	local one = Income.oneInX({
		id = rec.id,
		m = rec.m,
		s = rec.s,
		h = rec.h,
		lake = rec.lake,
	}, nil)
	if one <= 1 then
		return 0
	end
	local log = math.log(one, 10) * 1000
	if log ~= log or log < 0 or log == math.huge then
		return 0
	end
	return math.clamp(math.floor(log + 0.5), 0, 65535)
end

local function mint(userId: number): string
	seq += 1
	local left = os.time() % 4294967296
	local right = (userId + seq * 131) % 4294967296
	return string.format("%08x%08x", left, right)
end

local function ownerOf(plot: number): Player?
	for _, player in Players:GetPlayers() do
		if SkipService.plotOf(player) == plot then
			return player
		end
	end
	return nil
end

local function creatureOf(player: Player, uid: number): Creature?
	local data = DataService.view(player)
	if data == nil then
		return nil
	end
	return data.Creatures[tostring(uid)]
end

local function findReserved(transferId: string): (Player?, number?)
	for _, candidate in Players:GetPlayers() do
		local data = DataService.view(candidate)
		if data ~= nil then
			for _, row in data.Social.Outbox do
				if row.id == transferId and row.state == "Reserved" then
					return candidate, row.to
				end
			end
		end
	end
	return nil, nil
end

local function playtime(player: Player): number
	local data = DataService.view(player)
	local saved = if data ~= nil then data.PlaytimeSec else 0
	return saved + LoginService.sessionPlay(player)
end

local function friendsWith(from: Player, userId: number): boolean
	local ok, friends = pcall(function()
		return from:IsFriendsWith(userId)
	end)
	return ok == true and friends == true
end

local function offerAllowed(player: Player, recipient: Player): boolean
	PolicyGate.lookup(player)
	PolicyGate.lookup(recipient)
	return GiftRules.allowed({
		sameServer = player.Parent == Players and recipient.Parent == Players,
		friends = friendsWith(player, recipient.UserId),
		senderAge = player.AccountAge,
		receiverAge = recipient.AccountAge,
		senderPlay = playtime(player),
		receiverPlay = playtime(recipient),
		senderTrade = PolicyGate.canTradePaid(player),
		receiverTrade = PolicyGate.canTradePaid(recipient),
	})
end

local function bigBucket(player: Player): boolean
	if not SkipService.hasEntitlements(player) then
		return false
	end
	return SkipService.passes(player).bigBucket
end

local function prompt(sender: Player, recipient: Player, transferId: string, uid: number)
	local rec = creatureOf(sender, uid)
	if rec == nil or sender.Parent ~= Players or recipient.Parent ~= Players then
		return
	end
	local name = clipName(sender.DisplayName)
	Net.GiftIncoming.Fire(recipient, {
		transferId = transferId,
		fromName = name,
		catch = {
			uid = uid,
			creatureId = math.clamp(math.floor(rec.id), 1, 65535),
			muts = clipMuts(rec.m),
			shiny = rec.s == true,
			huge = rec.h == true,
			oneInXLog = oneInXLog(rec),
			autoPlaced = false,
			sold = false,
			turned = false,
		},
	})
	prompted[transferId] = true
end

local function finalize(
	sender: Player,
	transferId: string,
	creatureId: number,
	lake: number,
	one: number,
	receiverId: number
): boolean
	local did = DataService.mutate(sender, function(data)
		local reserved = false
		for _, row in data.Social.Outbox do
			if row.id == transferId and row.state == "Reserved" then
				reserved = true
			end
		end
		if not reserved then
			return false
		end
		return GiftRules.finalize(data, transferId, os.time())
	end)
	if did ~= true then
		return false
	end
	DataService.checkpoint(sender)
	PlayerSync.push(sender)
	warn(`gift {transferId} from {sender.UserId} to {receiverId} creature {creatureId} lake {lake} oneInX {one}`)
	closed[transferId] = true
	return true
end

local function release(sender: Player, transferId: string)
	local did = DataService.mutate(sender, function(data)
		return GiftRules.release(data, transferId)
	end)
	if did == true then
		DataService.checkpoint(sender)
		PlayerSync.push(sender)
		closed[transferId] = true
	end
end

local function inboxHas(recipient: Player, transferId: string): boolean?
	if recipient.Parent ~= Players or not DataService.isReady(recipient) then
		return nil
	end
	local data = DataService.view(recipient)
	if data == nil then
		return nil
	end
	return data.Social.Inbox[transferId] ~= nil
end

local function reservedExpiry(sender: Player, transferId: string): number
	local data = DataService.view(sender)
	if data == nil then
		return 0
	end
	for _, row in data.Social.Outbox do
		if row.id == transferId and row.state == "Reserved" then
			local due = row.expiresAt
			if type(due) == "number" and due == due and due ~= math.huge then
				return due
			end
			return 0
		end
	end
	return 0
end

local function releaseDue(sender: Player, transferId: string, now: number): boolean
	busy[transferId] = true
	local did = DataService.mutate(sender, function(data)
		return GiftRules.expire(data, transferId, now, false)
	end)
	if did == true then
		DataService.checkpoint(sender)
		PlayerSync.push(sender)
		closed[transferId] = true
	end
	busy[transferId] = nil
	return did == true
end

-- "released" the timer passed and the inbox does not hold the id, including an offline recipient.
-- "inbox" the recipient already has the creature. "open" the reserve is still inside the window.
-- "later" the recipient is here but their profile is not readable yet.
local function classify(transferId: string): string
	if closed[transferId] == true then
		return "closed"
	end
	local sender, toUserId = findReserved(transferId)
	if sender == nil or toUserId == nil then
		return "closed"
	end
	local recipient = Players:GetPlayerByUserId(toUserId)
	local inInbox = false
	if recipient ~= nil then
		local has = inboxHas(recipient, transferId)
		if has == nil then
			return "later"
		end
		inInbox = has == true
	end
	local now = os.time()
	if now >= reservedExpiry(sender, transferId) and not inInbox then
		if releaseDue(sender, transferId, now) then
			return "released"
		end
		return "open"
	end
	if inInbox then
		return "inbox"
	end
	return "open"
end

-- Finishes a reserved gift when both players are in this server. Does not release an unknown inbox.
function GiftService.retry(transferId: string)
	if closed[transferId] == true or busy[transferId] == true then
		return
	end
	local sender, toUserId = findReserved(transferId)
	if sender == nil or toUserId == nil then
		return
	end
	local recipient = Players:GetPlayerByUserId(toUserId)
	if recipient == nil then
		return
	end
	local has = inboxHas(recipient, transferId)
	if has == nil then
		return
	end
	if has == true then
		local data = DataService.view(sender)
		local creatureId = 0
		local lake = 0
		local one = 0
		if data ~= nil then
			for _, row in data.Social.Outbox do
				if row.id == transferId then
					local rec = data.Creatures[tostring(row.uid)]
					if rec ~= nil then
						creatureId = rec.id
						lake = rec.lake
						one = Income.oneInX({
							id = rec.id,
							m = rec.m,
							s = rec.s,
							h = rec.h,
							lake = rec.lake,
						}, nil)
					end
				end
			end
		end
		finalize(sender, transferId, creatureId, lake, one, toUserId)
		return
	end
	if prompted[transferId] == true then
		return
	end
	local data = DataService.view(sender)
	if data == nil then
		return
	end
	for _, row in data.Social.Outbox do
		if row.id == transferId and row.state == "Reserved" then
			prompt(sender, recipient, transferId, row.uid)
			task.delay(Social.gift.expireSec, function()
				GiftService.expire(transferId)
			end)
		end
	end
end

local function reschedule(transferId: string, waitFor: number)
	local delaySec = if waitFor > 0 then waitFor else 1
	task.delay(delaySec, function()
		GiftService.expire(transferId)
	end)
end

-- Decline, or the gift window. An offline recipient is released once `expiresAt` has passed.
function GiftService.expire(transferId: string)
	if closed[transferId] == true then
		return
	end
	if busy[transferId] == true then
		reschedule(transferId, 1)
		return
	end
	local kind = classify(transferId)
	if kind == "inbox" then
		GiftService.retry(transferId)
		return
	end
	if kind == "later" then
		reschedule(transferId, 1)
		return
	end
	if kind ~= "open" then
		return
	end
	local sender = findReserved(transferId)
	if sender == nil then
		return
	end
	local waitFor = reservedExpiry(sender, transferId) - os.time()
	if waitFor > 0 then
		reschedule(transferId, waitFor)
	end
end

local function commitOffer(player: Player, recipient: Player, uid: number)
	if player.Parent ~= Players or recipient.Parent ~= Players then
		return
	end
	if not offerAllowed(player, recipient) then
		reject(player)
		return
	end
	local transferId = mint(player.UserId)
	local reserved = DataService.mutate(player, function(data)
		return GiftRules.reserve(data, transferId, uid, recipient.UserId, os.time())
	end)
	if reserved ~= true then
		reject(player)
		return
	end
	DataService.checkpoint(player)
	PlayerSync.push(player)
	prompt(player, recipient, transferId, uid)
	local Metrics = require(script.Parent.Metrics)
	Metrics.funnel(player, "Gift", 2, true)
	task.delay(Social.gift.expireSec, function()
		GiftService.expire(transferId)
	end)
end

local function finishHold(player: Player, serial: number)
	local pending = holding[player]
	if pending == nil or pending.serial ~= serial then
		return
	end
	local now = os.clock()
	if not GiftHold.ready(pending.at, now) then
		local remain = pending.at + Social.gift.holdSec - now
		if remain ~= remain or remain <= 0 then
			holding[player] = nil
			reject(player)
			return
		end
		task.delay(remain, function()
			finishHold(player, serial)
		end)
		return
	end
	holding[player] = nil
	local recipient = Players:GetPlayerByUserId(pending.to)
	if recipient == nil then
		return
	end
	commitOffer(player, recipient, pending.uid)
end

-- Arms the offer. Reserve waits until the hold has elapsed, then saves before the prompt.
function GiftService.offer(player: Player, plot: number, uid: number)
	if plot ~= plot or plot < 1 or plot > 8 or plot % 1 ~= 0 or uid < 1 or uid > U32 or uid % 1 ~= 0 then
		reject(player)
		return
	end
	local recipient = ownerOf(plot)
	if recipient == nil or recipient == player then
		reject(player)
		return
	end
	if not offerAllowed(player, recipient) then
		reject(player)
		return
	end
	local now = os.clock()
	local pending = holding[player]
	if pending ~= nil and pending.plot == plot and pending.uid == uid and pending.to == recipient.UserId then
		if not GiftHold.ready(pending.at, now) then
			reject(player)
			return
		end
		holding[player] = nil
		commitOffer(player, recipient, uid)
		return
	end
	offerSerial += 1
	local serial = offerSerial
	holding[player] = {
		at = now,
		plot = plot,
		uid = uid,
		to = recipient.UserId,
		serial = serial,
	}
	task.delay(Social.gift.holdSec, function()
		finishHold(player, serial)
	end)
end

-- Accept rechecks both trade policies and both friend links. Decline releases the reservation.
function GiftService.respond(player: Player, transferId: string, accept: boolean)
	if busy[transferId] == true or closed[transferId] == true then
		reject(player)
		return
	end
	local sender, toUserId = findReserved(transferId)
	if sender == nil or toUserId == nil or toUserId ~= player.UserId then
		reject(player)
		return
	end
	busy[transferId] = true
	if not accept then
		release(sender, transferId)
		busy[transferId] = nil
		return
	end
	if not GiftHold.mayAccept(friendsWith(sender, player.UserId), friendsWith(player, sender.UserId)) then
		busy[transferId] = nil
		reject(player)
		return
	end
	PolicyGate.lookup(sender)
	PolicyGate.lookup(player)
	if not PolicyGate.canTradePaid(sender) or not PolicyGate.canTradePaid(player) then
		busy[transferId] = nil
		reject(player)
		return
	end
	local creatureId = 0
	local lake = 0
	local one = 0
	local data = DataService.view(sender)
	if data ~= nil then
		for _, row in data.Social.Outbox do
			if row.id == transferId then
				local found = data.Creatures[tostring(row.uid)]
				if found ~= nil then
					creatureId = found.id
					lake = found.lake
					one = Income.oneInX({
						id = found.id,
						m = found.m,
						s = found.s,
						h = found.h,
						lake = found.lake,
					}, nil)
				end
			end
		end
	end
	local byName = clipName(sender.DisplayName)
	local delivered = DataService.mutatePair(sender, player, function(senderData, recipientData)
		return GiftRules.deliver(senderData, recipientData, transferId, os.time(), byName, bigBucket(player))
	end)
	if type(delivered) ~= "number" then
		local recipientData = DataService.view(player)
		if recipientData ~= nil and recipientData.Social.GiftsReceived >= Social.gift.receivePerDay then
			warn(`gift receive cap {transferId} receiver {player.UserId} sender {sender.UserId}`)
		end
		busy[transferId] = nil
		reject(player)
		return
	end
	DataService.checkpoint(sender)
	DataService.checkpoint(player)
	PlayerSync.push(player)
	local Metrics = require(script.Parent.Metrics)
	Metrics.funnel(player, "Gift", 3, true)
	local finished = finalize(sender, transferId, creatureId, lake, one, player.UserId)
	busy[transferId] = nil
	if not finished then
		task.delay(1, function()
			GiftService.retry(transferId)
		end)
	end
end

local function catchUp(transferId: string)
	if busy[transferId] == true or closed[transferId] == true then
		return
	end
	local kind = classify(transferId)
	if kind == "later" then
		reschedule(transferId, 1)
		return
	end
	if kind ~= "inbox" and kind ~= "open" then
		return
	end
	local sender, toUserId = findReserved(transferId)
	local recipient = if toUserId ~= nil then Players:GetPlayerByUserId(toUserId) else nil
	if recipient ~= nil then
		GiftService.retry(transferId)
		return
	end
	if kind == "open" and sender ~= nil then
		local waitFor = reservedExpiry(sender, transferId) - os.time()
		if waitFor > 0 then
			reschedule(transferId, waitFor)
		end
	end
end

local function resume(player: Player)
	local data = DataService.view(player)
	if data ~= nil then
		local own: { string } = {}
		for _, row in data.Social.Outbox do
			if row.state == "Reserved" then
				table.insert(own, row.id)
			end
		end
		for _, transferId in own do
			catchUp(transferId)
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local otherData = DataService.view(other)
			if otherData ~= nil then
				local aimed: { string } = {}
				for _, row in otherData.Social.Outbox do
					if row.state == "Reserved" and row.to == player.UserId then
						table.insert(aimed, row.id)
					end
				end
				for _, transferId in aimed do
					catchUp(transferId)
				end
			end
		end
	end
end

function GiftService.init()
	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("GiftOffer", function(player: Player, value: any)
		GiftService.offer(player, value.plot, value.uid)
	end)
	RemoteIngress.bind("GiftRespond", function(player: Player, value: any)
		GiftService.respond(player, value.transferId, value.accept)
	end)
end

function GiftService.start()
	DataService.onReady(function(player: Player)
		task.defer(function()
			if player.Parent == Players then
				resume(player)
			end
		end)
	end)
	DataService.beforeLeave(function(player: Player)
		holding[player] = nil
		local data = DataService.view(player)
		if data == nil then
			return
		end
		local ids: { string } = {}
		for _, row in data.Social.Outbox do
			if row.state == "Reserved" then
				table.insert(ids, row.id)
			end
		end
		for _, transferId in ids do
			if closed[transferId] == true or busy[transferId] == true then
				continue
			end
			local _, toUserId = findReserved(transferId)
			if toUserId == nil then
				continue
			end
			local recipient = Players:GetPlayerByUserId(toUserId)
			if recipient ~= nil then
				local has = inboxHas(recipient, transferId)
				if has == nil then
					continue
				end
				if has == true then
					GiftService.retry(transferId)
					continue
				end
			end
			release(player, transferId)
		end
	end)
end

return GiftService
