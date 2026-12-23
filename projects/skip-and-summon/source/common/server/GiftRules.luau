--!strict

-- One-way gifts. Three steps: reserve, deliver under the recipient's NextUid, finalize (GDD §7.2, §14.5).
-- The sender uid is never the recipient's key. A Pebble-only player cannot receive a Glacier-origin creature.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Aquarium = require(ReplicatedStorage.Shared.Config.Aquarium)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Social = require(ReplicatedStorage.Shared.Config.Social)
local GiftGate = require(ReplicatedStorage.Shared.Util.GiftGate)
local TimeUtil = require(ReplicatedStorage.Shared.Util.TimeUtil)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData
type Creature = ProfileSchema.CreatureRecord
type OutboxRow = { id: string, uid: number, to: number, state: string, expiresAt: number? }

export type OfferCheck = {
	sameServer: boolean,
	friends: boolean,
	senderAge: number,
	receiverAge: number,
	senderPlay: number,
	receiverPlay: number,
	senderTrade: boolean,
	receiverTrade: boolean,
}

local UID_MAX = 4294967295
local NAME_MAX = 20

local GiftRules = {}

local function finiteDays(value: number, minimum: number): boolean
	return value == value and value ~= math.huge and value >= minimum
end

-- Account age, playtime, friends, same server, and trade policy. Fail closed on a bad number.
function GiftRules.allowed(check: OfferCheck): boolean
	if check.sameServer ~= true or check.friends ~= true then
		return false
	end
	if check.senderTrade ~= true or check.receiverTrade ~= true then
		return false
	end
	if not finiteDays(check.senderAge, Social.gift.senderAccountAgeDays) then
		return false
	end
	if not finiteDays(check.receiverAge, Social.gift.receiverAccountAgeDays) then
		return false
	end
	if not finiteDays(check.senderPlay, Social.gift.playtimeSec) then
		return false
	end
	if not finiteDays(check.receiverPlay, Social.gift.playtimeSec) then
		return false
	end
	return true
end

local function transferOk(id: string): boolean
	if type(id) ~= "string" or utf8.len(id) == nil then
		return false
	end
	return #id >= 16 and #id <= 64
end

local function roll(data: Profile, now: number)
	local day = TimeUtil.dayId(now)
	if data.Social.GiftDay ~= day then
		data.Social.GiftDay = day
		data.Social.GiftsSent = 0
		data.Social.GiftsReceived = 0
	end
end

local function placed(data: Profile): { [number]: boolean }
	local set: { [number]: boolean } = {}
	for _, uid in data.Aquarium.Placed do
		if uid > 0 then
			set[uid] = true
		end
	end
	return set
end

local function unplacedCount(data: Profile): number
	local busy = placed(data)
	local count = 0
	for key in data.Creatures do
		local uid = tonumber(key)
		if uid ~= nil and busy[uid] ~= true then
			count += 1
		end
	end
	return count
end

local function findRow(data: Profile, transferId: string): OutboxRow?
	for _, row in data.Social.Outbox do
		if row.id == transferId then
			return row
		end
	end
	return nil
end

local function findReserved(data: Profile, transferId: string): (string?, Creature?)
	for key, rec in data.Creatures do
		if rec.reserve == transferId then
			return key, rec
		end
	end
	return nil, nil
end

local function mythicPlus(creatureId: number): boolean
	local def = Creatures.byId[creatureId]
	if def == nil then
		return true
	end
	local rarity = Rarities.byTier[def.tier]
	local mythic = Rarities.byTier.Mythic
	if rarity == nil or mythic == nil then
		return true
	end
	return rarity.index >= mythic.index
end

local function regiftBlocked(rec: Creature, now: number): boolean
	if rec.g ~= true then
		return false
	end
	if rec.gAt == nil then
		return true
	end
	return now < rec.gAt + Social.gift.regiftSec
end

local function pendingSends(data: Profile): number
	local count = 0
	for _, row in data.Social.Outbox do
		if row.state == "Reserved" then
			count += 1
		end
	end
	return count
end

local function makeRoom(data: Profile): boolean
	if #data.Social.Outbox < Social.gift.outboxCap then
		return true
	end
	local kept: { OutboxRow } = {}
	for _, row in data.Social.Outbox do
		if row.state == "Reserved" then
			table.insert(kept, row)
		end
	end
	if #kept >= Social.gift.outboxCap then
		return false
	end
	data.Social.Outbox = kept
	return true
end

local function copyMuts(source: { number }): { number }
	local copy: { number } = {}
	local count = #source
	if count > 2 then
		count = 2
	end
	for index = 1, count do
		copy[index] = source[index]
	end
	return copy
end

local function clipName(name: string): string
	if utf8.len(name) == nil then
		return "Player"
	end
	if #name <= NAME_MAX and #name >= 1 then
		return name
	end
	local limit = NAME_MAX
	while limit > 0 and utf8.len(string.sub(name, 1, limit)) == nil do
		limit -= 1
	end
	if limit < 1 then
		return "Player"
	end
	return string.sub(name, 1, limit)
end

local function allocate(data: Profile): number?
	local start = data.NextUid
	if start < 1 or start > UID_MAX or start % 1 ~= 0 then
		start = 1
	end
	local uid = start
	for _ = 1, 200 do
		if data.Creatures[tostring(uid)] == nil then
			local nextUid = uid + 1
			if nextUid > UID_MAX then
				nextUid = 1
			end
			data.NextUid = nextUid
			return uid
		end
		uid += 1
		if uid > UID_MAX then
			uid = 1
		end
		if uid == start then
			return nil
		end
	end
	return nil
end

