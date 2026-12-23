--!strict

-- PurchaseGranted only when an independent save snapshot contains the id, or the receipt archive does.
-- A marker that exists only on the live profile is a pending save: do not grant again and do not ack.
-- History is an insertion ring (oldest at index 1). Pending ids are never evicted.
-- Before a saved id leaves the ring, its archive record must be proven in SkipSummon_Receipts.
-- Head is the 1-based index of the newest id, or 0 when the ring is empty.
-- Set mirrors the ring for lookup. A legacy `{ [id]: true }` map or `{ Order = ... }` still dedupes.

local MAX_HISTORY = 300
local MAX_ID_LENGTH = 128
local MAX_SAFE_INT = 9007199254740991
local ITEM_CAP = 99

local ReceiptHandler = {
	MaxHistory = MAX_HISTORY,
}

export type Decision = "PurchaseGranted" | "NotProcessedYet"
export type PolicyStatus = "eligible" | "restricted" | "failed"

export type ItemCounts = {
	LuckyBait: number,
	LuckPotionEarned: number,
	LuckPotionPaid: number,
	SuperLuckEarned: number,
	SuperLuckPaid: number,
}

export type CosmeticState = {
	Owned: { [string]: boolean },
	Trail: string,
	Splash: string,
	Theme: string,
}

export type ServerLuckRecord = {
	state: string,
	activatedAt: number,
	endsAt: number,
}

export type GrantDraft = {
	PurchaseId: string,
	Coins: number,
	Items: ItemCounts,
	Cosmetics: CosmeticState,
	OneTime: { [string]: boolean },
	OneTimeComp: { [string]: boolean },
	ServerLuck: { [string]: ServerLuckRecord },
	IncomePerSec: number,
	EventMult: number,
}

export type ProductGrant = (draft: GrantDraft) -> ()

export type ProductHandler = {
	grant: ProductGrant,
	paidRandom: boolean?,
	key: string?,
}

export type ProductEntry = ProductGrant | ProductHandler

export type PurchaseRing = {
	Ring: { string },
	Head: number,
	Set: { [string]: boolean },
}

export type ProfileData = {
	Version: number,
	PaidCoins: number,
	LifetimeCoins: number,
	Coins: number,
	Items: ItemCounts,
	Purchases: PurchaseRing,
	Cosmetics: CosmeticState?,
	OneTime: { [string]: boolean }?,
	OneTimeComp: { [string]: boolean }?,
	ServerLuck: { [string]: ServerLuckRecord }?,
}

export type ProfileLike = {
	Data: ProfileData,
	LastSavedData: ProfileData,
	IsActive: (self: ProfileLike) -> boolean,
	Save: (self: ProfileLike) -> (),
}

export type ReceiptInfo = {
	PurchaseId: string,
	ProductId: number,
	PlayerId: number?,
}

export type ArchiveRecord = {
	userId: number,
	productId: number,
	savedAt: number,
	serverLuck: ServerLuckRecord?,
}

export type ReceiptArchive = {
	lookup: (self: ReceiptArchive, purchaseId: string) -> (ArchiveRecord?, string),
	write: (self: ReceiptArchive, purchaseId: string, record: ArchiveRecord) -> boolean,
	consume: ((self: ReceiptArchive, purchaseId: string, record: ArchiveRecord) -> boolean)?,
}

export type HandlerOptions = {
	ready: boolean?,
	maxHistory: number?,
	onIssue: ((message: string) -> ())?,
	waitForSave: ((profile: ProfileLike, id: string, committed: ProfileData) -> ProfileData?)?,
	archive: ReceiptArchive?,
	policy: ((productId: number) -> PolicyStatus)?,
	incomePerSec: number?,
	-- GDD §14.6. Scales the one-time repeat floor. 1 when omitted or invalid.
	eventMult: number?,
	now: (() -> number)?,
}

local ITEM_KEYS = { "LuckyBait", "LuckPotionEarned", "LuckPotionPaid", "SuperLuckEarned", "SuperLuckPaid" }

local function deepCopy(value: unknown): unknown
	if type(value) ~= "table" then
		return value
	end
	local copy: { [unknown]: unknown } = {}
	for key, child in value :: { [unknown]: unknown } do
		copy[key] = deepCopy(child)
	end
	return copy
end

local function cloneData(data: ProfileData): ProfileData
	return deepCopy(data) :: ProfileData
end

