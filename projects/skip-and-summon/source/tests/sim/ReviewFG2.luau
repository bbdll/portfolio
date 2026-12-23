--!strict

-- F_G2 regressions: ragdoll restore, grab priority, particle cap, lights, punch, meter, true form.

-- any: runner harness
return function(t: any)
	local Vfx = t.load("common/shared/Config/Vfx.luau")
	local GorePlan = t.load("common/client/Util/GorePlan.luau")
	local MeterView = t.load("common/client/Util/MeterView.luau")
	local CameraPlan = t.load("common/client/Util/CameraPlan.luau")
	local TrueFormParts = t.load("common/client/Util/TrueFormParts.luau")

	local flags = {
		requiresNeck = true,
		breakJointsOnDeath = true,
		platformStand = false,
		state = "Running",
	}
	local motors = {
		{ name = "Root", enabled = true, alive = true },
		{ name = "RootJoint", enabled = true, alive = true },
		{ name = "Neck", enabled = true, alive = true },
		{ name = "RightShoulder", enabled = false, alive = true },
		{ name = "LeftHip", enabled = true, alive = false },
	}

	type MotorOut = {
		name: string,
		enabled: boolean,
		socket: boolean,
	}

	local function named(list: { MotorOut }, name: string): MotorOut?
		for _, row in list do
			if row.name == name then
				return row
			end
		end
		return nil
	end

	local function on(row: MotorOut?): boolean
		if row == nil then
			return false
		end
		return row.enabled
	end

	local function socket(row: MotorOut?): boolean
		if row == nil then
			return false
		end
		return row.socket
	end

	local early = GorePlan.ragdoll(motors, flags, 300, 300, 100)
	local root = named(early.motors, "Root")
	local joint = named(early.motors, "RootJoint")
	local neck = named(early.motors, "Neck")
	local shoulder = named(early.motors, "RightShoulder")
	t.assertEq(on(root), true, "the root motor stays enabled at the toss")
	t.assertEq(socket(root), false, "the root motor is not swapped for a socket")
	t.assertEq(on(joint), true, "the R6 root joint stays enabled")
	t.assertEq(socket(joint), false, "the R6 root joint is not swapped")
	t.assertEq(on(neck), true, "a limb motor still holds during the blend")
	t.assertEq(socket(neck), true, "a limb motor gets a socket")
	t.assertEq(on(shoulder), false, "a limb that was already off stays off")
	t.assertEq(named(early.motors, "LeftHip"), nil, "a motor with no parent is skipped")
	t.assertEq(#early.motors, 4, "only parented motors are in the ragdoll plan")
	t.assertEq(early.requiresNeck, false, "RequiresNeck is cleared before the swap")
	t.assertEq(early.breakJointsOnDeath, false, "BreakJointsOnDeath is cleared before the swap")
	t.assertEq(early.platformStand, true, "the ragdoll uses PlatformStand")
	t.assertEq(early.state, "Physics", "the ragdoll uses the Physics state")

	local blended = GorePlan.ragdoll(motors, flags, 399, 300, 100)
	t.assertEq(on(named(blended.motors, "Neck")), true, "the limb motor holds until blendMs ends")
	local released = GorePlan.ragdoll(motors, flags, 400, 300, 100)
	t.assertEq(on(named(released.motors, "Neck")), false, "the limb motor lets go after blendMs")
	t.assertEq(on(named(released.motors, "Root")), true, "the root motor is still enabled after the blend")

	local settled = GorePlan.ragdoll(motors, flags, 1200, 300, 100)
	t.assertEq(on(named(settled.motors, "Root")), true, "the root motor is still enabled at 1.2s")
	t.assertEq(GorePlan.settleScale(300, 300, 1200), 1, "toss velocity starts full")
	t.assertEq(GorePlan.settleScale(1200, 300, 1200), 0, "velocity is at rest by 1.2s")
	local flat, up = GorePlan.impulse(GorePlan.settleScale(1200, 300, 1200))
	t.assertEq(flat, 0, "the horizontal toss is zero at settle")
	t.assertEq(up, 0, "the upward toss is zero at settle")

	local back = GorePlan.restoreFlags(early)
	t.assertEq(back.requiresNeck, true, "restore writes the saved RequiresNeck")
	t.assertEq(back.breakJointsOnDeath, true, "restore writes the saved BreakJointsOnDeath")
	t.assertEq(back.platformStand, false, "restore writes the saved PlatformStand")
	t.assertEq(back.state, "Running", "restore writes the saved humanoid state")
	local order = GorePlan.restoreOrder()
	t.assertEq(order[1], "motors", "restore enables motors first")
	t.assertEq(order[2], "sockets", "restore destroys sockets second")
	t.assertEq(order[3], "flags", "restore writes humanoid flags last")

	t.assertEq(GorePlan.isLocal(5, 9), false, "a remote event cannot touch the window or ragdoll")
	t.assertEq(GorePlan.isLocal(5, 5), true, "local events still play")

	local room = Vfx.sharedCap(Vfx.liveCap, 40, 25)
	t.assertEq(room, 85, "gore and water come out of the live cap")
	local granted = Vfx.allocate({}, 0, 100, 5, room, 1, 5000)
	t.assertEq(granted.granted, 85, "a reveal cannot spend past gore and water")
	t.assertEq(Vfx.sharedCap(150, 90, 70), 0, "a full gore budget leaves no world room")
	local blocked = Vfx.allocate({}, 0, 40, 5, Vfx.sharedCap(150, 90, 70), 2, 5000)
	t.assertEq(blocked.granted, 0, "allocate grants nothing when gore and water fill the cap")

	t.assertEq(GorePlan.eyeLights("full", false, true, 1), 0, "Flashes off keeps the eye lamps dark")
	t.assertEq(GorePlan.eyeLights("full", true, false, 1), 0, "reduced motion keeps the eye lamps dark")
	t.assertEq(GorePlan.eyeLights("full", false, false, 1), 2, "Flashes on lights both eyes")

	local fullPunch = GorePlan.punch(60, false, false, 4)
	local halfPunch = GorePlan.punch(49, false, false, 4)
	local topped = GorePlan.punch(100, false, false, 4)
	t.assertNear(halfPunch.studs, fullPunch.studs * 0.5, 1e-6, "shake under 50 halves the true-form punch")
	t.assertNear(halfPunch.fovDeg, fullPunch.fovDeg * 0.5, 1e-6, "shake under 50 halves the fov punch")
	t.assertNear(topped.studs, fullPunch.studs, 1e-6, "shake 60 uses the full punch")
	t.assertEq(GorePlan.punch(0, false, false, 4).studs, 0, "shake 0 zeros the punch")

	t.assertEq(MeterView.goreBlocked("Boot"), false, "boot is outside the meter")
	t.assertEq(MeterView.goreBlocked("Power"), true, "the meter flag is on at the token")
	t.assertEq(MeterView.goreBlocked("Angle"), true, "the meter flag stays on through angle")
	t.assertEq(MeterView.goreBlocked("Await"), true, "the meter flag stays on while the throw is in flight wait")
	t.assertEq(MeterView.goreBlocked("Flight"), true, "the meter flag stays on until the result is shown")
	t.assertEq(MeterView.goreBlocked("Reveal"), false, "the result card clears the meter flag")
	local rising = CameraPlan.onMeter({
		meterOn = false,
		goreAmp = 0.2,
		goreFovAmp = 3,
		tiltPeak = 8,
	}, true)
	t.assertEq(rising.meterOn, true, "turning the meter on sets the flag")
	t.assertEq(rising.goreAmp, 0, "turning the meter on zeros the gore punch")
	t.assertEq(rising.goreFovAmp, 0, "turning the meter on zeros the fov punch")
	t.assertEq(rising.tiltPeak, 0, "turning the meter on zeros the summon tilt")
	local held = CameraPlan.onMeter(rising, true)
	t.assertEq(held.goreAmp, 0, "the meter holds the punch at zero")
	local cleared = CameraPlan.onMeter(held, false)
	t.assertEq(cleared.meterOn, false, "leaving the meter clears the flag")

	t.assertNear(GorePlan.markTransparency(0.55, 0, 2), 0.55, 1e-6, "the murk disc starts at 0.55")
	t.assertNear(GorePlan.markTransparency(0.55, 1, 2), 0.775, 1e-6, "the murk disc is halfway at 1s")
	t.assertNear(GorePlan.markTransparency(0.55, 2, 2), 1, 1e-6, "the murk disc is gone by 2s")

	t.assertEq(GorePlan.isLocal(9, 5), false, "viewers get no proxy or particles at any distance")

	t.assertEq(TrueFormParts.matches("101_mossback_minnow_TrueForm"), true, "true-form body matches")
	t.assertEq(TrueFormParts.matches("101_mossback_minnow_TrueForm_JawL"), true, "jaw L matches")
	t.assertEq(TrueFormParts.matches("101_mossback_minnow_TrueForm_JawR"), true, "jaw R matches")
	t.assertEq(TrueFormParts.matches("101_mossback_minnow_TrueForm_Teeth"), true, "teeth match")
	t.assertEq(TrueFormParts.matches("pond_JawL"), true, "a JawL suffix matches without the body name")
	t.assertEq(TrueFormParts.matches("pond_JawR"), true, "a JawR suffix matches")
	t.assertEq(TrueFormParts.matches("pond_Teeth"), true, "a Teeth suffix matches")
	t.assertEq(TrueFormParts.matches("101_mossback_minnow_Glow"), false, "a Glow sibling is not true form")
	t.assertEq(TrueFormParts.matches("101_mossback_minnow_Body"), false, "the cute body is not true form")
	t.assertEq(TrueFormParts.shownForPhase("squash"), false, "squash stays cute")
	t.assertEq(TrueFormParts.shownForPhase("morph"), true, "the reveal shows the true form")
	t.assertEq(TrueFormParts.shownForPhase("hold"), true, "the hold keeps the true form")
	t.assertEq(TrueFormParts.shownForPhase("return"), false, "the return hides the true form")
	t.assertEq(TrueFormParts.shownForPhase("blink"), false, "the blink stays cute")
	t.assertEq(TrueFormParts.shownForPhase("done"), false, "done stays cute")

	-- any: fake model. GetDescendants is attached below for the pure walker.
	local rootModel: any = {
		Name = "101",
		ClassName = "Model",
	}
	local function mesh(name: string, transparency: number)
		return {
			Name = name,
			ClassName = "MeshPart",
			Transparency = transparency,
			LocalTransparencyModifier = 0,
			CanCollide = true,
			CanQuery = true,
			Parent = rootModel,
		}
	end
	local body = mesh("101_mossback_minnow_Body", 0.2)
	local glow = mesh("101_mossback_minnow_Glow", 0)
	local form = mesh("101_mossback_minnow_TrueForm", 0)
	local jawL = mesh("101_mossback_minnow_TrueForm_JawL", 0)
	local jawR = mesh("101_mossback_minnow_TrueForm_JawR", 0)
	local teeth = mesh("101_mossback_minnow_TrueForm_Teeth", 0)
	rootModel.GetDescendants = function()
		return { body, glow, form, jawL, jawR, teeth }
	end

	t.assertEq(TrueFormParts.hasSet(rootModel), true, "the clone has a true-form set")
	TrueFormParts.prepare(rootModel)
	t.assertEq(form.Transparency, 1, "default clone hides the true-form body")
	t.assertEq(jawL.Transparency, 1, "default clone hides jaw L")
	t.assertEq(jawR.Transparency, 1, "default clone hides jaw R")
	t.assertEq(teeth.Transparency, 1, "default clone hides teeth")
	t.assertEq(form.LocalTransparencyModifier, 1, "default clone raises the local modifier")
	t.assertEq(form.CanCollide, false, "default clone turns collision off")
	t.assertEq(form.CanQuery, false, "default clone turns query off")
	t.assertEq(glow.Transparency, 0, "a Glow sibling mesh stays visible")
	t.assertEq(glow.CanCollide, true, "a Glow sibling keeps its collision")
	t.assertEq(glow.CanQuery, true, "a Glow sibling keeps query")
	t.assertEq(body.Transparency, 0.2, "a cute body part is untouched on clone")

	TrueFormParts.show(rootModel)
	t.assertEq(form.Transparency, 0, "the reveal shows the true-form body")
	t.assertEq(jawL.Transparency, 0, "the reveal shows jaw L")
	t.assertEq(jawR.Transparency, 0, "the reveal shows jaw R")
	t.assertEq(teeth.Transparency, 0, "the reveal shows teeth")
	t.assertEq(form.LocalTransparencyModifier, 0, "the reveal restores the local modifier")
	t.assertEq(form.CanCollide, false, "the reveal leaves true-form collision off")
	t.assertEq(glow.Transparency, 0, "the Glow sibling stays visible during the reveal")
	t.assertEq(body.Transparency, 0.2, "the cute body stays untouched during the reveal")

	TrueFormParts.hide(rootModel)
	t.assertEq(form.Transparency, 1, "the return hides the true-form body")
	t.assertEq(jawL.Transparency, 1, "the return hides jaw L")
	t.assertEq(jawR.Transparency, 1, "the return hides jaw R")
	t.assertEq(teeth.Transparency, 1, "the return hides teeth")
	t.assertEq(glow.Transparency, 0, "the Glow sibling stays visible after the return")
	t.assertEq(body.Transparency, 0.2, "the cute body stays untouched after the return")

	TrueFormParts.prepare(rootModel)
	TrueFormParts.show(rootModel)
	t.assertEq(form.Transparency, 0, "a second clone hide does not bake transparency 1 as the original")
	t.assertEq(glow.Transparency, 0, "the Glow sibling is still untouched after a second prepare")

	-- any: fake model with no true-form parts.
	local cute: any = {
		Name = "cute",
		ClassName = "Model",
	}
	local cuteBody = {
		Name = "Body",
		ClassName = "MeshPart",
		Transparency = 0,
		LocalTransparencyModifier = 0,
		CanCollide = true,
		CanQuery = true,
		Parent = cute,
	}
	cute.GetDescendants = function()
		return { cuteBody }
	end
	t.assertEq(TrueFormParts.hasSet(cute), false, "a cute-only model has no true-form set")
	TrueFormParts.prepare(cute)
	t.assertEq(cuteBody.Transparency, 0, "prepare leaves a cute-only mesh alone")
end
