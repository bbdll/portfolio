--!strict

-- Part and model helpers. Every static part is anchored. Neon faces stay at or under 4 studs².

local roblox = require("@lune/roblox")

local Dom = {}

-- any: @lune/roblox instances are reflection-backed and are not Studio types.
export type Inst = any

export type Paint = {
	color: any,
	material: any,
	variant: string?,
	transparency: number?,
	reflectance: number?,
	collide: boolean?,
	query: boolean?,
	shadow: boolean?,
}

local PLASTIC = roblox.Enum.Material.Plastic
local NEON = roblox.Enum.Material.Neon
local SMOOTH = roblox.Enum.SurfaceType.Smooth

function Dom.rgb(r: number, g: number, b: number)
	return roblox.Color3.fromRGB(r, g, b)
end

function Dom.v3(x: number, y: number, z: number)
	return roblox.Vector3.new(x, y, z)
end

function Dom.cf(x: number, y: number, z: number)
	return roblox.CFrame.new(x, y, z)
end

-- LookVector points at the target. Used for DockSpawn, LakeStart, and the thumbnail camera.
function Dom.look(x: number, y: number, z: number, tx: number, ty: number, tz: number)
	return roblox.CFrame.lookAt(Dom.v3(x, y, z), Dom.v3(tx, ty, tz))
end

function Dom.plastic(color: any, variant: string, collide: boolean?): Paint
	return {
		color = color,
		material = PLASTIC,
		variant = variant,
		collide = collide == true,
		query = collide == true,
		shadow = true,
	}
end

function Dom.neon(color: any): Paint
	return {
		color = color,
		material = NEON,
		collide = false,
		query = false,
		shadow = false,
	}
end

function Dom.folder(name: string, parent: Inst?): Inst
	local folder = roblox.Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

-- Automatic LOD. StreamingMesh needs an impostor mesh these part models do not have.
function Dom.model(name: string, parent: Inst?): Inst
	local model = roblox.Instance.new("Model")
	model.Name = name
	model.LevelOfDetail = roblox.Enum.ModelLevelOfDetail.Automatic
	model.Parent = parent
	return model
end

local function faceArea(size: any): number
	return math.max(size.X * size.Y, size.X * size.Z, size.Y * size.Z)
end

-- Creates an anchored part. Neon thicker than 0.4 or with a face over 4 studs² errors.
function Dom.part(className: string, parent: Inst, name: string, size: any, cf: any, paint: Paint): Inst
	if paint.material == NEON then
		local thin = math.min(size.X, size.Y, size.Z)
		local area = faceArea(size)
		-- Float32 sizes land a hair over the literal 0.4. 0.401 still rejects a 0.5 stud bulb.
		if thin > 0.401 or area > 4 then
			error(string.format("neon %s is %.2f thick with face %.2f", name, thin, area))
		end
	end
	local part = roblox.Instance.new(className)
	part.Name = name
	part.Size = size
	part.CFrame = cf
	-- Lune leaves Position empty when only CFrame is assigned. Studio still reads CFrame.
	part.Position = cf.Position
	part.Anchored = true
	part.TopSurface = SMOOTH
	part.BottomSurface = SMOOTH
	part.Material = paint.material
	part.Color = paint.color
	if paint.variant ~= nil then
		part.MaterialVariant = paint.variant
	end
	part.Transparency = paint.transparency or 0
	part.Reflectance = paint.reflectance or 0
	local collide = paint.collide == true
	part.CanCollide = collide
	part.CanQuery = if paint.query == nil then collide else paint.query
	part.CanTouch = false
	part.CastShadow = if paint.shadow == nil then true else paint.shadow
	-- Block parts are already a box. MeshParts (the later hub FBX) stay Box too.
	if className == "MeshPart" then
		part.CollisionFidelity = roblox.Enum.CollisionFidelity.Box
	end
	part.Parent = parent
	return part
end

function Dom.tag(part: Inst, name: string)
	part:AddTag(name)
end

function Dom.block(
	parent: Inst,
	name: string,
	sx: number,
	sy: number,
	sz: number,
	x: number,
	y: number,
	z: number,
	paint: Paint,
	yaw: number?
): Inst
	local cf = Dom.cf(x, y, z)
	if yaw ~= nil and yaw ~= 0 then
		cf *= roblox.CFrame.Angles(0, math.rad(yaw), 0)
	end
	return Dom.part("Part", parent, name, Dom.v3(sx, sy, sz), cf, paint)
end

-- Thin bar from `a` to `b`. Length runs along the bar. Thickness is the other two axes.
function Dom.bar(
	parent: Inst,
	name: string,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	thick: number,
	paint: Paint
): Inst
	local dx = bx - ax
	local dy = by - ay
	local dz = bz - az
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	local mx = (ax + bx) / 2
	local my = (ay + by) / 2
	local mz = (az + bz) / 2
	local cf = roblox.CFrame.lookAt(Dom.v3(mx, my, mz), Dom.v3(bx, by, bz))
	return Dom.part("Part", parent, name, Dom.v3(thick, thick, length), cf, paint)
end

function Dom.invisible(parent: Inst, name: string, sx: number, sy: number, sz: number, cf: any, collide: boolean?): Inst
	local paint: Paint = {
		color = roblox.Color3.fromRGB(255, 255, 255),
		material = PLASTIC,
		variant = "Stud_Universal",
		transparency = 1,
		collide = collide == true,
		query = collide == true,
		shadow = false,
	}
	return Dom.part("Part", parent, name, Dom.v3(sx, sy, sz), cf, paint)
end

-- Invisible floor. CanCollide catches a character; CanQuery stays off so throws do not hit it.
function Dom.safety(parent: Inst, name: string, sx: number, sy: number, sz: number, cf: any): Inst
	local paint: Paint = {
		color = roblox.Color3.fromRGB(255, 255, 255),
		material = PLASTIC,
		variant = "Stud_Universal",
		transparency = 1,
		collide = true,
		query = false,
		shadow = false,
	}
	return Dom.part("Part", parent, name, Dom.v3(sx, sy, sz), cf, paint)
end

-- Lune's binary writer does not keep WorldPivot (reading it after deserialize errors
-- "missing default value"). PrimaryPart is the pivot that survives the rbxm.
function Dom.pivot(model: Inst, x: number, y: number, z: number)
	local marker = Dom.invisible(model, "Pivot", 1, 1, 1, Dom.cf(x, y, z), false)
	model.PrimaryPart = marker
	model.WorldPivot = Dom.cf(x, y, z)
end

-- Lune models have no PivotTo. Move every part so `model.WorldPivot` lands on `target`.
function Dom.pivotTo(model: Inst, target: any)
	local delta = target * model.WorldPivot:Inverse()
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			local nextCf = delta * desc.CFrame
			desc.CFrame = nextCf
			desc.Position = nextCf.Position
		end
	end
	model.WorldPivot = target
end

function Dom.countParts(root: Inst): number
	local count = if root:IsA("BasePart") then 1 else 0
	for _, desc in root:GetDescendants() do
		if desc:IsA("BasePart") then
			count += 1
		end
	end
	return count
end

return Dom
