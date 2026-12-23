--!strict

-- Client builder for Divine pet effects (Config/DivineVfx). Rings, orbs and motes are handle adornments on the
-- pet root, so they cost no parts and follow the pet for free. Aura, trail, light and crest hang off the root too.
-- Every instance is tracked and removed by destroy(); the reveal pillar cleans itself up.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local DivineVfx = require(game:GetService("ReplicatedStorage").Shared.Config.DivineVfx)

export type Handle = {
	step: (now: number, distance: number, full: boolean) -> (),
	destroy: () -> (),
}

local DivineFx = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local function seq2(a: string, b: string): ColorSequence
	return ColorSequence.new(hex(a), hex(b))
end

function DivineFx.attach(root: BasePart, key: string, reduced: boolean, low: boolean): Handle
	local look = DivineVfx.look(key)
	local made: { Instance } = {}
	local function keep<T>(inst: T & Instance): T
		table.insert(made, inst)
		return inst
	end

	local rings: { { adorn: CylinderHandleAdornment, ring: DivineVfx.Ring } } = {}
	local orbs: { { adorn: SphereHandleAdornment, ring: DivineVfx.Ring, k: number } } = {}
	for _, ring in look.rings do
		local band = keep(Instance.new("CylinderHandleAdornment"))
		band.Name = "DivineRing"
		band.Adornee = root
		band.Radius = ring.radius
		band.InnerRadius = ring.radius - ring.width
		band.Height = ring.width
		band.Color3 = hex(ring.color)
		band.Transparency = 0.12
		band.ZIndex = 1
		band.Parent = root
		table.insert(rings, { adorn = band, ring = ring })
		for k = 1, ring.orbs do
			local orb = keep(Instance.new("SphereHandleAdornment"))
			orb.Name = "DivineOrb"
			orb.Adornee = root
			orb.Radius = ring.orbSize
			orb.Color3 = hex(ring.orbColor)
			orb.Transparency = 0
			orb.Parent = root
			table.insert(orbs, { adorn = orb, ring = ring, k = k })
		end
	end
	local motes: { SphereHandleAdornment } = {}
	for k = 1, look.motes.count do
		local mote = keep(Instance.new("SphereHandleAdornment"))
		mote.Name = "DivineMote"
		mote.Adornee = root
		mote.Radius = look.motes.size
		mote.Color3 = hex(if k % 2 == 0 then look.motes.color2 else look.motes.color)
		mote.Transparency = 0.1
		mote.Parent = root
		table.insert(motes, mote)
	end

	local center = keep(Instance.new("Attachment"))
	center.Name = "DivineCenter"
	center.Position = Vector3.new(0, look.lift, 0)
	center.Parent = root
	local aura = keep(Instance.new("ParticleEmitter"))
	aura.Name = "DivineAura"
	aura.Texture = SPARKLE
	aura.Color = seq2(look.aura.color, look.aura.color2)
	aura.LightEmission = 1
	aura.LightInfluence = 0
	aura.Rate = look.aura.rate * (if low then DivineVfx.liteRateScale else 1)
	aura.Lifetime = NumberRange.new(look.aura.lifetime * 0.7, look.aura.lifetime)
	aura.Speed = NumberRange.new(0.4, 1.2)
	aura.SpreadAngle = Vector2.new(180, 180)
	aura.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, look.aura.size),
		NumberSequenceKeypoint.new(1, 0),
	})
	aura.Transparency = NumberSequence.new(0.1, 1)
	aura.Rotation = NumberRange.new(0, 360)
	aura.RotSpeed = NumberRange.new(-60, 60)
	aura.Acceleration = Vector3.new(0, 0.8, 0)
	aura.Parent = center

	local a0 = keep(Instance.new("Attachment"))
	a0.Name = "DivineTrail0"
	a0.Position = Vector3.new(0, look.lift + look.trail.width * 0.5, 0)
	a0.Parent = root
	local a1 = keep(Instance.new("Attachment"))
	a1.Name = "DivineTrail1"
	a1.Position = Vector3.new(0, look.lift - look.trail.width * 0.5, 0)
	a1.Parent = root
	local trail = keep(Instance.new("Trail"))
	trail.Name = "DivineTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = seq2(look.trail.color, look.trail.color2)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Lifetime = look.trail.lifetime
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.FaceCamera = true
	trail.MinLength = 0.05
	trail.Parent = root

	local light = keep(Instance.new("PointLight"))
	light.Name = "DivineLight"
	light.Color = hex(look.light.color)
	light.Range = look.light.range
	light.Brightness = look.light.brightness
	light.Shadows = false
	light.Parent = root

	local crest = keep(Instance.new("BillboardGui"))
	crest.Name = "DivineCrest"
	crest.Adornee = root
	crest.Size = UDim2.fromOffset(120, 26)
	crest.StudsOffset = Vector3.new(0, look.lift + 3.4, 0)
	crest.MaxDistance = DivineVfx.cullStuds
	crest.LightInfluence = 0
	crest.AlwaysOnTop = false
	crest.Parent = root
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = look.crest.text
	label.TextColor3 = Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Parent = label
	label.Parent = crest
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, hex(look.crest.color)),
		ColorSequenceKeypoint.new(0.5, hex(look.crest.color2)),
		ColorSequenceKeypoint.new(1, hex(look.crest.color)),
	})
	shine.Parent = label

	local fullOn = true
	local shown = true
	local alive = true

	local function setFull(on: boolean)
		if on == fullOn then
			return
		end
		fullOn = on
		aura.Enabled = on
		trail.Enabled = on
		light.Enabled = on
		for _, mote in motes do
			mote.Visible = on
		end
	end

	local function setShown(on: boolean)
		if on == shown then
			return
		end
		shown = on
		for _, row in rings do
			row.adorn.Visible = on
		end
		for _, row in orbs do
			row.adorn.Visible = on
		end
		crest.Enabled = on
		if not on then
			setFull(false)
		end
	end

	local handle: Handle = {
		step = function(now: number, distance: number, full: boolean)
			if not alive then
				return
			end
			local visible = distance == distance and distance <= DivineVfx.cullStuds
			setShown(visible)
			if not visible then
				return
			end
			setFull(full)
			for _, row in rings do
				row.adorn.CFrame = DivineVfx.ringFrame(row.ring, look.lift, now)
			end
			for _, row in orbs do
				row.adorn.CFrame = DivineVfx.orbFrame(row.ring, look.lift, now, row.k)
			end
			if fullOn then
				for k, mote in motes do
					mote.CFrame = CFrame.new(DivineVfx.moteOffset(look.motes, now, k) + Vector3.new(0, look.lift, 0))
				end
				light.Brightness = DivineVfx.lightPulse(look, now, reduced)
			end
			if not reduced then
				shine.Offset = Vector2.new(math.sin(now * 1.4) * 0.6, 0)
			end
		end,
		destroy = function()
			if not alive then
				return
			end
			alive = false
			for i = #made, 1, -1 do
				made[i]:Destroy()
			end
			table.clear(made)
			table.clear(rings)
			table.clear(orbs)
			table.clear(motes)
		end,
	}
	return handle
