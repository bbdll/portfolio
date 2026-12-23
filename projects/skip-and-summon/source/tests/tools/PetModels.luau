--!strict

-- Pet meshes: every pet in Config/Pets has an FBX and a preview in art/models/pets,
-- the generator roster (pets.json) matches Config/Pets, and the manifest lists the pets.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

-- any: runner harness
return function(t: any)
	local function check(cond: boolean, name: string)
		t.checkTrue(cond, name, "true", "false")
	end
	local Pets = t.load("common/shared/Config/Pets.luau")
	local root = t.root .. "/art/models/pets/"
	local roster = serde.decode("json", fs.readFile(root .. "src/pets.json"))
	local count = 0
	for key, row in roster do
		if type(row) == "table" and row.id ~= nil then
			count += 1
			local def = Pets.byId[row.id]
			check(def ~= nil, "pets.json " .. key .. " is in Config/Pets")
			if def ~= nil then
				t.assertEq(def.key, key, "pet key " .. key)
				t.assertEq(def.name, row.name, "pet name " .. key)
				t.assertEq(def.tier, row.tier, "pet tier " .. key)
			end
		end
	end
	t.assertEq(count, #Pets.list, "pets.json and Config/Pets have the same pets")
	local manifest = fs.readFile(t.root .. "/art/models/MANIFEST.md")
	check(string.find(manifest, "## Pets", 1, true) ~= nil, "MANIFEST has a Pets section")
	for _, def in Pets.list do
		check(fs.isFile(root .. def.key .. ".fbx"), def.key .. ".fbx exists")
		check(fs.isFile(root .. def.key .. ".png"), def.key .. ".png exists")
		check(string.find(manifest, def.key, 1, true) ~= nil, def.key .. " is listed in MANIFEST")
	end
	check(fs.isFile(t.root .. "/art/models/sheets/pets_basic_to_divine_sheet.jpg"), "pet contact sheet exists")
end
