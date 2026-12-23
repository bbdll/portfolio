--!strict

-- Icon literals, the wire script, and ModelLibrary's class gate.

local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

-- any: runner harness from tests/run.luau.
return function(t: any)
	local WireIds = t.wireIds
	local root = t.root

	local function read(path: string): string
		return fs.readFile(root .. "/" .. path)
	end

	local iconsPath = "common/shared/Config/Icons.luau"
	local modelsPath = "common/shared/Config/CreatureModels.luau"
	local iconsBefore = read(iconsPath)
	local modelsBefore = read(modelsPath)
	WireIds.apply(root)
	t.assertEq(read(iconsPath), iconsBefore, "icon id rewrite is idempotent")
	t.assertEq(read(modelsPath), modelsBefore, "model id rewrite is idempotent")
	WireIds.apply(root)
	t.assertEq(read(iconsPath), iconsBefore, "second icon pass matches")
	t.assertEq(read(modelsPath), modelsBefore, "second model pass matches")

	t.assertEq(
		WireIds.modelAssetId({
			assetId = "99",
			type = "Model",
			note = "superseded",
		}),
		0,
		"exact superseded note stays unwired"
	)
	t.assertEq(
		WireIds.modelAssetId({
			assetId = "99",
			type = "Model",
			moderation = "Approved",
			note = "superseded: model being remade by another job; not wired",
		}),
		0,
		"superseded prefix stays unwired"
	)
	t.assertEq(
		WireIds.modelAssetId({
			assetId = "55",
			type = "Model",
			moderation = "Approved",
		}),
		55,
		"a model without a superseded note is wired"
	)

	local registry = serde.decode("json", read("assets/uploaded_assets.json"))
	local IconDraw = t.load("common/shared/Config/IconDraw.luau")
	local Icons = t.load("common/shared/Config/Icons.luau")
	local CreatureModels = t.load("common/shared/Config/CreatureModels.luau")

	t.assertEq(Icons.image("missing_icon"), "", "missing icon keeps the pixel grid")
	t.assertEq(Icons.id("missing_icon"), 0, "missing icon id is 0")

	local seen = 0
	for _, entry in IconDraw.entries() do
		seen += 1
		local id = Icons.id(entry.key)
		local expected = WireIds.imageAssetId(registry["art/icons/" .. entry.key .. "_32.png"])
		t.assertEq(id > 0, true, entry.key .. " has an upload id")
		t.assertEq(id, expected, entry.key .. " matches the registry")
		t.assertEq(string.sub(Icons.image(entry.key), 1, 13), "rbxassetid://", entry.key .. " image uri")
		local largeExpected = WireIds.imageAssetId(registry["art/icons/" .. entry.key .. "_512.png"])
		if largeExpected == 0 then
			t.assertEq(Icons.largeIds[entry.key], nil, entry.key .. " has no 512")
		else
			t.assertEq(Icons.largeIds[entry.key], largeExpected, entry.key .. " 512 id")
		end
	end
	t.assertEq(seen > 0, true, "icon keys exist")

	local count = 0
	for id, spec in CreatureModels.byId do
		count += 1
		t.assertEq(spec.modelAssetId > 0, true, tostring(id) .. " creature upload")
		local entry = registry[spec.file]
		local expected = WireIds.modelAssetId(entry)
		t.assertEq(spec.modelAssetId, expected, tostring(id) .. " model id matches the registry rule")
		if type(entry) == "table" and WireIds.superseded(entry.note) then
			t.assertEq(spec.modelAssetId, 0, tostring(id) .. " superseded model is not wired")
		end
	end
	t.assertEq(
		CreatureModels.hubLandmarkAssetId,
		WireIds.modelAssetId(registry["art/models/hub/hub_landmark.fbx"]),
		"hub landmark id matches the registry rule"
	)

	t.assertEq(count, 41, "creature count")
	local Pets = t.load("common/shared/Config/Pets.luau")
	t.assertEq(#Pets.list, 14, "pet count")
	local petIds: { [number]: boolean } = {}
	for _, def in Pets.list do
		t.assertEq(def.modelAssetId > 0, true, def.key .. " pet upload")
		t.assertEq(
			def.modelAssetId,
			WireIds.modelAssetId(registry["art/models/pets/" .. def.key .. ".fbx"]),
			def.key .. " registry"
		)
		petIds[def.modelAssetId] = true
	end

	-- Run the follower builder without starting the controller's GUI and network bindings.
	local controller = read("common/client/Controllers/PetController.luau")
	local builder = assert(controller:match("(local function standIn.-)local function clear"), "missing pet builder")
	local storage = roblox.Instance.new("Folder")
	local def = Pets.list[1]
	local build = luau.load(builder .. "\nreturn build", {
		environment = {
			ReplicatedStorage = storage,
			Instance = roblox.Instance,
			Vector3 = roblox.Vector3,
			Color3 = roblox.Color3,
			CFrame = roblox.CFrame,
			Enum = roblox.Enum,
			tierColor = function(pet: any)
				return roblox.Color3.fromHex(Pets.tiers[pet.tierIndex].color)
			end,
		},
	})()
	local _, brick = build(def)
	t.assertEq(brick.TopSurface, roblox.Enum.SurfaceType.Studs, "missing folder uses stud brick")
	local folder = roblox.Instance.new("Folder")
	folder.Name = "PetModels"
	folder.Parent = storage
	local source = roblox.Instance.new("Model")
	source.Name = def.key
	source.Parent = folder
	local _, fallback = build(def)
	t.assertEq(fallback.Name, "Root", "empty template uses stand-in")
	local nested = roblox.Instance.new("Model")
	nested.Parent = source
	local mesh = roblox.Instance.new("MeshPart")
	mesh.Name = "PetMesh"
	mesh.Parent = nested
	local clone, rootPart = build(def)
	t.assertEq(rootPart.Name, "PetMesh", "nested mesh replaces stand-in")
	t.assertEq(clone ~= source, true, "template is cloned")
	t.assertEq(rootPart.CanCollide, false, "follower cannot collide")

	local insert = t.service("InsertService")
	local calls = 0
	function insert:LoadAsset(assetId: number)
		if petIds[assetId] then
			calls += 1
			error("pet unavailable")
		end
		calls += 1
		return nil
	end
	local ModelLibrary = t.load("common/server/Services/ModelLibrary.luau")
	local saved: { [number]: number } = {}
	for id, spec in CreatureModels.byId do
		saved[id] = spec.modelAssetId
		spec.modelAssetId = 0
	end
	ModelLibrary.init()
	ModelLibrary.load()
	t.assertEq(calls, #Pets.list, "failed pet loads continue while zero creature ids are skipped")
	for id, spec in CreatureModels.byId do
		spec.modelAssetId = saved[id]
	end

	local part = {
		ClassName = "MeshPart",
		Anchored = false,
	}
	local clean = {
		ClassName = "Model",
		GetDescendants = function(_self: any)
			return { part }
		end,
		Destroy = function(_self: any) end,
	}
	t.assertEq(ModelLibrary.accepted(clean), true, "mesh model is whitelisted")
	t.assertEq(ModelLibrary.adopt(clean), clean, "whitelisted asset is kept")
	t.assertEq(part.Anchored, true, "mesh parts are anchored")

	local destroyed = false
	local bad = {
		ClassName = "Model",
		Name = "Loaded",
		Parent = nil,
		GetDescendants = function(_self: any)
			return {
				{ ClassName = "Script", Name = "Inject" },
			}
		end,
		Destroy = function(self: any)
			destroyed = true
			self.Parent = nil
		end,
	}
	t.assertEq(ModelLibrary.accepted(bad), false, "script is off the whitelist")
	-- Only 101 is non-zero here, so the load count does not depend on the wired ids.
	local beforeReject: { [number]: number } = {}
	for id, other in CreatureModels.byId do
		beforeReject[id] = other.modelAssetId
		other.modelAssetId = 0
	end
	local spec = CreatureModels.byId[101]
	local previous = spec.modelAssetId
	spec.modelAssetId = 4242
	calls = 0
	local loadedId = 0
	function insert:LoadAsset(assetId: number)
		if petIds[assetId] then
			return nil
		end
		calls += 1
		loadedId = assetId
		return bad
	end
	local ok, err = pcall(function()
		ModelLibrary.load()
		t.assertEq(calls, 1, "a non-zero id loads once")
		t.assertEq(loadedId, 4242, "LoadAsset receives the model id")
		t.assertEq(destroyed, true, "off-whitelist asset is destroyed")
		t.assertEq(bad.Parent, nil, "rejected model is not parented")
	end)
	spec.modelAssetId = previous
	for id, other in CreatureModels.byId do
		other.modelAssetId = beforeReject[id]
	end
	insert.LoadAsset = nil
	if not ok then
		error(err, 0)
	end
end
