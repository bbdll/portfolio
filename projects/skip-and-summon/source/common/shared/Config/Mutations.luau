--!strict

-- GDD §3.4. Ordinary shares sum to 100% and are walked in this order.
-- Event mutations are an occupancy roll, not members of that pool.

export type MutationDef = {
	read id: number,
	read name: string,
	read share: number,
	read mult: number,
	read event: boolean,
}

local function mutation(id: number, name: string, share: number, mult: number, event: boolean): MutationDef
	return {
		id = id,
		name = name,
		share = share,
		mult = mult,
		event = event,
	}
end

local ordinary: { MutationDef } = {
	mutation(1, "Glowing", 0.40, 1.5, false),
	mutation(2, "Golden", 0.25, 2, false),
	mutation(3, "Frosted", 0.15, 2.5, false),
	mutation(4, "Crystal", 0.10, 3, false),
	mutation(5, "Rainbow", 0.075, 5, false),
	mutation(6, "Shadow", 0.02, 8, false),
	mutation(7, "Celestial", 0.005, 15, false),
}

local event: { MutationDef } = {
	mutation(8, "Blood", 0, 4, true),
	mutation(9, "Festive", 0, 3, true),
	-- Night only (Night Events v1, 17 Dec 2026). Rolls through the event slot at night when no
	-- weekend event mutation is active. Teal tide rim, two ripple rings on reveal.
	mutation(10, "Tidebell", 0, 6, true),
}

local byId: { [number]: MutationDef } = {}
for _, def in ordinary do
	table.freeze(def)
	byId[def.id] = def
end
for _, def in event do
	table.freeze(def)
	byId[def.id] = def
end
table.freeze(ordinary)
table.freeze(event)
table.freeze(byId)

local Mutations = {
	ordinary = ordinary,
	event = event,
	byId = byId,
	slot1Base = 0.20,
	slot1PerChain = 0.03,
	slot1Cap = 0.35,
	-- Night events can raise the slot-1 chance; the cap scales with them up to this ceiling.
	slot1BoostCap = 0.7,
	rainMult = 1.25,
	slot2Chance = 0.10,
	eventChance = 0.05,
	eventSlot1Weight = 10,
	eventSlot2Weight = 1,
	-- Tidebell: occupancy chance per catch during the whole night (any phase), scaled by the
	-- running happening's nightMutationMult (Drowned Bells x2). Hard ceiling nightChanceCap.
	nightMutationId = 10,
	nightChance = 0.025,
	nightChanceCap = 0.1,
}

table.freeze(Mutations)
return Mutations