local function isSafeInt(value: unknown): boolean
	if type(value) ~= "number" then
		return false
	end
	return value == value
		and value ~= math.huge
		and value ~= -math.huge
		and value % 1 == 0
		and value >= 0
		and value <= MAX_SAFE_INT
end

local function emptyItems(): ItemCounts
	return {
		LuckyBait = 0,
		LuckPotionEarned = 0,
		LuckPotionPaid = 0,
		SuperLuckEarned = 0,
		SuperLuckPaid = 0,
	}
end

local function copyItems(items: ItemCounts?): ItemCounts
	local source = items or emptyItems()
	return {
		LuckyBait = source.LuckyBait,
		LuckPotionEarned = source.LuckPotionEarned,
		LuckPotionPaid = source.LuckPotionPaid,
		SuperLuckEarned = source.SuperLuckEarned,
		SuperLuckPaid = source.SuperLuckPaid,
	}
end

local function copyCosmetics(cosmetics: CosmeticState?): CosmeticState
	local owned: { [string]: boolean } = {}
	if cosmetics ~= nil and type(cosmetics.Owned) == "table" then
		for key, present in cosmetics.Owned do
			if present == true then
				owned[key] = true
			end
		end
	end
	return {
		Owned = owned,
		Trail = if cosmetics ~= nil and type(cosmetics.Trail) == "string" then cosmetics.Trail else "",
		Splash = if cosmetics ~= nil and type(cosmetics.Splash) == "string" then cosmetics.Splash else "",
		Theme = if cosmetics ~= nil and type(cosmetics.Theme) == "string" then cosmetics.Theme else "",
	}
end

local function copyFlags(source: { [string]: boolean }?): { [string]: boolean }
	local copy: { [string]: boolean } = {}
	if type(source) ~= "table" then
		return copy
	end
	for key, present in source do
		if present == true then
			copy[key] = true
		end
	end
	return copy
end

local function copyServerLuck(source: { [string]: ServerLuckRecord }?): { [string]: ServerLuckRecord }
	local copy: { [string]: ServerLuckRecord } = {}
	if type(source) ~= "table" then
		return copy
	end
	for key, row in source do
		if type(row) == "table" and type(row.state) == "string" then
			copy[key] = {
				state = row.state,
				activatedAt = if type(row.activatedAt) == "number" then row.activatedAt else 0,
				endsAt = if type(row.endsAt) == "number" then row.endsAt else 0,
			}
		end
	end
	return copy
end

local function validDraft(draft: GrantDraft): boolean
	if not isSafeInt(draft.Coins) then
		return false
	end
	if type(draft.Items) ~= "table" then
		return false
	end
	for _, key in ITEM_KEYS do
		local value = (draft.Items :: { [string]: unknown })[key]
		if not isSafeInt(value) or (value :: number) > ITEM_CAP then
			return false
		end
	end
	return true
end

local function addId(set: { [string]: boolean }, id: unknown)
	if type(id) == "string" then
		set[id] = true
	end
end

-- Legacy `{ [purchaseId]: true }` maps and `{ Order = ... }` logs. v1 uses Purchases.Set directly.
local function markerSet(purchases: unknown): { [string]: boolean }
	local set: { [string]: boolean } = {}
	if type(purchases) ~= "table" then
		return set
	end
	local record = purchases :: { [string]: unknown }
	local explicit = record.Set
	if type(explicit) == "table" then
		for key, present in explicit :: { [string]: unknown } do
			if present == true then
				addId(set, key)
			end
		end
		return set
	end
	local function addList(list: unknown)
		if type(list) ~= "table" then
			return
		end
		for _, id in list :: { unknown } do
			addId(set, id)
		end
	end
	addList(record.Ring)
	addList(record.Order)
	for key, present in record do
		if present == true then
			addId(set, key)
		end
	end
	return set
end

local function hasMarker(data: ProfileData?, id: string): boolean
	if data == nil then
		return false
	end
	local purchases = data.Purchases
	if type(purchases) ~= "table" then
		return false
	end
	local record = purchases :: { [string]: unknown }
	local set = record.Set
	if type(set) == "table" then
		return (set :: { [string]: unknown })[id] == true
	end
	return markerSet(purchases)[id] == true
end

