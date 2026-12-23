--!strict

-- any: runner harness
return function(t: any)
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local Events = t.load("common/shared/Config/Events.luau")

	t.assertEq(Events.offers[1].id, 1, "ichor trail keeps offer id 1")
	t.assertEq(Events.offers[1].name, "Ichor Trail", "event offer display name")
	t.assertEq(Events.byId[1].name, "Blood Moon Weekend", "blood moon name stays")

	local Gore = t.load("common/shared/Config/Gore.luau")
	local Vfx = t.load("common/shared/Config/Vfx.luau")
	local EventLook = t.load("common/client/Util/EventLook.luau")
	t.assertEq(EventLook.bloodWater, "#5B2A86", "Blood Moon fallback water stays purple")
	local palette = { core = "#5B2A86", highlight = "#B44CFF", secondary = "#2FD6C3", black = "#000000" }
	for key, hex in palette do
		t.assertEq(Gore.ichor[key], hex, "approved ichor " .. key)
		t.assertEq(Vfx.gore[key], hex, "renderer uses shared " .. key)
	end
	for key, hex in Gore.ichor do
		t.assertEq(palette[key], hex, "no extra blood colours")
	end

	local function v1(): any
		local row = ProfileSchema.template()
		row.Version = 1
		return row
	end

	local fresh = v1()
	fresh.Onboarding.ThrowsDone = 0
	fresh.Onboarding.Step = 0
	fresh.Settings.Spooky = nil
	fresh.Gore = nil
	local migrated = ProfileSchema.migrate(fresh)
	t.assertEq(migrated.Version, 3, "v1 profile becomes v3")
	t.assertEq(migrated.Gore.HookSeen, false, "new account has not seen the dock beat")
	t.assertEq(migrated.Settings.Spooky, 0, "spooky effects default to full")
	t.assertEq(fresh.Version, 1, "v1 source version stays")
	t.assertEq(fresh.Gore, nil, "v1 source gore stays absent")

	local mid = v1()
	mid.Onboarding.ThrowsDone = 2
	mid.Onboarding.Step = 4
	local midProfile = ProfileSchema.migrate(mid)
	t.assertEq(midProfile.Gore.HookSeen, false, "mid funnel still gets the dock beat")

	local throws = v1()
	throws.Onboarding.ThrowsDone = 3
	throws.Onboarding.Step = 4
	local veteran = ProfileSchema.migrate(throws)
	t.assertEq(veteran.Gore.HookSeen, true, "three assisted throws skip the dock beat")

	local funnel = v1()
	funnel.Onboarding.ThrowsDone = 0
	funnel.Onboarding.Step = 13
	local done = ProfileSchema.migrate(funnel)
	t.assertEq(done.Gore.HookSeen, true, "finished funnel skips the dock beat")

	local named = v1()
	named.Cosmetics.Owned["Blood Trail"] = true
	named.Cosmetics.Trail = "Blood Trail"
	named.Gore.Jawbeads = 4
	local renamed = ProfileSchema.migrate(named)
	t.assertEq(renamed.Cosmetics.Owned["Ichor Trail"], true, "owned blood trail becomes ichor trail")
	t.assertEq(renamed.Cosmetics.Owned["Blood Trail"], nil, "old trail name is removed")
	t.assertEq(renamed.Cosmetics.Trail, "Ichor Trail", "equipped trail is renamed")
	t.assertEq(named.Cosmetics.Trail, "Blood Trail", "source trail name stays")
	t.assertEq(renamed.Gore.Jawbeads, 4, "v1 jawbeads are kept")

	local again = ProfileSchema.migrate(renamed)
	t.assertEq(again.Gore.HookSeen, renamed.Gore.HookSeen, "second load keeps HookSeen")
	t.assertEq(again.Gore.Jawbeads, 4, "second load keeps jawbeads")
	t.assertEq(again.Cosmetics.Owned["Ichor Trail"], true, "second load keeps ichor trail")
	t.assertEq(again.Cosmetics.Owned["Blood Trail"], nil, "second load does not restore the old name")
	t.assertEq(again.Cosmetics.Trail, "Ichor Trail", "second load keeps the equipped trail")

	local badGore = ProfileSchema.template()
	badGore.Gore.HookSeen = 1
	local badGoreResult, badGoreReason = ProfileSchema.migrate(badGore)
	t.assertEq(badGoreResult, nil, "a non-boolean HookSeen is rejected")
	t.assertEq(badGoreReason, "malformed", "bad gore reason")
	t.assertEq(badGore.Gore.HookSeen, 1, "malformed gore is not rewritten")

	local badSpooky = ProfileSchema.template()
	badSpooky.Settings.Spooky = 2
	local badSpookyResult, badSpookyReason = ProfileSchema.migrate(badSpooky)
	t.assertEq(badSpookyResult, nil, "spooky effects above mild is rejected")
	t.assertEq(badSpookyReason, "malformed", "bad spooky reason")
	t.assertEq(badSpooky.Settings.Spooky, 2, "rejected spooky value stays on the source")
end
