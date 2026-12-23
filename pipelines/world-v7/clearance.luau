--!strict
-- Trim decorative boxes where two outward-facing surfaces compete for the same pixels.
-- Work in local axes, so sloping roofs and rotated ornaments get the same clearance.
local Dom = require("../dom")
local gap = 0.062
local neon = require("@lune/roblox").Enum.Material.Neon

type Face = { p: any, u: any, v: any, w: number, h: number, distance: number }
local function overlaps(a: Face, b: Face): boolean
	local delta = b.p - a.p
	local function apart(axis: any)
		local span = a.w * math.abs(a.u:Dot(axis))
			+ a.h * math.abs(a.v:Dot(axis))
			+ b.w * math.abs(b.u:Dot(axis))
			+ b.h * math.abs(b.v:Dot(axis))
		return math.abs(delta:Dot(axis)) >= span - 0.001
	end
	return not (apart(a.u) or apart(a.v) or apart(b.u) or apart(b.v))
end

return function(map: Dom.Inst, verifyOnly: boolean?)
	local planes: { [string]: { [number]: { Face } } } = {}
	local parts = {}
	for serial, p in map:GetDescendants() do
		if not p:IsA("BasePart") or (p.Transparency >= 1 and p:GetAttribute("NightTransparency") == nil) then
			continue
		end
		local fixed = p.CanCollide
			or p:GetAttribute("Layer")
			or p.Name == "Pane"
			or p.Name == "Glyph"
			or p.Name == "Water"
			or p:GetAttribute("LakeId")
			or p.Name == "Boundary"
			or p.Name == "Obsidian"
		local s = p.Size
		table.insert(parts, {
			part = p,
			fixed = fixed,
			priority = if fixed then math.huge else s.X * s.Y + s.Y * s.Z + s.Z * s.X,
			serial = serial,
		})
	end
	table.sort(parts, function(a, b)
		if a.priority == b.priority then
			return a.serial < b.serial
		end
		return a.priority > b.priority
	end)
	for _, entry in parts do
		local p = entry.part
		local f = p.CFrame
		local axes = { f.RightVector, f.UpVector, -f.LookVector }
		local half = { p.Size.X / 2, p.Size.Y / 2, p.Size.Z / 2 }
		local center = f.Position
		for i, axis in axes do
			local j, k = i % 3 + 1, (i + 1) % 3 + 1
			for _, side in { -1, 1 } do
				local normal = axis * side
				local key = string.format(
					"%d/%d/%d",
					math.round(normal.X * 1000),
					math.round(normal.Y * 1000),
					math.round(normal.Z * 1000)
				)
				planes[key] = planes[key] or {}
				local group = planes[key]
				local face: Face = {
					p = center,
					u = axes[j],
					v = axes[k],
					w = half[j],
					h = half[k],
					distance = center:Dot(normal) + half[i],
				}
				local original = face.distance
				local bin = math.floor(original * 4)
				if verifyOnly or not entry.fixed then
					-- Move just the affected face. Thin details can grow if an inset would erase them.
					local candidates = {}
					for n = bin - 2, bin + 2 do
						local bucket = group[n]
						if not bucket then
							continue
						end
						for _, other in bucket do
							if math.abs(other.distance - original) < 0.45 and overlaps(face, other) then
								if verifyOnly then
									assert(
										math.abs(other.distance - original) >= 0.06,
										"Coplanar detail at " .. p:GetFullName()
									)
								else
									table.insert(candidates, other.distance)
								end
							end
						end
					end
					if #candidates > 0 then
						table.sort(candidates)
						local inner, outer = original, original
						for index, distance in candidates do
							if math.abs(outer - distance) < gap then
								outer = distance + gap
							end
							local back = candidates[#candidates + 1 - index]
							if math.abs(inner - back) < gap then
								inner = back - gap
							end
						end
						local shrink = original - inner
						if shrink < math.min(0.38, 2 * half[i] - 0.05) then
							face.distance = inner
						elseif p.Material ~= neon and outer - original < 0.25 then
							face.distance = outer
						end
					end
					local inset = (original - face.distance) * 0.5
					half[i] -= inset
					center -= normal * inset
				end
				local slot = math.floor(face.distance * 4)
				group[slot] = group[slot] or {}
				table.insert(group[slot], face)
			end
		end
		if half[1] * 2 ~= p.Size.X or half[2] * 2 ~= p.Size.Y or half[3] * 2 ~= p.Size.Z then
			p.Size = Dom.v3(2 * half[1], 2 * half[2], 2 * half[3])
			p.CFrame = f.Rotation + center
			p.Position = center
		end
	end
end