end

-- Flat glowing ring that grows from the base and fades.
local function shockwave(anchor: BasePart, color: Color3, radius: number, seconds: number)
	local band = Instance.new("CylinderHandleAdornment")
	band.Adornee = anchor
	band.CFrame = CFrame.Angles(math.rad(90), 0, 0)
	band.Radius = 1
	band.InnerRadius = 0.4
	band.Height = 0.3
	band.Color3 = color
	band.Transparency = 0.05
	band.Parent = anchor
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(band, info, { Radius = radius, InnerRadius = radius - 1.2, Transparency = 1 }):Play()
end

-- Starlight pillar at a point: outer teal-gold column, white core, shockwave rings and a gold burst.
-- Built on one invisible anchored part that Debris removes; nothing outlives it.
function DivineFx.skyBeam(at: Vector3, key: string, reduced: boolean, low: boolean)
	local r = DivineVfx.reveal
	local plan = DivineVfx.revealPlan(reduced, low)
	local look = DivineVfx.look(key)
	local anchor = Instance.new("Part")
	anchor.Name = "DivinePillar"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new(at)
	anchor.Parent = Workspace
	Debris:AddItem(anchor, plan.beamSec + r.shockSec + 1)

	local up = CFrame.new(0, r.beamHeight * 0.5, 0) * CFrame.Angles(math.rad(90), 0, 0)
	local column = Instance.new("CylinderHandleAdornment")
	column.Adornee = anchor
	column.CFrame = up
	column.Height = r.beamHeight
	column.Radius = 0.2
	column.Color3 = hex(look.rings[1].color)
	column.Transparency = 0.35
	column.Parent = anchor
	local core = Instance.new("CylinderHandleAdornment")
	core.Adornee = anchor
	core.CFrame = up
	core.Height = r.beamHeight
	core.Radius = 0.1
	core.Color3 = hex(DivineVfx.palette.starlight)
	core.Transparency = 0.05
	core.Parent = anchor
	local open = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(column, open, { Radius = r.beamRadius }):Play()
	TweenService:Create(core, open, { Radius = r.coreRadius }):Play()
	task.delay(plan.beamSec - 0.8, function()
		local fade = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(column, fade, { Radius = 0.1, Transparency = 1 }):Play()
		TweenService:Create(core, fade, { Radius = 0.05, Transparency = 1 }):Play()
	end)

	local colors = { hex(DivineVfx.palette.gold), hex(DivineVfx.palette.teal), hex(DivineVfx.palette.starlight) }
	for i = 1, plan.shockwaves do
		task.delay((i - 1) * r.shockGap, shockwave, anchor, colors[(i - 1) % #colors + 1], r.shockRadius, r.shockSec)
	end

	if plan.flash then
		local glow = Instance.new("PointLight")
		glow.Color = hex(DivineVfx.palette.gold)
		glow.Range = 40
		glow.Brightness = 4
		glow.Shadows = false
		glow.Parent = anchor
		TweenService:Create(glow, TweenInfo.new(plan.beamSec), { Brightness = 0 }):Play()
	end

	local spot = Instance.new("Attachment")
	spot.Position = Vector3.new(0, 2, 0)
	spot.Parent = anchor
	local burst = Instance.new("ParticleEmitter")
	burst.Texture = SPARKLE
	burst.Enabled = false
	burst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, hex(DivineVfx.palette.starlight)),
		ColorSequenceKeypoint.new(0.5, hex(DivineVfx.palette.gold)),
		ColorSequenceKeypoint.new(1, hex(DivineVfx.palette.teal)),
	})
	burst.LightEmission = 1
	burst.LightInfluence = 0
	burst.Lifetime = NumberRange.new(1.2, 2.2)
	burst.Speed = NumberRange.new(14, 30)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Drag = 3
	burst.Acceleration = Vector3.new(0, 4, 0)
	burst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	burst.Rotation = NumberRange.new(0, 360)
	burst.Parent = spot
	burst:Emit(plan.burst)
