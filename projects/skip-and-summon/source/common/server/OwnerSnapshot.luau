--!strict

-- Owner-only projection. Public tank slots stay species-level; this one keeps uids.

local ProfileSchema = require(script.Parent.ProfileSchema)
local Settings = require(script.Parent.Settings)

type ProfileData = ProfileSchema.ProfileData

local INVENTORY_CAP = 180
local INDEX_CAP = 41
local LAKE_CAP = 6

export type OwnerCreature = {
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

export type IndexCount = {
	creatureId: number,
	count: number,
}

export type OwnerView = {
	inventory: { OwnerCreature },
	index: { IndexCount },
	unlockedLakes: { number },
	skipSpeed: number,
	autoSell: number,
	showStones: number,
	announcements: number,
	autoSkip: number,
}

local OwnerSnapshot = {}

function OwnerSnapshot.project(data: ProfileData): OwnerView
	local slotOf: { [number]: number } = {}
	for slot, uid in data.Aquarium.Placed do
		if type(slot) == "number" and type(uid) == "number" and uid > 0 then
			slotOf[uid] = slot
		end
	end

	local uids: { number } = {}
	for key in data.Creatures do
		local uid = tonumber(key)
		if uid ~= nil and uid % 1 == 0 and uid > 0 then
			table.insert(uids, uid)
		end
	end
	table.sort(uids)

	local inventory: { OwnerCreature } = {}
	for _, uid in uids do
		if #inventory >= INVENTORY_CAP then
			break
		end
		local rec = data.Creatures[tostring(uid)]
		if rec ~= nil then
			local muts: { number } = {}
			for _, mutationId in rec.m do
				if #muts >= 2 then
					break
				end
				table.insert(muts, mutationId)
			end
			table.insert(inventory, {
				uid = uid,
				creatureId = rec.id,
				muts = muts,
				shiny = rec.s == true,
				huge = rec.h == true,
				lake = rec.lake,
				reserved = rec.reserve ~= nil,
				locked = rec.l == true,
				slot = slotOf[uid] or 0,
			})
		end
	end

	local indexIds: { number } = {}
	for key, count in data.Index do
		local creatureId = tonumber(key)
		if creatureId ~= nil and type(count) == "number" and count > 0 then
			table.insert(indexIds, creatureId)
		end
	end
	table.sort(indexIds)
	local index: { IndexCount } = {}
	for _, creatureId in indexIds do
		if #index >= INDEX_CAP then
			break
		end
		local count = data.Index[tostring(creatureId)]
		table.insert(index, {
			creatureId = creatureId,
			count = count,
		})
	end

	local unlockedLakes: { number } = {}
	for key, on in data.Lakes.Unlocked do
		if on == true then
			local lakeId = tonumber(key)
			if lakeId ~= nil then
				table.insert(unlockedLakes, lakeId)
			end
		end
	end
	table.sort(unlockedLakes)
	while #unlockedLakes > LAKE_CAP do
		table.remove(unlockedLakes)
	end

	return {
		inventory = inventory,
		index = index,
		unlockedLakes = unlockedLakes,
		skipSpeed = Settings.read(data.Settings, "SkipSpeed"),
		autoSell = Settings.read(data.Settings, "AutoSell"),
		showStones = Settings.read(data.Settings, "ShowStones"),
		announcements = Settings.read(data.Settings, "Announcements"),
		autoSkip = Settings.read(data.Settings, "AutoSkip"),
	}
end

return OwnerSnapshot