-- v1 snapshots already store the set. Do not copy it on each membership check.
local function savedFlags(data: ProfileData): { [string]: boolean }
	local purchases = data.Purchases
	if type(purchases) == "table" then
		local set = (purchases :: { [string]: unknown }).Set
		if type(set) == "table" then
			return set :: { [string]: boolean }
		end
	end
	return markerSet(purchases)
end

local function stringList(value: unknown): { string }
	local list: { string } = {}
	if type(value) ~= "table" then
		return list
	end
	for _, id in value :: { unknown } do
		if type(id) == "string" then
			table.insert(list, id)
		end
	end
	return list
end

local function copyRing(purchases: unknown): { string }
	if type(purchases) == "table" then
		local record = purchases :: { [string]: unknown }
		if type(record.Ring) == "table" then
			return stringList(record.Ring)
		end
		if type(record.Order) == "table" then
			return stringList(record.Order)
		end
	end
	local list: { string } = {}
	for id in markerSet(purchases) do
		table.insert(list, id)
	end
	table.sort(list)
	return list
end

local function independentProof(profile: ProfileLike, id: string): boolean
	local saved = profile.LastSavedData
	if saved == nil or saved == profile.Data then
		return false
	end
	return hasMarker(saved, id)
end

local function separateSavedSnapshot(profile: ProfileLike)
	if profile.LastSavedData == profile.Data then
		profile.Data = cloneData(profile.Data)
	end
end

local function issue(options: HandlerOptions, message: string)
	local onIssue = options.onIssue
	if onIssue ~= nil then
		onIssue(message)
	end
end

local function abandon(thread: thread)
	if coroutine.status(thread) ~= "dead" then
		coroutine.close(thread)
	end
end

local function runGrant(grant: ProductGrant, draft: GrantDraft): (boolean, string?)
	local finished = false
	local thread = coroutine.create(function()
		grant(draft)
		finished = true
	end)
	local ok, err = coroutine.resume(thread)
	if not ok then
		abandon(thread)
		return false, tostring(err)
	end
	if finished ~= true or coroutine.status(thread) ~= "dead" then
		abandon(thread)
		return false, "grant yielded"
	end
	return true, nil
end

-- Returns the next ring and the saved ids that must be archived before it is committed.
local function planAppend(
	order: { string },
	id: string,
	saved: { [string]: boolean },
	max: number
): ({ string }?, { string }?)
	local nextOrder = table.clone(order)
	if table.find(nextOrder, id) ~= nil then
		return nextOrder, {}
	end
	table.insert(nextOrder, id)
	local evicted: { string } = {}
	local index = 1
	while #nextOrder > max do
		local candidate = nextOrder[index]
		if candidate == nil then
			return nil, nil
		end
		if candidate ~= id and saved[candidate] == true then
			table.insert(evicted, candidate)
			table.remove(nextOrder, index)
		else
			index += 1
		end
	end
	if table.find(nextOrder, id) == nil then
		return nil, nil
	end
	return nextOrder, evicted
end

local function clock(options: HandlerOptions): number
	if options.now ~= nil then
		local value = options.now()
		if isSafeInt(value) then
			return value
		end
	end
	return os.time()
end

local function incomeOf(options: HandlerOptions): number
	local value = options.incomePerSec
	if type(value) ~= "number" or value ~= value or value == math.huge or value < 0 then
		return 0
	end
	return value
end

local function eventOf(options: HandlerOptions): number
	local value = options.eventMult
	if type(value) ~= "number" or value ~= value or value <= 0 or value == math.huge then
		return 1
	end
	return value
end

local function ownerId(receipt: ReceiptInfo): number
	local id = receipt.PlayerId
	if isSafeInt(id) and (id :: number) > 0 then
		return id :: number
	end
	return 0
end

local function luckOf(data: ProfileData, id: string): ServerLuckRecord?
	local bag = data.ServerLuck
	if type(bag) ~= "table" then
		return nil
	end
	local row = bag[id]
	if type(row) ~= "table" or type(row.state) ~= "string" then
		return nil
	end
	if type(row.activatedAt) ~= "number" or type(row.endsAt) ~= "number" then
		return nil
	end
	return {
		state = row.state,
		activatedAt = row.activatedAt,
		endsAt = row.endsAt,
	}
end

