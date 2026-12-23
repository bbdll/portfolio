--!strict

-- Divine pet prestige VFX: config shape, Moderate palette, per-client budget, reduced-flash reveal plan,
-- orbit math, the DivineMoment attribute round trip, the "Divine" banner, and the wiring that triggers
-- and cleans up the effects (PetController, PetService, AnnouncementService, net.zap).

local fs = require("@lune/fs")

-- any: runner harness
return function(t: any)
	local function check(cond: boolean, name: string)
		t.checkTrue(cond, name, "true", "false")
	end
	local function read(path: string): string
		return fs.readFile(t.root .. "/" .. path)
	end
	local DivineVfx = t.load("common/shared/Config/DivineVfx.luau")
	local Pets = t.load("common/shared/Config/Pets.luau")
	local AnnounceText = t.load("common/client/Util/AnnounceText.luau")

	-- Every Divine pet has its own look; nothing below Divine qualifies.
	local divines = Pets.byTier["Divine"]
	t.assertEq(#divines, 2, "two Divine pets")
	for _, def in divines do
		check(DivineVfx.isDivine(def.tierIndex), def.name .. " is Divine")
		check(DivineVfx.looks[def.key] ~= nil, def.name .. " has its own Divine look")
		local look = DivineVfx.look(def.key)
		check(#look.rings >= 2, def.name .. " has at least two orbit rings")
		local cw, ccw = false, false
		for _, ring in look.rings do
			if ring.precess > 0 then
				cw = true
			elseif ring.precess < 0 then
				ccw = true
			end
			check(ring.width > 0 and ring.width < ring.radius, def.name .. " ring band is thinner than its radius")
			check(ring.orbs >= 1, def.name .. " ring carries an orb")
		end
		check(cw and ccw, def.name .. " rings counter-rotate")
		check(look.motes.count >= 6, def.name .. " has starlight motes")
		check(look.aura.rate > 0 and look.trail.lifetime > 0, def.name .. " has aura and trail")
		check(look.light.pulse < 1, def.name .. " light never pulses below zero")
	end
	t.assertEq(DivineVfx.look("1702_atlas_whale").motes.count, 12, "Atlas Whale carries twelve constellation droplets")
	check(DivineVfx.look("9999_unknown") ~= nil, "unknown Divine key falls back to a full look")
	for _, def in Pets.list do
		if def.tierIndex < 7 then
			check(not DivineVfx.isDivine(def.tierIndex), def.name .. " is not Divine")
		end
	end
	check(not DivineVfx.isDivine(0 / 0), "NaN tier is not Divine")

	-- Moderate palette: gold, starlight, teal, violet. Nothing red-dominant anywhere in the looks.
	local function redDominant(hex: string): boolean
		local r = tonumber(string.sub(hex, 1, 2), 16) or 0
		local g = tonumber(string.sub(hex, 3, 4), 16) or 0
		local b = tonumber(string.sub(hex, 5, 6), 16) or 0
		return r > 150 and g < 90 and b < 90
	end
	t.assertEq(DivineVfx.palette.teal, "2FD6C3", "teal is #2FD6C3")
	t.assertEq(DivineVfx.palette.violet, "B44CFF", "violet is #B44CFF")
	for name, hex in DivineVfx.palette do
		check(not redDominant(hex), "palette " .. name .. " is not red")
	end
	for key, look in DivineVfx.looks do
		local colors = { look.aura.color, look.aura.color2, look.trail.color, look.trail.color2, look.light.color }
		for _, ring in look.rings do
			table.insert(colors, ring.color)
			table.insert(colors, ring.orbColor)
		end
		local okAll = true
		for _, hex in colors do
			if redDominant(hex) then
				okAll = false
			end
		end
		check(okAll, key .. " uses no red")
	end

	-- Budget: first maxFull full, then lite, far away off.
	t.assertEq(DivineVfx.budget(1, 10), "full", "first Divine follower is full")
	t.assertEq(DivineVfx.budget(DivineVfx.maxFull, 10), "full", "last full slot")
	t.assertEq(DivineVfx.budget(DivineVfx.maxFull + 1, 10), "lite", "past the cap goes lite")
	t.assertEq(DivineVfx.budget(1, DivineVfx.cullStuds + 1), "off", "far Divine followers hide")
	t.assertEq(DivineVfx.budget(1, 0 / 0), "off", "NaN distance hides")

	-- Reveal plan honours reduced flashes and low quality.
	local full = DivineVfx.revealPlan(false, false)
	local calm = DivineVfx.revealPlan(true, false)
	local low = DivineVfx.revealPlan(false, true)
	t.assertEq(full.shockwaves, 3, "full reveal has three shockwaves")
	check(full.flash and full.strobe, "full reveal flashes and strobes")
	t.assertEq(calm.shockwaves, 1, "reduced flashes keeps one shockwave")
	check(not calm.flash and not calm.strobe, "reduced flashes drops flash and strobe")
	check(low.burst < full.burst, "low quality bursts fewer sparks")
	check(full.cardHoldSec > 2.2 + 6 * 0.3, "Divine card holds longer than Mythic")

	-- Light pulse stays steady with reduced flashes and positive otherwise.
	local stag = DivineVfx.look("1701_orrery_stag")
	t.assertEq(DivineVfx.lightPulse(stag, 3.7, true), stag.light.brightness, "reduced flashes holds the light")
	local lowest = math.huge
	for i = 0, 200 do
		lowest = math.min(lowest, DivineVfx.lightPulse(stag, i * 0.05, false))
	end
	check(lowest > 0, "pulsing light stays above zero")

	-- Orbit math: orbs are evenly spaced and advance with time; motes stay inside their radius.
	local ring = stag.rings[1]
	t.assertNear(
		DivineVfx.orbAngle(ring, 0, 2) - DivineVfx.orbAngle(ring, 0, 1),
		math.pi,
		1e-9,
		"two orbs sit opposite"
	)
	check(DivineVfx.orbAngle(ring, 1, 1) ~= DivineVfx.orbAngle(ring, 0, 1), "orbs move over time")
	local whale = DivineVfx.look("1702_atlas_whale")
	local inside = true
	for k = 1, whale.motes.count do
		local x, y, z = DivineVfx.moteXYZ(whale.motes, 2.5, k)
		if math.sqrt(x * x + z * z) > whale.motes.radius + 1e-6 or math.abs(y) > whale.motes.rise + 1e-6 then
			inside = false
		end
	end
	check(inside, "constellation droplets stay on their orbit")

	-- Attribute round trip.
	local raw = DivineVfx.moment(1701, 4, false)
	local id, seq, unlock = DivineVfx.parseMoment(raw)
	t.assertEq(id, 1701, "moment carries the pet id")
	t.assertEq(seq, 4, "moment carries the sequence")
	t.assertEq(unlock, false, "hatch moment is not an unlock")
	local _, _, unlocked = DivineVfx.parseMoment(DivineVfx.moment(1702, 5, true))
	t.assertEq(unlocked, true, "collection moment is an unlock")
	check(DivineVfx.moment(1701, 1, false) ~= DivineVfx.moment(1701, 2, false), "repeat hatches change the attribute")
	t.assertEq(DivineVfx.parseMoment(nil), nil, "nil attribute parses to nothing")
	t.assertEq(DivineVfx.parseMoment("1701:x:0"), nil, "junk attribute parses to nothing")
	t.assertEq(DivineVfx.parseMoment(42), nil, "non-string attribute parses to nothing")

	-- Banner copy through AnnounceText.
	t.assertEq(
		AnnounceText.banner("Divine", "Mika", 1701, {}, 0, 0),
		"✦ Mika hatched a DIVINE Orrery Stag! ✦",
		"Divine hatch banner"
	)
	t.assertEq(
		AnnounceText.banner("Divine", "Mika", 1702, {}, 0, 1),
		"✦ Mika finished the collection: DIVINE Atlas Whale! ✦",
		"Divine collection banner"
	)

	-- Wiring. Zap enum, server trigger, server-only banner, client attach / cleanup / pillar, settings.
	local zap = read("net/net.zap")
	check(
		string.find(zap, "type AnnounceKind = enum { Rare, Global, Secret, Chain, ServerLuck, Divine }", 1, true) ~= nil,
		"net.zap has the Divine announce kind"
	)
	local types = read("common/shared/Net/Types.luau")
	check(string.find(types, '"Divine"', 1, true) ~= nil, "generated net types know Divine")

	local petService = read("common/server/Services/PetService.luau")
	check(
		string.find(petService, "PetService.divineMoment(player, newPet, false)", 1, true) ~= nil,
		"hatch triggers the Divine moment"
	)
	check(
		string.find(petService, "PetService.divineMoment(player, id, true)", 1, true) ~= nil,
		"collection reward triggers the Divine moment"
	)
	check(string.find(petService, "DivineVfx.isDivine(def.tierIndex)", 1, true) ~= nil, "only Divine pets trigger it")
	check(
		string.find(petService, "SetAttribute(DivineVfx.attribute, nil)", 1, true) ~= nil,
		"attribute is cleared on leave"
	)

	local announce = read("common/server/Services/AnnouncementService.luau")
	local s0 = string.find(announce, "function AnnouncementService.divine", 1, true)
	check(s0 ~= nil, "AnnouncementService.divine exists")
	local body = string.sub(announce, s0 or 1, (string.find(announce, "\nend", s0 or 1, true) or #announce))
	check(string.find(body, 'show("Divine"', 1, true) ~= nil, "Divine banner shows in this server")
	check(string.find(body, "publish(", 1, true) == nil, "Divine banner is not relayed to other servers")
	check(string.find(body, "filterName(player)", 1, true) ~= nil, "Divine banner filters the name")

	local controller = read("common/client/Controllers/PetController.luau")
	check(string.find(controller, "DivineFx.attach(root, def.key", 1, true) ~= nil, "followers attach Divine effects")
	check(string.find(controller, "f.fx.destroy()", 1, true) ~= nil, "clear destroys Divine effects")
	check(string.find(controller, "DivineFx.skyBeam(", 1, true) ~= nil, "Divine moment draws the pillar")
	check(
		string.find(controller, "DivineFx.dressCard(card, stroke, reduced)", 1, true) ~= nil,
		"Divine reveal dresses the card"
	)
	check(string.find(controller, "ClientStore.get().flashes == 1", 1, true) ~= nil, "effects read the Flashes setting")
	check(string.find(controller, "GuiService.ReducedMotionEnabled", 1, true) ~= nil, "effects read OS reduced motion")

	local fx = read("common/client/Util/DivineFx.luau")
	check(string.find(fx, "Debris:AddItem(anchor", 1, true) ~= nil, "pillar cleans itself up")
	check(string.find(fx, "made[i]:Destroy()", 1, true) ~= nil, "destroy removes every tracked instance")
	local attachBody = string.sub(
		fx,
		string.find(fx, "function DivineFx.attach", 1, true) or 1,
		string.find(fx, "local function shockwave", 1, true) or #fx
	)
	-- Destroying the tracked crest also destroys its label and both decorators.
	local children = { label = "crest", shine = "label", stroke = "label" }
	for name, parent in children do
		check(string.find(attachBody, name .. ".Parent = " .. parent, 1, true) ~= nil, name .. " stays under the crest")
	end
	for line in string.gmatch(attachBody, "[^\n]+") do
		if string.find(line, "Instance.new(", 1, true) and not string.find(line, "keep(Instance.new(", 1, true) then
			local name = string.match(line, "local (%w+) = Instance%.new")
			check(name ~= nil and children[name] ~= nil, "attach tracks every top-level instance it makes")
		end
	end

	local banners = read("common/client/Controllers/AnnouncementController.luau")
	check(string.find(banners, 'item.kind == "Divine"', 1, true) ~= nil, "Announcements off drops Divine banners")
	local vfx = read("common/client/Controllers/VfxController.luau")
	check(string.find(vfx, 'kind == "Divine"', 1, true) ~= nil, "Divine banner plays the gong moment")
end