end

-- Reveal card dress-up for Divine: rotating gold-teal-violet stroke, moving sheen across the card, crest line.
-- Everything is parented to the card, so the card's own Destroy cleans it up.
function DivineFx.dressCard(card: Frame, stroke: UIStroke, reduced: boolean)
	local p = DivineVfx.palette
	local ring = Instance.new("UIGradient")
	ring.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, hex(p.gold)),
		ColorSequenceKeypoint.new(0.35, hex(p.starlight)),
		ColorSequenceKeypoint.new(0.65, hex(p.teal)),
		ColorSequenceKeypoint.new(1, hex(p.violet)),
	})
	ring.Parent = stroke
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 6
	local sheen = Instance.new("UIGradient")
	sheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("0B0A10")),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex("2A2418")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("0B0A10")),
	})
	sheen.Rotation = 20
	sheen.Offset = Vector2.new(-1, 0)
	sheen.Parent = card
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	if reduced then
		sheen.Offset = Vector2.new(0, 0)
		return
	end
	local spin = TweenInfo.new(2.4, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1)
	TweenService:Create(ring, spin, { Rotation = 360 }):Play()
	local sweep =
		TweenInfo.new(DivineVfx.reveal.shimmerSec, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(sheen, sweep, { Offset = Vector2.new(1, 0) }):Play()
end

return DivineFx