local function archiveEvictions(
	profile: ProfileLike,
	evicted: { string },
	receipt: ReceiptInfo,
	options: HandlerOptions
): boolean
	if #evicted == 0 then
		return true
	end
	local archive = options.archive
	if archive == nil then
		issue(options, "receipt archive unavailable")
		return false
	end
	local savedAt = clock(options)
	local userId = ownerId(receipt)
	for _, oldId in evicted do
		-- The ring stores purchase ids only, so the product id is not available at eviction.
		local record: ArchiveRecord = {
			userId = userId,
			productId = 0,
			savedAt = savedAt,
		}
		local luck = luckOf(profile.Data, oldId)
		if luck ~= nil then
			record.serverLuck = luck
		end
		if archive:write(oldId, record) ~= true then
			issue(options, "receipt archive write unproven")
			return false
		end
	end
	return true
end

local function commit(
	profile: ProfileLike,
	receipt: ReceiptInfo,
	grant: ProductGrant,
	max: number,
	options: HandlerOptions
): ProfileData?
	local id = receipt.PurchaseId
	local order, evicted = planAppend(copyRing(profile.Data.Purchases), id, savedFlags(profile.LastSavedData), max)
	if order == nil or evicted == nil then
		issue(options, "history is full of unsaved ids")
		return nil
	end
	if not archiveEvictions(profile, evicted, receipt, options) then
		return nil
	end

	local nextData = cloneData(profile.Data)
	local draft: GrantDraft = {
		PurchaseId = id,
		Coins = nextData.Coins,
		Items = copyItems(nextData.Items),
		Cosmetics = copyCosmetics(nextData.Cosmetics),
		OneTime = copyFlags(nextData.OneTime),
		OneTimeComp = copyFlags(nextData.OneTimeComp),
		ServerLuck = copyServerLuck(nextData.ServerLuck),
		IncomePerSec = incomeOf(options),
		EventMult = eventOf(options),
	}
	local ok, err = runGrant(grant, draft)
	if not ok then
		issue(options, `grant failed: {err}`)
		return nil
	end
	if not validDraft(draft) then
		issue(options, "grant left a non-integer balance")
		return nil
	end

	local set: { [string]: boolean } = {}
	for _, purchaseId in order do
		set[purchaseId] = true
	end
	local previousCoins = nextData.Coins
	nextData.Coins = draft.Coins
	if draft.Coins > previousCoins then
		local gained = draft.Coins - previousCoins
		local life = nextData.LifetimeCoins + gained
		if not isSafeInt(life) then
			return nil
		end
		nextData.PaidCoins += gained
		nextData.LifetimeCoins = life
	end
	nextData.Items = draft.Items
	nextData.Cosmetics = draft.Cosmetics
	nextData.OneTime = draft.OneTime
	nextData.OneTimeComp = draft.OneTimeComp
	nextData.ServerLuck = draft.ServerLuck
	nextData.Purchases = {
		Ring = order,
		Head = #order,
		Set = set,
	}
	return nextData
end

local function proven(profile: ProfileLike, id: string, notified: ProfileData?): boolean
	if independentProof(profile, id) then
		return true
	end
	if
		notified ~= nil
		and profile.LastSavedData == notified
		and notified == profile.Data
		and hasMarker(notified, id)
	then
		return true
	end
	return false
end

local function awaitDurable(profile: ProfileLike, id: string, options: HandlerOptions): Decision
	if profile:IsActive() ~= true then
		return "NotProcessedYet"
	end
	profile:Save()
	if proven(profile, id, nil) then
		return "PurchaseGranted"
	end
	local notified: ProfileData? = nil
	if options.waitForSave ~= nil then
		notified = options.waitForSave(profile, id, profile.Data)
	end
	if profile:IsActive() ~= true and not proven(profile, id, notified) then
		return "NotProcessedYet"
	end
	if proven(profile, id, notified) then
		if profile.LastSavedData == profile.Data then
			profile.Data = cloneData(profile.Data)
		end
		return "PurchaseGranted"
	end
	return "NotProcessedYet"
end

local function validId(id: unknown): boolean
	return type(id) == "string" and id ~= "" and #id <= MAX_ID_LENGTH
end

local function blocked(profile: ProfileLike, options: HandlerOptions): boolean
	return options.ready == false or profile:IsActive() ~= true
end

local function readEntry(entry: ProductEntry): (ProductGrant, boolean)
	if type(entry) == "function" then
		return entry, false
	end
	return entry.grant, entry.paidRandom == true
end

