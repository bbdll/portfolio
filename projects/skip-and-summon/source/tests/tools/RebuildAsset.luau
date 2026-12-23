--!strict

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

-- any: runner harness, plus rebuildAsset/scanAsset from tests/run.
return function(t: any)
	local Rebuild = t.rebuildAsset
	local Scan = t.scanAsset
	local fixtureDir = t.root .. "/tests/fixtures/assets"
	local token = "UNIQ_BACKDOOR"

	local function ensureDir(path: string)
		if not fs.isDir(path) then
			fs.writeDir(path)
		end
	end
	ensureDir(fixtureDir)

	local function add(className: string, parent: any, name: string): any
		local inst = roblox.Instance.new(className)
		inst.Name = name
		inst.Parent = parent
		return inst
	end

	local function docOf(model: any)
		return {
			format = "model",
			xml = false,
			roots = { model },
			place = nil,
		}
	end

	local function near(actual: number, expected: number): boolean
		return math.abs(actual - expected) < 1e-4
	end

	local function vecNear(actual: any, expected: any): boolean
		return near(actual.X, expected.X) and near(actual.Y, expected.Y) and near(actual.Z, expected.Z)
	end

	local function cframesNear(actual: any, expected: any): boolean
		return vecNear(actual.Position, expected.Position)
			and vecNear(actual.LookVector, expected.LookVector)
			and vecNear(actual.RightVector, expected.RightVector)
	end

	local function rgbNear(color: any, r: number, g: number, b: number): boolean
		return near(color.R, r / 255) and near(color.G, g / 255) and near(color.B, b / 255)
	end

	local function findNamed(root: any, name: string): any
		if root.Name == name then
			return root
		end
		for _, desc in root:GetDescendants() do
			if desc.Name == name then
				return desc
			end
		end
		return nil
	end

	local function findCube(root: any, size: number): any
		for _, desc in root:GetDescendants() do
			if desc:IsA("BasePart") then
				local partSize = desc.Size
				if near(partSize.X, size) and near(partSize.Y, size) and near(partSize.Z, size) then
					return desc
				end
			end
		end
		return nil
	end

	local function classCount(root: any, className: string): number
		local count = if root.ClassName == className then 1 else 0
		for _, desc in root:GetDescendants() do
			if desc.ClassName == className then
				count += 1
			end
		end
		return count
	end

	local function scriptCount(root: any): number
		local count = 0
		for _, desc in root:GetDescendants() do
			if desc:IsA("LuaSourceContainer") then
				count += 1
			end
		end
		return count
	end

	local function attrCount(inst: any): number
		local count = 0
		for _ in inst:GetAttributes() do
			count += 1
		end
		return count
	end

	local function keyCount(map: { [string]: number }): number
		local count = 0
		for _ in map do
			count += 1
		end
		return count
	end

	local function hasId(ids: { string }, id: string): boolean
		for _, item in ids do
			if item == id then
				return true
			end
		end
		return false
	end

	local function decodeOut(text: string): any
		local trimmed = text
		if string.sub(trimmed, -1) == "\n" then
			trimmed = string.sub(trimmed, 1, -2)
		end
		local line = string.match(trimmed, "\n([^\n]*)$") or trimmed
		return serde.decode("json", line)
	end

	local function runTool(program: string, args: { string }): (number, string, string)
		local full = { "run", t.root .. "/tools/" .. program }
		for _, arg in args do
			table.insert(full, arg)
		end
		local child = process.create("lune", full)
		local status = child:status()
		return status.code, child.stdout:readToEnd(), child.stderr:readToEnd()
	end

	local meshId = "rbxassetid://111"
	local meshTex = "rbxassetid://222"
	local colorMap = "rbxassetid://333"
	local normalMap = "rbxassetid://334"
	local roughMap = "rbxassetid://335"
	local metalMap = "rbxassetid://336"
	local decalTex = "rbxassetid://444"
	local decalNormal = "rbxassetid://445"
	local httpTex = "http://www.roblox.com/asset/?id=555"
	local httpId = "rbxassetid://555"
	local specialId = "rbxassetid://666"
	local specialTex = "rbxassetid://667"
	local soundId = "rbxassetid://777"
	local emitterTex = "rbxassetid://888"
	local expectedIds = {
		meshId,
		meshTex,
		colorMap,
		normalMap,
		roughMap,
		metalMap,
		decalTex,
		decalNormal,
		httpId,
		specialId,
		specialTex,
		soundId,
		emitterTex,
	}
	table.sort(expectedIds)

	local source = roblox.Instance.new("Model")
	source.Name = "Crate"
	source.WorldPivot = roblox.CFrame.new(80, 0, 0)
	source:SetAttribute(token .. "_MODEL", token .. "_MODEL")
	source:AddTag(token .. "_MODELTAG")

	local body = add("Part", source, "Body")
	body.Size = roblox.Vector3.new(4, 2, 4)
	body.CFrame = roblox.CFrame.new(1, 2, 3) * roblox.CFrame.Angles(0, math.rad(90), 0)
	body.Color = roblox.Color3.fromRGB(10, 20, 30)
	body.Material = roblox.Enum.Material.Wood
	body.MaterialVariant = "Studs"
	body.Transparency = 0.2
	body.Reflectance = 0.15
	body.Anchored = true
	body.CanCollide = false
	body.Shape = roblox.Enum.PartType.Cylinder
	body.CastShadow = false
	body.CanTouch = false
	body.CanQuery = false
	body.Massless = true
	body.RootPriority = 5
	body:SetAttribute(token .. "_ATTR", token .. "_ATTR")
	body:AddTag(token .. "_TAG")
	source.PrimaryPart = body

	local coded = add("Part", source, "require(" .. token .. "_NAME)")
	coded.Size = roblox.Vector3.new(9, 9, 9)
	local envName = add("Part", source, "getfenv")
	envName.Size = roblox.Vector3.new(8, 8, 8)
	local labeled = add("Part", source, "Tree (3)")
	labeled.Size = roblox.Vector3.new(7, 7, 7)

	local shell = add("MeshPart", source, "Shell")
	shell.Size = roblox.Vector3.new(3, 1, 2)
	shell.CFrame = roblox.CFrame.new(4, 1, 0)
	shell.MeshId = meshId
	shell.TextureID = meshTex
	shell.Anchored = true

	local skin = add("SurfaceAppearance", shell, "Skin")
	skin.Color = roblox.Color3.fromRGB(1, 2, 3)
	skin.ColorMap = colorMap
	skin.NormalMap = normalMap
	skin.RoughnessMap = roughMap
	skin.MetalnessMap = metalMap

	local payload = add("ModuleScript", shell, "Payload")
	payload.Source = "require(123) -- " .. token .. "_SOURCE\n"
	local hidden = add("Part", payload, "HiddenInScript")
	hidden.Size = roblox.Vector3.new(1, 2, 3)

	local wrap = add("Folder", source, "Wrap")
	local inner = add("Part", wrap, "Inner")
	inner.Size = roblox.Vector3.new(2, 2, 2)

	local mark = add("Decal", inner, "Mark")
	mark.Texture = decalTex
	mark.NormalMap = decalNormal
	mark.Face = roblox.Enum.NormalId.Top
	mark.Transparency = 0.2
	mark.Color3 = roblox.Color3.fromRGB(9, 8, 7)

	local grain = add("Texture", inner, "Grain")
	grain.Texture = httpTex
	grain.Face = roblox.Enum.NormalId.Right
	grain.StudsPerTileU = 4
	grain.StudsPerTileV = 6
	grain.OffsetStudsU = 9
	grain.OffsetStudsV = 8

	local fileMesh = add("SpecialMesh", inner, "File")
	fileMesh.MeshId = specialId
	fileMesh.TextureId = specialTex
	fileMesh.Scale = roblox.Vector3.new(2, 3, 4)
	fileMesh.Offset = roblox.Vector3.new(0, 1, 0)
	fileMesh.MeshType = roblox.Enum.MeshType.FileMesh
	fileMesh.VertexColor = roblox.Vector3.new(0.2, 0.3, 0.4)

	local peg = add("Attachment", inner, "Peg")
	peg.CFrame = roblox.CFrame.new(0, 1.5, 0)

	local hum = add("Sound", inner, "Hum")
	hum.SoundId = soundId
	hum.Volume = 0.35
	hum.Looped = true
	hum.PlaybackSpeed = 2

	local dust = add("ParticleEmitter", inner, "Dust")
	dust.Texture = emitterTex
	dust.Rate = 12
	dust.LightEmission = 0.8
	dust.Brightness = 4
	dust.Enabled = false
	dust.LockedToPart = true
	dust.SpreadAngle = roblox.Vector2.new(8, 9)
	dust.EmissionDirection = roblox.Enum.NormalId.Right
	dust.TimeScale = 3

	local clientHook = add("LocalScript", inner, "ClientHook")
	clientHook.Source = "require(123) -- " .. token .. "_SOURCE\n"
	local serverHook = add("Script", inner, "ServerHook")
	serverHook.Source = "require(123) -- " .. token .. "_SOURCE\n"
	local under = add("Part", serverHook, "UnderScript")
	add("Fire", inner, "Flame")
	add("Highlight", source, "Glow")

	local pack = add("PackageLink", source, "Pack")
	local packed = add("Part", pack, "Packed")
	local nested = add("Model", source, "Nested")
	local deep = add("Part", nested, "Deep")

	local outside = roblox.Instance.new("Part")
	outside.Name = "Outside"
	local good = add("WeldConstraint", source, "Good")
	good.Part0 = body
	good.Part1 = shell
	local bad = add("WeldConstraint", source, "Bad")
	bad.Part0 = body
	bad.Part1 = outside
	local oldWeld = add("Weld", source, "OldWeld")
	oldWeld.Part0 = body
	oldWeld.Part1 = shell
	add("ObjectValue", source, "Ref")

	local rebuilt, summary = Rebuild.rebuild(docOf(source))

	t.checkTrue(rebuilt ~= source, "rebuild returns a new model", "new", "same")
	t.checkTrue(rebuilt.Name == "Crate", "fresh model keeps a safe model name", "Crate", tostring(rebuilt.Name))
	t.checkTrue(rebuilt.PrimaryPart == nil, "primary part is not copied", "nil", tostring(rebuilt.PrimaryPart))
	local pivotOk, pivot = pcall(function()
		return rebuilt.WorldPivot
	end)
	local pivotCopied = pivotOk and typeof(pivot) == "CFrame" and math.abs(pivot.Position.X - 80) <= 1
	t.checkTrue(not pivotCopied, "model pivot is not copied", "not 80", tostring(pivot))
	t.checkTrue(attrCount(rebuilt) == 0, "model attributes are not copied", "0", tostring(attrCount(rebuilt)))
	t.checkTrue(#rebuilt:GetTags() == 0, "model tags are not copied", "0", tostring(#rebuilt:GetTags()))
	t.checkTrue(serverHook.Parent == inner, "source script stays in place", "inner", tostring(serverHook.Parent))
	t.checkTrue(under.Parent == serverHook, "source child stays under the script", "script", tostring(under.Parent))
	t.checkTrue(packed.Parent == pack, "source part stays under PackageLink", "link", tostring(packed.Parent))
	t.checkTrue(deep.Parent == nested, "source part stays under the nested model", "nested", tostring(deep.Parent))
	t.checkTrue(
		body:GetAttribute(token .. "_ATTR") == token .. "_ATTR",
		"source attribute stays",
		token,
		tostring(body:GetAttribute(token .. "_ATTR"))
	)

	t.checkTrue(summary.keptTotal == 18, "kept total", "18", tostring(summary.keptTotal))
	t.checkTrue(summary.droppedTotal == 12, "dropped total", "12", tostring(summary.droppedTotal))
	t.checkTrue(summary.kept.Part == 9, "kept parts", "9", tostring(summary.kept.Part))
	t.checkTrue(summary.kept.MeshPart == 1, "kept mesh", "1", tostring(summary.kept.MeshPart))
	t.checkTrue(summary.kept.SurfaceAppearance == 1, "kept surface", "1", tostring(summary.kept.SurfaceAppearance))
	t.checkTrue(summary.kept.Decal == 1, "kept decal", "1", tostring(summary.kept.Decal))
	t.checkTrue(summary.kept.Texture == 1, "kept texture", "1", tostring(summary.kept.Texture))
	t.checkTrue(summary.kept.SpecialMesh == 1, "kept special mesh", "1", tostring(summary.kept.SpecialMesh))
	t.checkTrue(summary.kept.Attachment == 1, "kept attachment", "1", tostring(summary.kept.Attachment))
	t.checkTrue(summary.kept.Sound == 1, "kept sound", "1", tostring(summary.kept.Sound))
	t.checkTrue(summary.kept.ParticleEmitter == 1, "kept emitter", "1", tostring(summary.kept.ParticleEmitter))
	t.checkTrue(summary.kept.WeldConstraint == 1, "kept weld", "1", tostring(summary.kept.WeldConstraint))
	t.checkTrue(summary.dropped.Model == 2, "dropped models", "2", tostring(summary.dropped.Model))
	t.checkTrue(summary.dropped.Script == 1, "dropped script", "1", tostring(summary.dropped.Script))
	t.checkTrue(summary.dropped.LocalScript == 1, "dropped local script", "1", tostring(summary.dropped.LocalScript))
	t.checkTrue(summary.dropped.ModuleScript == 1, "dropped module", "1", tostring(summary.dropped.ModuleScript))
	t.checkTrue(summary.dropped.PackageLink == 1, "dropped package link", "1", tostring(summary.dropped.PackageLink))
	t.checkTrue(summary.dropped.Folder == 1, "dropped folder", "1", tostring(summary.dropped.Folder))
	t.checkTrue(summary.dropped.Fire == 1, "dropped fire", "1", tostring(summary.dropped.Fire))
	t.checkTrue(summary.dropped.Highlight == 1, "dropped highlight", "1", tostring(summary.dropped.Highlight))
	t.checkTrue(summary.dropped.ObjectValue == 1, "dropped object value", "1", tostring(summary.dropped.ObjectValue))
	t.checkTrue(summary.dropped.Weld == 1, "dropped legacy weld", "1", tostring(summary.dropped.Weld))
	t.checkTrue(
		summary.dropped.WeldConstraint == 1,
		"dropped outside weld",
		"1",
		tostring(summary.dropped.WeldConstraint)
	)
	t.checkTrue(
		#summary.assetIds == #expectedIds,
		"asset id count",
		tostring(#expectedIds),
		tostring(#summary.assetIds)
	)
	for _, id in expectedIds do
		t.checkTrue(hasId(summary.assetIds, id), "asset id " .. id, "present", table.concat(summary.assetIds, ","))
	end

	local function absent(name: string)
		t.checkTrue(findNamed(rebuilt, name) == nil, "dropped " .. name, "absent", "present")
	end
	absent("Wrap")
	absent("Nested")
	absent("Glow")
	absent("Pack")
	absent("Payload")
	absent("ClientHook")
	absent("ServerHook")
	absent("Flame")
	absent("Bad")
	absent("OldWeld")
	absent("Ref")
	absent("Outside")
	absent("require(" .. token .. "_NAME)")
	absent("getfenv")
	t.checkTrue(scriptCount(rebuilt) == 0, "no scripts in the rebuild", "0", tostring(scriptCount(rebuilt)))
	t.checkTrue(classCount(rebuilt, "PackageLink") == 0, "no package link in the rebuild", "0", "present")
	t.checkTrue(classCount(rebuilt, "Fire") == 0, "no fire in the rebuild", "0", "present")
	t.checkTrue(classCount(rebuilt, "Folder") == 0, "no folder in the rebuild", "0", "present")
	t.checkTrue(classCount(rebuilt, "Weld") == 0, "no legacy weld in the rebuild", "0", "present")

	local outBody = findNamed(rebuilt, "Body")
	local outShell = findNamed(rebuilt, "Shell")
	local outInner = findNamed(rebuilt, "Inner")
	local outDeep = findNamed(rebuilt, "Deep")
	local outPacked = findNamed(rebuilt, "Packed")
	local outHidden = findNamed(rebuilt, "HiddenInScript")
	local outUnder = findNamed(rebuilt, "UnderScript")
	local outTree = findNamed(rebuilt, "Tree (3)")
	local outGood = findNamed(rebuilt, "Good")
	local renamedRequire = findCube(rebuilt, 9)
	local renamedEnv = findCube(rebuilt, 8)

	t.checkTrue(outBody ~= nil and outBody.Parent == rebuilt, "body stays under the model", "model", "missing")
	t.checkTrue(outShell ~= nil and outShell.Parent == rebuilt, "mesh stays under the model", "model", "missing")
	t.checkTrue(outInner ~= nil and outInner.Parent == rebuilt, "folder child lifts to the model", "model", "missing")
	t.checkTrue(
		outDeep ~= nil and outDeep.Parent == rebuilt,
		"nested model child lifts to the model",
		"model",
		"missing"
	)
	t.checkTrue(
		outPacked ~= nil and outPacked.Parent == rebuilt,
		"package child lifts to the model",
		"model",
		"missing"
	)
	t.checkTrue(outHidden ~= nil and outHidden.Parent == outShell, "script child lifts to the mesh", "mesh", "missing")
	t.checkTrue(outUnder ~= nil and outUnder.Parent == outInner, "script child lifts to the part", "part", "missing")
	t.checkTrue(outTree ~= nil and outTree.Parent == rebuilt, "label with parentheses is kept", "Tree (3)", "missing")
	t.checkTrue(renamedRequire ~= nil and renamedRequire.Name == "Part", "call-like name replaced", "Part", "missing")
	t.checkTrue(renamedEnv ~= nil and renamedEnv.Name == "Part_2", "getfenv name replaced", "Part_2", "missing")
	t.checkTrue(attrCount(outBody) == 0, "part attributes are not copied", "0", tostring(attrCount(outBody)))
	t.checkTrue(#outBody:GetTags() == 0, "part tags are not copied", "0", tostring(#outBody:GetTags()))

	t.checkTrue(vecNear(outBody.Size, body.Size), "size copied", "4, 2, 4", tostring(outBody.Size))
	t.checkTrue(cframesNear(outBody.CFrame, body.CFrame), "cframe copied", "rotated", tostring(outBody.CFrame))
	t.checkTrue(rgbNear(outBody.Color, 10, 20, 30), "color copied", "10,20,30", tostring(outBody.Color))
	t.checkTrue(outBody.Material == roblox.Enum.Material.Wood, "material copied", "Wood", tostring(outBody.Material))
	t.checkTrue(
		outBody.MaterialVariant == "Studs",
		"material variant copied",
		"Studs",
		tostring(outBody.MaterialVariant)
	)
	t.checkTrue(near(outBody.Transparency, 0.2), "transparency copied", "0.2", tostring(outBody.Transparency))
	t.checkTrue(near(outBody.Reflectance, 0.15), "reflectance copied", "0.15", tostring(outBody.Reflectance))
	t.checkTrue(outBody.Anchored == true, "anchored copied", "true", tostring(outBody.Anchored))
	t.checkTrue(outBody.CanCollide == false, "can collide copied", "false", tostring(outBody.CanCollide))
	t.checkTrue(outBody.Shape == roblox.Enum.PartType.Cylinder, "shape copied", "Cylinder", tostring(outBody.Shape))
	t.checkTrue(outBody.CastShadow == true, "cast shadow stays default", "true", tostring(outBody.CastShadow))
	t.checkTrue(outBody.CanTouch == true, "can touch stays default", "true", tostring(outBody.CanTouch))
	t.checkTrue(outBody.CanQuery == true, "can query stays default", "true", tostring(outBody.CanQuery))
	t.checkTrue(outBody.Massless == false, "massless stays default", "false", tostring(outBody.Massless))
	t.checkTrue(outBody.RootPriority == 0, "root priority stays default", "0", tostring(outBody.RootPriority))

	t.checkTrue(outShell.MeshId == meshId, "mesh id copied", meshId, tostring(outShell.MeshId))
	t.checkTrue(outShell.TextureID == meshTex, "mesh texture copied", meshTex, tostring(outShell.TextureID))
	local outSkin = outShell:FindFirstChild("Skin")
	t.checkTrue(outSkin ~= nil and outSkin.ColorMap == colorMap, "color map copied", colorMap, "missing")
	t.checkTrue(outSkin.NormalMap == normalMap, "normal map copied", normalMap, tostring(outSkin.NormalMap))
	t.checkTrue(outSkin.RoughnessMap == roughMap, "roughness map copied", roughMap, tostring(outSkin.RoughnessMap))
	t.checkTrue(outSkin.MetalnessMap == metalMap, "metalness map copied", metalMap, tostring(outSkin.MetalnessMap))
	t.checkTrue(rgbNear(outSkin.Color, 1, 2, 3), "surface color copied", "1,2,3", tostring(outSkin.Color))

	local outMark = outInner:FindFirstChild("Mark")
	t.checkTrue(outMark ~= nil and outMark.Parent == outInner, "decal stays on the part", "inner", "missing")
	t.checkTrue(outMark.Texture == decalTex, "decal texture copied", decalTex, tostring(outMark.Texture))
	t.checkTrue(outMark.NormalMap == decalNormal, "decal normal copied", decalNormal, tostring(outMark.NormalMap))
	t.checkTrue(outMark.Face == roblox.Enum.NormalId.Top, "decal face copied", "Top", tostring(outMark.Face))
	t.checkTrue(near(outMark.Transparency, 0.2), "decal transparency copied", "0.2", tostring(outMark.Transparency))
	t.checkTrue(rgbNear(outMark.Color3, 9, 8, 7), "decal color copied", "9,8,7", tostring(outMark.Color3))

	local outGrain = outInner:FindFirstChild("Grain")
	t.checkTrue(outGrain.Texture == httpTex, "tiled texture copied", httpTex, tostring(outGrain.Texture))
	t.checkTrue(outGrain.Face == roblox.Enum.NormalId.Right, "texture face copied", "Right", tostring(outGrain.Face))
	t.checkTrue(outGrain.StudsPerTileU == 4, "studs per tile U copied", "4", tostring(outGrain.StudsPerTileU))
	t.checkTrue(outGrain.StudsPerTileV == 6, "studs per tile V copied", "6", tostring(outGrain.StudsPerTileV))
	t.checkTrue(outGrain.OffsetStudsU == 0, "offset studs U stays default", "0", tostring(outGrain.OffsetStudsU))
	t.checkTrue(outGrain.OffsetStudsV == 0, "offset studs V stays default", "0", tostring(outGrain.OffsetStudsV))

	local outFile = outInner:FindFirstChild("File")
	t.checkTrue(outFile.MeshId == specialId, "special mesh id copied", specialId, tostring(outFile.MeshId))
	t.checkTrue(outFile.TextureId == specialTex, "special mesh texture copied", specialTex, tostring(outFile.TextureId))
	t.checkTrue(vecNear(outFile.Scale, fileMesh.Scale), "special mesh scale copied", "2, 3, 4", tostring(outFile.Scale))
	t.checkTrue(
		vecNear(outFile.Offset, fileMesh.Offset),
		"special mesh offset copied",
		"0, 1, 0",
		tostring(outFile.Offset)
	)
	t.checkTrue(
		outFile.MeshType == roblox.Enum.MeshType.FileMesh,
		"mesh type copied",
		"FileMesh",
		tostring(outFile.MeshType)
	)
	t.checkTrue(
		vecNear(outFile.VertexColor, roblox.Vector3.new(1, 1, 1)),
		"vertex color stays default",
		"1,1,1",
		tostring(outFile.VertexColor)
	)

	local outPeg = outInner:FindFirstChild("Peg")
	t.checkTrue(
		cframesNear(outPeg.CFrame, peg.CFrame),
		"attachment cframe copied",
		"0, 1.5, 0",
		tostring(outPeg.CFrame)
	)

	local outHum = outInner:FindFirstChild("Hum")
	t.checkTrue(outHum.SoundId == soundId, "sound id copied", soundId, tostring(outHum.SoundId))
	t.checkTrue(near(outHum.Volume, 0.35), "volume copied", "0.35", tostring(outHum.Volume))
	t.checkTrue(outHum.Looped == true, "looped copied", "true", tostring(outHum.Looped))
	t.checkTrue(outHum.PlaybackSpeed == 1, "playback speed stays default", "1", tostring(outHum.PlaybackSpeed))

	local outDust = outInner:FindFirstChild("Dust")
	t.checkTrue(outDust.Texture == emitterTex, "emitter texture copied", emitterTex, tostring(outDust.Texture))
	t.checkTrue(outDust.Rate == 12, "emitter rate copied", "12", tostring(outDust.Rate))
	t.checkTrue(near(outDust.LightEmission, 0.8), "emitter light copied", "0.8", tostring(outDust.LightEmission))
	t.checkTrue(outDust.Brightness == 4, "emitter brightness copied", "4", tostring(outDust.Brightness))
	t.checkTrue(outDust.Enabled == false, "emitter enabled copied", "false", tostring(outDust.Enabled))
	t.checkTrue(outDust.LockedToPart == true, "emitter lock copied", "true", tostring(outDust.LockedToPart))
	t.checkTrue(
		near(outDust.SpreadAngle.X, 8) and near(outDust.SpreadAngle.Y, 9),
		"emitter spread copied",
		"8, 9",
		tostring(outDust.SpreadAngle)
	)
	t.checkTrue(
		outDust.EmissionDirection == roblox.Enum.NormalId.Right,
		"emitter direction copied",
		"Right",
		tostring(outDust.EmissionDirection)
	)
	t.checkTrue(outDust.TimeScale == 1, "emitter time scale stays default", "1", tostring(outDust.TimeScale))

	t.checkTrue(outGood ~= nil and outGood.Parent == rebuilt, "inside weld is kept", "model", "missing")
	t.checkTrue(outGood.Part0 == outBody, "weld part0 is the copy", "body", tostring(outGood.Part0))
	t.checkTrue(outGood.Part1 == outShell, "weld part1 is the copy", "shell", tostring(outGood.Part1))

	local memoryReport = Scan.scan(docOf(rebuilt))
	t.checkTrue(memoryReport.clean, "in-memory rescan is clean", "clean", tostring(memoryReport.clean))
	t.checkTrue(#memoryReport.sounds == 1, "rescan lists the sound", "1", tostring(#memoryReport.sounds))

	local inPath = fixtureDir .. "/rebuild_in.rbxm"
	local outPath = fixtureDir .. "/rebuild_out.rbxm"
	Scan.savePath(docOf(source), inPath)
	local code, out, err = runTool("rebuild_asset", { inPath, outPath })
	t.checkTrue(code == 0, "rebuild exits 0", "0", tostring(code) .. " " .. err)
	local cliSummary = decodeOut(out)
	t.checkTrue(cliSummary.keptTotal == 18, "cli kept total", "18", tostring(cliSummary.keptTotal))
	t.checkTrue(cliSummary.dropped.PackageLink == 1, "cli dropped package link", "1", out)
	t.checkTrue(cliSummary.dropped.Script == 1, "cli dropped script", "1", out)
	t.checkTrue(cliSummary.kept.WeldConstraint == 1, "cli kept weld", "1", out)
	t.checkTrue(hasId(cliSummary.assetIds, httpId), "cli normalizes the http texture id", httpId, out)
	t.checkTrue(not hasId(cliSummary.assetIds, httpTex), "cli does not keep the raw url", "absent", out)

	local loaded = Scan.loadPath(outPath)
	local loadedRoot = loaded.roots[1]
	local loadedReport = Scan.scan(loaded)
	t.checkTrue(loadedReport.clean, "reloaded rebuild scans clean", "clean", tostring(loadedReport.clean))
	t.checkTrue(
		loadedReport.counts.Script == nil,
		"reloaded file has no script",
		"nil",
		tostring(loadedReport.counts.Script)
	)
	t.checkTrue(loadedReport.counts.PackageLink == nil, "reloaded file has no package link", "nil", "present")
	t.checkTrue(
		classCount(loadedRoot, "Part") == 9,
		"reloaded part count",
		"9",
		tostring(classCount(loadedRoot, "Part"))
	)
	local loadedBody = findNamed(loadedRoot, "Body")
	local loadedGood = findNamed(loadedRoot, "Good")
	t.checkTrue(
		loadedBody.MaterialVariant == "Studs",
		"variant survives the file",
		"Studs",
		tostring(loadedBody.MaterialVariant)
	)
	t.checkTrue(
		loadedBody.Shape == roblox.Enum.PartType.Cylinder,
		"shape survives the file",
		"Cylinder",
		tostring(loadedBody.Shape)
	)
	t.checkTrue(
		loadedBody.Anchored == true and loadedBody.CanCollide == false,
		"collision flags survive",
		"true/false",
		"wrong"
	)
	t.checkTrue(attrCount(loadedBody) == 0, "file has no copied attributes", "0", tostring(attrCount(loadedBody)))
	t.checkTrue(#loadedBody:GetTags() == 0, "file has no copied tags", "0", tostring(#loadedBody:GetTags()))
	t.checkTrue(
		loadedGood ~= nil and loadedGood.Part0 ~= nil and loadedGood.Part0.Name == "Body",
		"saved weld keeps part0",
		"Body",
		tostring(loadedGood and loadedGood.Part0)
	)
	t.checkTrue(
		loadedGood.Part1 ~= nil and loadedGood.Part1.Name == "Shell",
		"saved weld keeps part1",
		"Shell",
		tostring(loadedGood.Part1)
	)
	t.checkTrue(findNamed(loadedRoot, "Bad") == nil, "outside weld is not in the file", "absent", "present")
	t.checkTrue(
		findNamed(loadedRoot, "HiddenInScript").Parent.Name == "Shell",
		"lifted part survives the file",
		"Shell",
		"missing"
	)
	t.checkTrue(
		findNamed(loadedRoot, "UnderScript").Parent.Name == "Inner",
		"inner lift survives the file",
		"Inner",
		"missing"
	)
	t.checkTrue(findNamed(loadedRoot, "Deep").Parent == loadedRoot, "nested lift survives the file", "model", "missing")

	local bytes = fs.readFile(outPath)
	t.checkTrue(string.find(bytes, token, 1, true) == nil, "rebuilt file has no backdoor token", "absent", "present")
	t.checkTrue(string.find(bytes, "getfenv", 1, true) == nil, "rebuilt file has no getfenv name", "absent", "present")
	t.checkTrue(
		string.find(bytes, "require(123)", 1, true) == nil,
		"rebuilt file has no script source",
		"absent",
		"present"
	)
	t.checkTrue(
		string.find(bytes, "PackageLink", 1, true) == nil,
		"rebuilt file has no package link class",
		"absent",
		"present"
	)

	local scanCode, scanOut, scanErr = runTool("scan_asset", { outPath, fixtureDir .. "/reports/rebuild.txt" })
	t.checkTrue(scanCode == 0, "rescan of the rebuild exits 0", "0", tostring(scanCode) .. " " .. scanErr)
	local scanSummary = decodeOut(scanOut)
	t.checkTrue(scanSummary.clean == true, "rescan json is clean", "true", scanOut)
	t.checkTrue(scanSummary.findingCount == 0, "rescan has no findings", "0", tostring(scanSummary.findingCount))

	local emptySource = roblox.Instance.new("Model")
	emptySource.Name = "OnlyScript"
	local emptyScript = add("Script", emptySource, "Only")
	emptyScript.Source = "require(123) -- " .. token .. "_EMPTY\n"
	local emptyIn = fixtureDir .. "/rebuild_empty_in.rbxm"
	local emptyOut = fixtureDir .. "/rebuild_empty.rbxm"
	Scan.savePath(docOf(emptySource), emptyIn)
	local emptyCode, emptyText, emptyErr = runTool("rebuild_asset", { emptyIn, emptyOut })
	t.checkTrue(emptyCode == 1, "nothing kept exits 1", "1", tostring(emptyCode) .. " " .. emptyErr)
	local emptySummary = decodeOut(emptyText)
	t.checkTrue(emptySummary.keptTotal == 0, "empty kept total", "0", tostring(emptySummary.keptTotal))
	t.checkTrue(emptySummary.dropped.Script == 1, "empty drops the script", "1", emptyText)
	t.checkTrue(
		string.find(emptyText, '"assetIds":[]', 1, true) ~= nil,
		"empty asset ids stay an array",
		"[]",
		emptyText
	)
	t.checkTrue(fs.isFile(emptyOut), "empty rebuild still writes", "file", emptyOut)
	local emptyLoaded = Scan.scan(Scan.loadPath(emptyOut))
	t.checkTrue(emptyLoaded.clean, "empty rebuild scans clean", "clean", tostring(emptyLoaded.clean))
	t.checkTrue(
		emptyLoaded.counts.Script == nil,
		"empty rebuild has no script",
		"nil",
		tostring(emptyLoaded.counts.Script)
	)
	t.checkTrue(
		string.find(fs.readFile(emptyOut), token .. "_EMPTY", 1, true) == nil,
		"empty rebuild drops the source text",
		"absent",
		"present"
	)

	local usageCode = runTool("rebuild_asset", {})
	t.checkTrue(usageCode == 1, "rebuild usage exits 1", "1", tostring(usageCode))
	local badExt = runTool("rebuild_asset", { inPath, fixtureDir .. "/rebuild_out.txt" })
	t.checkTrue(badExt == 1, "rebuild rejects a text output", "1", tostring(badExt))
	local missingCode = runTool("rebuild_asset", { fixtureDir .. "/missing.rbxm", outPath })
	t.checkTrue(missingCode == 1, "missing rebuild input exits 1", "1", tostring(missingCode))

	local codedModel = roblox.Instance.new("Model")
	codedModel.Name = "loadstring()"
	add("Part", codedModel, "Keep")
	local renamedModel = Rebuild.rebuild(docOf(codedModel))
	t.checkTrue(
		renamedModel.Name == "Rebuilt",
		"code-like model name is replaced",
		"Rebuilt",
		tostring(renamedModel.Name)
	)
	t.checkTrue(findNamed(renamedModel, "Keep") ~= nil, "kept part remains", "Keep", "missing")

	local left = roblox.Instance.new("Part")
	left.Name = "Left"
	local right = roblox.Instance.new("Part")
	right.Name = "Right"
	local pair, pairSummary = Rebuild.rebuild({
		format = "model",
		xml = false,
		roots = { left, right },
		place = nil,
	})
	t.checkTrue(pair.Name == "Rebuilt", "multiple roots use Rebuilt", "Rebuilt", tostring(pair.Name))
	t.checkTrue(
		pair:FindFirstChild("Left") ~= nil and pair:FindFirstChild("Right") ~= nil,
		"both roots are kept",
		"both",
		"missing"
	)
	t.checkTrue(pairSummary.keptTotal == 2, "two roots kept", "2", tostring(pairSummary.keptTotal))
	t.checkTrue(pairSummary.droppedTotal == 0, "two roots drop nothing", "0", tostring(pairSummary.droppedTotal))
	t.checkTrue(
		keyCount(pairSummary.dropped) == 0,
		"dropped map stays empty",
		"0",
		tostring(keyCount(pairSummary.dropped))
	)
	t.checkTrue(#pairSummary.assetIds == 0, "two roots reference no assets", "0", tostring(#pairSummary.assetIds))

	local place = roblox.Instance.new("DataModel")
	local workspace = place:GetService("Workspace")
	local placed = add("Part", workspace, "Placed")
	placed.Size = roblox.Vector3.new(2, 2, 2)
	local placeScript = add("Script", workspace, "PlaceHook")
	placeScript.Source = "require(55)\n"
	local placeModel, placeSummary = Rebuild.rebuild({
		format = "place",
		xml = false,
		roots = {},
		place = place,
	})
	t.checkTrue(placeModel.Name == "Rebuilt", "place rebuild is named Rebuilt", "Rebuilt", tostring(placeModel.Name))
	t.checkTrue(findNamed(placeModel, "Placed") ~= nil, "place part is kept", "Placed", "missing")
	t.checkTrue(findNamed(placeModel, "PlaceHook") == nil, "place script is dropped", "absent", "present")
	t.checkTrue(placeSummary.kept.Part == 1, "place kept the part", "1", tostring(placeSummary.kept.Part))
	t.checkTrue(
		placeSummary.dropped.Script == 1,
		"place dropped the script",
		"1",
		tostring(placeSummary.dropped.Script)
	)
	t.checkTrue(scriptCount(placeModel) == 0, "place rebuild has no scripts", "0", tostring(scriptCount(placeModel)))
	local placeReport = Scan.scan(docOf(placeModel))
	t.checkTrue(placeReport.clean, "place rebuild scans clean", "clean", tostring(placeReport.clean))
end
