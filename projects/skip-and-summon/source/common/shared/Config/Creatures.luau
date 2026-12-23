--!strict

-- GDD §3.3. `list` is the 30 MVP creatures. Event creatures join a lake only while that event is active.
-- `income` is the table's base coins/s (tier income × origin lake for the roster).

export type CreatureDef = {
	read id: number,
	read name: string,
	read lake: number,
	read tier: string,
	read income: number,
	-- Night species have a lower weight by day.
	read night: boolean,
}

local function creature(id: number, name: string, lake: number, tier: string, income: number): CreatureDef
	return {
		id = id,
		name = name,
		lake = lake,
		tier = tier,
		income = income,
		night = false,
	}
end

local function nightCreature(id: number, name: string, lake: number, tier: string, income: number): CreatureDef
	return {
		id = id,
		name = name,
		lake = lake,
		tier = tier,
		income = income,
		night = true,
	}
end

local list: { CreatureDef } = {
	creature(101, "Mossback Minnow", 1, "Common", 1),
	creature(102, "Puddle Newt", 1, "Common", 1),
	creature(103, "Bubble Toad", 1, "Uncommon", 2),
	creature(104, "Reedsnap Pike", 1, "Uncommon", 2),
	creature(105, "Dewfin Axolotl", 1, "Rare", 5),
	creature(106, "Lilyshell Turtle", 1, "Rare", 5),
	creature(107, "Pondlight Koi", 1, "Epic", 12),
	creature(108, "Thunderbelly Toad", 1, "Legendary", 40),
	creature(109, "Willowisp Serpent", 1, "Mythic", 150),
	creature(110, "Mudcrown", 1, "Secret", 750),
	creature(201, "Fogfin Perch", 2, "Common", 12),
	creature(202, "Lantern Tadpole", 2, "Common", 12),
	creature(203, "Mistray", 2, "Uncommon", 24),
	creature(204, "Hollow Eel", 2, "Uncommon", 24),
	creature(205, "Barkclaw Crab", 2, "Rare", 60),
	creature(206, "Glimmer Gar", 2, "Rare", 60),
	creature(207, "Hush Jelly", 2, "Epic", 144),
	creature(208, "Stagfin Sturgeon", 2, "Legendary", 480),
	creature(209, "Moonveil Manta", 2, "Mythic", 1800),
	creature(210, "The Fogwarden", 2, "Secret", 9000),
	creature(301, "Icicle Smelt", 3, "Common", 144),
	creature(302, "Snowball Puffer", 3, "Common", 144),
	creature(303, "Rime Seal", 3, "Uncommon", 288),
	creature(304, "Glint Char", 3, "Uncommon", 288),
	creature(305, "Aurora Squid", 3, "Rare", 720),
	creature(306, "Shardshell Turtle", 3, "Rare", 720),
	creature(307, "Prism Narwhal", 3, "Epic", 1728),
	creature(308, "Bergback Orca", 3, "Legendary", 5760),
	creature(309, "Borealis Wyrm", 3, "Mythic", 21600),
	creature(310, "Hoarfrost Titan", 3, "Secret", 108000),
}

-- Blood Moon. Income is the tier rate; the catch stores the throw's lake. GDD §3.3.
local events: { CreatureDef } = {
	creature(901, "Crimson Koi", 0, "Epic", 12),
	creature(902, "Bloodfin Shark", 0, "Legendary", 40),
	creature(903, "Eclipse Serpent", 0, "Mythic", 150),
}

-- Night-only species (Night-Only-Species.md). Ids <lake>51+. Income = tier rate x lake mult x 1.5.
-- Base weight in the lake's tier pool is 0.25 by day and 1 at night.
-- night:start
local night: { CreatureDef } = {
	nightCreature(151, "Chimsy", 1, "Uncommon", 3),
	nightCreature(152, "Mittmoth", 1, "Epic", 18),
	nightCreature(153, "Gulp Gap", 1, "Mythic", 225),
	nightCreature(251, "Tippy Tuft", 2, "Rare", 90),
	nightCreature(252, "Swaykin", 2, "Legendary", 720),
	nightCreature(253, "Yawn Ferry", 2, "Secret", 13500),
	nightCreature(351, "Skidbit", 3, "Rare", 1080),
	nightCreature(352, "Nodloo", 3, "Mythic", 32400),
}
-- night:end