local function policyAllows(productId: number, gated: boolean, options: HandlerOptions): boolean
	if not gated then
		return true
	end
	local policy = options.policy
	if policy == nil then
		issue(options, "paid random policy missing")
		return false
	end
	local status = policy(productId)
	if status == "eligible" then
		return true
	end
	if status == "restricted" then
		issue(options, "paid random restricted")
	else
		issue(options, "paid random lookup failed")
	end
	return false
end

-- `nil` means the id is not archived and the caller may grant. A decision means stop.
local function consultArchive(id: string, options: HandlerOptions): Decision?
	local archive = options.archive
	if archive == nil then
		issue(options, "receipt archive unavailable")
		return "NotProcessedYet"
	end
	local found, status = archive:lookup(id)
	if status == "miss" then
		return nil
	end
	if status == "hit" and type(found) == "table" then
		return "PurchaseGranted"
	end
	issue(options, "receipt archive lookup unproven")
	return "NotProcessedYet"
end

local function settle(
	profile: ProfileLike,
	receipt: ReceiptInfo,
	grant: ProductGrant,
	gated: boolean,
	options: HandlerOptions
): Decision
	if blocked(profile, options) then
		return "NotProcessedYet"
	end
	local id = receipt.PurchaseId
	separateSavedSnapshot(profile)
	if independentProof(profile, id) then
		return "PurchaseGranted"
	end
	if not hasMarker(profile.Data, id) then
		local archived = consultArchive(id, options)
		if archived ~= nil then
			return archived
		end
		if not policyAllows(receipt.ProductId, gated, options) then
			return "NotProcessedYet"
		end
		local maxHistory = options.maxHistory or MAX_HISTORY
		local committed = commit(profile, receipt, grant, maxHistory, options)
		if committed == nil or profile:IsActive() ~= true then
			return "NotProcessedYet"
		end
		profile.Data = committed
	end
	return awaitDurable(profile, id, options)
end

-- Missing profile, inactive session, unknown product, unproven archive, or unsaved marker -> NotProcessedYet.
-- An id already in an independent snapshot or in SkipSummon_Receipts does not grant again.
function ReceiptHandler.process(
	profile: ProfileLike?,
	receipt: ReceiptInfo,
	options: HandlerOptions & { products: { [number]: ProductEntry } }
): Decision
	if profile == nil then
		return "NotProcessedYet"
	end
	if not validId(receipt.PurchaseId) then
		return "NotProcessedYet"
	end
	local productId = receipt.ProductId
	if type(productId) ~= "number" or productId ~= productId or productId % 1 ~= 0 or productId < 1 then
		return "NotProcessedYet"
	end
	local entry = options.products[productId]
	if entry == nil then
		issue(options, `Unknown product {productId}`)
		return "NotProcessedYet"
	end
	local grant, gated = readEntry(entry)
	return settle(profile, receipt, grant, gated, options)
end

function ReceiptHandler.hasPurchase(data: ProfileData, purchaseId: string): boolean
	return hasMarker(data, purchaseId)
end

-- In-memory stand-in for SkipSummon_Receipts. Studio and Lune inject this; live servers use the DataStore.
function ReceiptHandler.memoryArchive(): ReceiptArchive
	local records: { [string]: ArchiveRecord } = {}
	return {
		lookup = function(_self: ReceiptArchive, purchaseId: string): (ArchiveRecord?, string)
			local found = records[purchaseId]
			if found == nil then
				return nil, "miss"
			end
			return found, "hit"
		end,
		write = function(_self: ReceiptArchive, purchaseId: string, record: ArchiveRecord): boolean
			if records[purchaseId] == nil then
				records[purchaseId] = record
			end
			return true
		end,
		consume = function(_self: ReceiptArchive, purchaseId: string, record: ArchiveRecord): boolean
			local existing = records[purchaseId]
			local incoming = record.serverLuck
			local consumed = if type(incoming) == "table"
				then {
					state = "Consumed",
					activatedAt = incoming.activatedAt,
					endsAt = incoming.endsAt,
				}
				else {
					state = "Consumed",
					activatedAt = 0,
					endsAt = 0,
				}
			if existing == nil then
				records[purchaseId] = {
					userId = record.userId,
					productId = record.productId,
					savedAt = record.savedAt,
					serverLuck = consumed,
				}
				return true
			end
			local luck = existing.serverLuck
			if type(luck) == "table" then
				luck.state = "Consumed"
			else
				existing.serverLuck = consumed
			end
			return true
		end,
	}
end

return ReceiptHandler
