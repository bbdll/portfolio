--!strict

-- One coin path. Wallet checks reject NaN, inf, and fractions. Profile grants also
-- raise LifetimeCoins. Spends do not. Callers inside a DataService mutation pass
-- the profile table; this module never touches ProfileStore itself.

export type CurrencyTable = { [string]: number }

export type CoinPurse = {
	Coins: number,
	PaidCoins: number?,
	LifetimeCoins: number,
}

export type LedgerEntry = {
	op: "grant" | "spend",
	key: string,
	amount: number,
	reason: string,
	sku: string,
	balance: number,
}

local EconomyService = {}

-- Largest integer every IEEE double can store exactly.
local MAX_SAFE_INT = 9007199254740991

local listener: ((LedgerEntry) -> ())? = nil
local boundThread: { [thread]: Player } = {}
local boundDepth: { [thread]: number } = {}

-- Test hook. Production leaves this unset; services read the purse after a mutation.
function EconomyService.setLedger(sink: ((LedgerEntry) -> ())?)
	listener = sink
end

-- The player a yielding receipt or mutation is granting for. Each coroutine keeps its own.
function EconomyService.pushPlayer(player: Player)
	local thread = coroutine.running()
	boundDepth[thread] = (boundDepth[thread] or 0) + 1
	boundThread[thread] = player
end

function EconomyService.popPlayer()
	local thread = coroutine.running()
	local left = (boundDepth[thread] or 1) - 1
	if left <= 0 then
		boundDepth[thread] = nil
		boundThread[thread] = nil
	else
		boundDepth[thread] = left
	end
end

function EconomyService.boundPlayer(): Player?
	return boundThread[coroutine.running()]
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

local function emit(entry: LedgerEntry)
	local sink = listener
	if sink ~= nil then
		sink(entry)
	end
end

-- Emits a source or sink that did not go through credit or debit. Amount must be a positive integer.
function EconomyService.record(
	op: "grant" | "spend",
	key: string,
	amount: number,
	balance: number,
	reason: string,
	sku: string
)
	if not isSafeInt(amount) or amount <= 0 or not isSafeInt(balance) then
		return
	end
	emit({
		op = op,
		key = key,
		amount = amount,
		reason = reason,
		sku = sku,
		balance = balance,
	})
end

-- Subtracts `amount` only when both the balance and the amount are finite whole numbers.
function EconomyService:trySpend(wallet: CurrencyTable, key: string, amount: number): boolean
	if not isSafeInt(amount) then
		return false
	end
	local current = wallet[key]
	if current == nil then
		current = 0
	end
	if not isSafeInt(current) or current < amount then
		return false
	end
	wallet[key] = current - amount
	return true
end

-- Adds `amount` only when the result stays a finite whole number.
function EconomyService:grant(wallet: CurrencyTable, key: string, amount: number): boolean
	if not isSafeInt(amount) then
		return false
	end
	local current = wallet[key]
	if current == nil then
		current = 0
	end
	if not isSafeInt(current) then
		return false
	end
	local updated = current + amount
	if updated > MAX_SAFE_INT then
		return false
	end
	wallet[key] = updated
	return true
end

-- Audited grant. `reason` is the source (Aquarium, Offline, Sell, Product).
function EconomyService.credit(wallet: CurrencyTable, key: string, amount: number, reason: string, sku: string): boolean
	if not EconomyService:grant(wallet, key, amount) then
		return false
	end
	local balance = wallet[key]
	emit({
		op = "grant",
		key = key,
		amount = amount,
		reason = reason,
		sku = sku,
		balance = if balance == nil then 0 else balance,
	})
	return true
end

-- Audited spend. `reason` is the sink (Stone, Launcher, Slot, Filter, NightLight, Decor, Lake).
function EconomyService.debit(wallet: CurrencyTable, key: string, amount: number, reason: string, sku: string): boolean
	if not EconomyService:trySpend(wallet, key, amount) then
		return false
	end
	local balance = wallet[key]
	emit({
		op = "spend",
		key = key,
		amount = amount,
		reason = reason,
		sku = sku,
		balance = if balance == nil then 0 else balance,
	})
	return true
end

-- Grants coins and lifetime together. Zero is a no-op. A failed check leaves both fields.
function EconomyService.creditCoins(purse: CoinPurse, amount: number, reason: string, sku: string): boolean
	if not isSafeInt(amount) then
		return false
	end
	if amount == 0 then
		return true
	end
	if not isSafeInt(purse.LifetimeCoins) or not isSafeInt(purse.Coins) then
		return false
	end
	local life = purse.LifetimeCoins + amount
	if not isSafeInt(life) or life < purse.LifetimeCoins then
		return false
	end
	local wallet: CurrencyTable = { Coins = purse.Coins }
	if not EconomyService.credit(wallet, "Coins", amount, reason, sku) then
		return false
	end
	purse.Coins = wallet.Coins
	purse.LifetimeCoins = life
	return true
end

-- Spends coins. LifetimeCoins stays. Zero is a no-op.
function EconomyService.debitCoins(purse: CoinPurse, amount: number, reason: string, sku: string): boolean
	if not isSafeInt(amount) then
		return false
	end
	if amount == 0 then
		return true
	end
	local wallet: CurrencyTable = { Coins = purse.Coins }
	if reason == "PetEgg" and amount > purse.Coins - (purse.PaidCoins or 0) then
		return false
	end
	if not EconomyService.debit(wallet, "Coins", amount, reason, sku) then
		return false
	end
	-- Ordinary purchases use paid coins first. Eggs may only spend the earned balance.
	if reason ~= "PetEgg" and purse.PaidCoins ~= nil then
		purse.PaidCoins = math.max(0, purse.PaidCoins - amount)
	end
	purse.Coins = wallet.Coins
	return true
end

function EconomyService.init() end

function EconomyService.start() end

return EconomyService