-- Index lines for the night-only species: blurb on the caught card, hook for the reveal toast.
local nightLore: { [number]: { blurb: string, hook: string } } = {
	[151] = {
		blurb = "It keeps a tiny stone under its chin for ringing its shell.",
		hook = "Skip a stone three times and it rings four times. It likes to win.",
	},
	[152] = {
		blurb = "It sleeps flat between two stones with its wings tucked in.",
		hook = "The big eyes on its wings go cross-eyed when a fly lands on its nose.",
	},
	[153] = {
		blurb = "A stone dropped through its middle lands in the sky.",
		hook = "Watch above your head. The last stone you skipped falls back wearing a moss hat.",
	},
	[251] = {
		blurb = "It stands on one long leg and lets its reflection use the other.",
		hook = "Its reflection hops away first. Tippy Tuft has to chase it on one foot.",
	},
	[252] = {
		blurb = "Three bent roots carry a little lamp through the lake mist.",
		hook = "Cover its lamp and the giant on the mist keeps dancing for one more beat.",
	},
	[253] = {
		blurb = "It rows lost dreams back to the pillows they fell out of.",
		hook = "One passenger looks like you. Wave and it pulls a blanket over its head.",
	},
	[351] = {
		blurb = "It carves little loops in the ice on a single skate.",
		hook = "Every loop it skates grows teeth and takes a bite out of the next loop.",
	},
	[352] = {
		blurb = "Its ears freeze together into a doorway across the lake.",
		hook = "Look between its ears. A tiny dot hops closer until a huge nose bumps the glass.",
	},
}

local byId: { [number]: CreatureDef } = {}
local poolByLakeTier: { [number]: { [string]: { number } } } = {}
local nightPoolByLakeTier: { [number]: { [string]: { number } } } = {}

for _, def in list do
	table.freeze(def)
	byId[def.id] = def
	local lakePool = poolByLakeTier[def.lake]
	if lakePool == nil then
		lakePool = {}
		poolByLakeTier[def.lake] = lakePool
	end
	local tierPool = lakePool[def.tier]
	if tierPool == nil then
		tierPool = {}
		lakePool[def.tier] = tierPool
	end
	table.insert(tierPool, def.id)
end

for _, def in events do
	table.freeze(def)
	byId[def.id] = def
end

for _, def in night do
	table.freeze(def)
	byId[def.id] = def
	local lakePool = nightPoolByLakeTier[def.lake]
	if lakePool == nil then
		lakePool = {}
		nightPoolByLakeTier[def.lake] = lakePool
	end
	local tierPool = lakePool[def.tier]
	if tierPool == nil then
		tierPool = {}
		lakePool[def.tier] = tierPool
	end
	table.insert(tierPool, def.id)
end

for _, lakePool in nightPoolByLakeTier do
	for _, tierPool in lakePool do
		table.freeze(tierPool)
	end
	table.freeze(lakePool)
end

for _, lakePool in poolByLakeTier do
	for _, tierPool in lakePool do
		table.freeze(tierPool)
	end
	table.freeze(lakePool)
end

table.freeze(list)
table.freeze(events)
table.freeze(night)
for _, entry in nightLore do
	table.freeze(entry)
end
table.freeze(nightLore)
table.freeze(nightPoolByLakeTier)
table.freeze(byId)
table.freeze(poolByLakeTier)

local Creatures = {
	list = list,
	events = events,
	byId = byId,
	poolByLakeTier = poolByLakeTier,
	night = night,
	nightPoolByLakeTier = nightPoolByLakeTier,
	-- Income premium for night-only species (Util/Income).
	nightIncomeMult = 1.5,
	nightLore = nightLore,
}

table.freeze(Creatures)
return Creatures