local function inboxCount(inbox: { [string]: number }): number
	local count = 0
	for _ in inbox do
		count += 1
	end
	return count
end

-- Stamps the creature and appends an Outbox row. `expiresAt` is now plus the gift window.
-- A second call with the same id does not add another row.
function GiftRules.reserve(sender: Profile, transferId: string, uid: number, toUserId: number, now: number): boolean
	if not transferOk(transferId) or now ~= now or now < 0 or now == math.huge then
		return false
	end
	if uid ~= uid or uid < 1 or uid > UID_MAX or uid % 1 ~= 0 then
		return false
	end
	if toUserId ~= toUserId or toUserId <= 0 or toUserId == math.huge then
		return false
	end
	roll(sender, now)
	local existing = findRow(sender, transferId)
	local key = tostring(uid)
	local rec = sender.Creatures[key]
	if existing ~= nil and existing.state == "Reserved" and rec ~= nil and rec.reserve == transferId then
		return true
	end
	if rec == nil or rec.reserve ~= nil or Creatures.byId[rec.id] == nil then
		return false
	end
	if rec.ob == true or rec.l == true or placed(sender)[uid] == true or regiftBlocked(rec, now) then
		return false
	end
	if sender.Social.GiftsSent + pendingSends(sender) >= Social.gift.sendPerDay then
		return false
	end
	if not makeRoom(sender) then
		return false
	end
	rec.reserve = transferId
	local row: OutboxRow = {
		id = transferId,
		uid = uid,
		to = toUserId,
		state = "Reserved",
		expiresAt = now + Social.gift.expireSec,
	}
	table.insert(sender.Social.Outbox, row)
	return true
end

-- Inserts under the recipient's NextUid. The same transfer id returns the uid already delivered.
function GiftRules.deliver(
	sender: Profile,
	recipient: Profile,
	transferId: string,
	now: number,
	byName: string,
	bigBucket: boolean
): number?
	if not transferOk(transferId) or now ~= now or now < 0 or now == math.huge then
		return nil
	end
	local already = recipient.Social.Inbox[transferId]
	if already ~= nil then
		return already
	end
	roll(sender, now)
	roll(recipient, now)
	local row = findRow(sender, transferId)
	local key, rec = findReserved(sender, transferId)
	if row == nil or row.state ~= "Reserved" or key == nil or rec == nil or Creatures.byId[rec.id] == nil then
		return nil
	end
	local senderUid = tonumber(key)
	if senderUid == nil or placed(sender)[senderUid] == true or rec.ob == true or rec.l == true then
		return nil
	end
	if regiftBlocked(rec, now) then
		return nil
	end
	if recipient.Lakes.Unlocked[tostring(rec.lake)] ~= true then
		return nil
	end
	if mythicPlus(rec.id) and not GiftGate.bothMythicEligible(sender.FirstJoin, recipient.FirstJoin, now) then
		return nil
	end
	local cap = if bigBucket then Aquarium.bigBucket else Aquarium.bucket
	if unplacedCount(recipient) >= cap then
		return nil
	end
	if recipient.Social.GiftsReceived >= Social.gift.receivePerDay then
		return nil
	end
	if inboxCount(recipient.Social.Inbox) >= Social.gift.inboxCap then
		return nil
	end
	local uid = allocate(recipient)
	if uid == nil then
		return nil
	end
	local stored: Creature = {
		id = rec.id,
		m = copyMuts(rec.m),
		s = rec.s,
		h = rec.h,
		t = rec.t,
		lake = rec.lake,
		ob = false,
		g = true,
		gAt = now,
		by = clipName(byName),
		l = false,
	}
	recipient.Creatures[tostring(uid)] = stored
	recipient.Social.Inbox[transferId] = uid
	recipient.Social.GiftsReceived += 1
	return uid
end

-- Removes the reserved creature and counts the send. A second call keeps the count.
function GiftRules.finalize(sender: Profile, transferId: string, now: number): boolean
	if not transferOk(transferId) or now ~= now or now < 0 then
		return false
	end
	local row = findRow(sender, transferId)
	if row == nil then
		return false
	end
	if row.state == "Finalized" then
		return true
	end
	if row.state ~= "Reserved" then
		return false
	end
	roll(sender, now)
	local key = findReserved(sender, transferId)
	if key ~= nil then
		sender.Creatures[key] = nil
	end
	row.state = "Finalized"
	sender.Social.GiftsSent += 1
	return true
end

-- Expiry. Releases when `now` has reached `expiresAt` and the recipient inbox does not hold the id.
-- Pass `inInbox` false when the recipient is offline. A live timer or a delivered gift is left alone.
function GiftRules.expire(sender: Profile, transferId: string, now: number, inInbox: boolean): boolean
	if not transferOk(transferId) or now ~= now or now < 0 or now == math.huge then
		return false
	end
	local row = findRow(sender, transferId)
	if row == nil or row.state ~= "Reserved" then
		return false
	end
	local due = row.expiresAt
	if type(due) ~= "number" or due ~= due or due == math.huge then
		due = 0
	end
	if now < due or inInbox == true then
		return false
	end
	return GiftRules.release(sender, transferId)
end

-- Decline or expiry. A finalized transfer is left alone.
function GiftRules.release(sender: Profile, transferId: string): boolean
	if not transferOk(transferId) then
		return false
	end
	local row = findRow(sender, transferId)
	if row == nil then
		return false
	end
	if row.state == "Finalized" then
		return false
	end
	if row.state == "Released" then
		return true
	end
	local key, rec = findReserved(sender, transferId)
	if key ~= nil and rec ~= nil then
		rec.reserve = nil
	end
	row.state = "Released"
	return true
end

return GiftRules
