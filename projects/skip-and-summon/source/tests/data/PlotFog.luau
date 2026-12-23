--!strict

-- any: runner harness
return function(t: any)
	local AntiCheat = t.load("common/server/Config/AntiCheat.luau")
	local BoostMath = t.load("common/server/BoostMath.luau")
	local Cadence = t.load("common/server/Cadence.luau")
	local FogPreset = t.load("common/server/FogPreset.luau")
	local PlotLayout = t.load("common/server/PlotLayout.luau")
	local Plots = t.load("common/shared/Config/Plots.luau")
	local Presentation = t.load("common/client/Util/Presentation.luau")
	local Aquarium = t.load("common/shared/Config/Aquarium.luau")
	local Lakes = t.load("common/shared/Config/Lakes.luau")
	local Pipeline = t.load("common/shared/Config/Pipeline.luau")
	local Social = t.load("common/shared/Config/Social.luau")

	-- Four docks at pitch 64, center 2.5. Visit Z -26, tank Z -38.
	t.assertEq(PlotLayout.plots, 4, "exactly 4 plots")
	t.assertEq(PlotLayout.plots, Plots.plots, "PlotLayout matches the shared plot count")
	t.assertEq(PlotLayout.pitch, Plots.pitch, "PlotLayout matches the shared pitch")
	t.assertEq(PlotLayout.center, Plots.center, "PlotLayout matches the shared center")
	t.assertEq(Presentation.plotCount, Plots.plots, "Presentation matches the plot count")
	t.assertEq(Presentation.dockPitch, Plots.pitch, "Presentation matches the pitch")
	t.assertEq(Presentation.dockCenterIndex, Plots.center, "Presentation matches the center")
	t.assertEq(Aquarium.plotsPerServer, Plots.plots, "aquarium cap matches the plot count")
	t.assertEq(PlotLayout.pitch, 64, "pitch is 64")
	t.assertEq(PlotLayout.center, 2.5, "center index is 2.5")
	t.assertEq(PlotLayout.dockX(1), -96, "plot 1 dock")
	t.assertEq(PlotLayout.dockX(2), -32, "plot 2 dock")
	t.assertEq(PlotLayout.dockX(3), 32, "plot 3 dock")
	t.assertEq(PlotLayout.dockX(4), 96, "plot 4 dock")
	local x, y, z = PlotLayout.spawn(1)
	t.assertEq(x, -96, "spawn x")
	t.assertEq(y, 1.1, "spawn y")
	t.assertEq(z, -6, "spawn z")
	local tx, ty, tz, lookX, lookY, lookZ = PlotLayout.tank(1)
	t.assertEq(tx, -96, "visit x")
	t.assertEq(ty, 1.1, "visit y")
	t.assertEq(tz, -26, "visit z")
	t.assertEq(lookX, -96, "tank x")
	t.assertEq(lookY, 0.5, "tank y")
	t.assertEq(lookZ, -38, "tank z")
	local taken = { [1] = true, [2] = true }
	t.assertEq(PlotLayout.claim(taken), 3, "claim skips occupied plots")
	local full = {}
	for plot = 1, PlotLayout.plots do
		full[plot] = true
	end
	t.assertEq(PlotLayout.claim(full), nil, "a fifth player stays unassigned")

	local pebble = Lakes.byId[1]
	local mist = Lakes.byId[2]
	local glacier = Lakes.byId[3]
	local fogStart, fogEnd = FogPreset.distances(1, 3)
	t.assertEq(fogStart, 110, "pebble fog start")
	t.assertEq(fogEnd, 200, "pebble fog end")
	t.assertEq(fogStart > pebble.zoneStuds.far, true, "pebble fog starts past mid")
	t.assertEq(fogEnd > pebble.zoneStuds.shore, true, "pebble fog ends past shore")
	local clearStart, clearEnd = FogPreset.distances(1, 1)
	t.assertEq(clearStart, 0, "rain uses the clear preset")
	t.assertEq(clearEnd, 100000, "rain fog end")
	local mistStart, mistEnd = FogPreset.distances(2, 3)
	t.assertEq(mistStart, 250, "mistwood fog start")
	t.assertEq(mistEnd, 390, "mistwood fog end")
	t.assertEq(mistStart > mist.zoneStuds.far, true, "mistwood fog starts past mid")
	t.assertEq(mistEnd > mist.zoneStuds.shore, true, "mistwood fog ends past shore")
	local glacierStart, glacierEnd = FogPreset.distances(3, 3)
	t.assertEq(glacierStart, 460, "glacier fog start")
	t.assertEq(glacierEnd, 700, "glacier fog end")
	t.assertEq(glacierStart > glacier.zoneStuds.far, true, "glacier fog starts past mid")
	t.assertEq(glacierEnd > glacier.zoneStuds.shore, true, "glacier fog ends past shore")
	local viewerStart, viewerEnd = FogPreset.forViewer(3, 3, 1)
	t.assertEq(viewerStart, 460, "a glacier player keeps glacier fog while pebble is the majority")
	t.assertEq(viewerStart ~= 110, true, "a glacier player does not read pebble fog")
	t.assertEq(viewerEnd, 700, "glacier fog end follows the viewer")
	t.assertEq(FogPreset.forViewer(3, 1, 1), 0, "rain on glacier uses the clear pair")

	t.assertEq(Cadence.tooFast(0.1, 1, 1), true, "a short flight is too fast")
	t.assertEq(Cadence.impossibleGap(0.05), true, "a 50ms meter gap is impossible")
	t.assertEq(Cadence.impossibleGap(0.12), false, "a 120ms meter gap is allowed")
	t.assertEq(Cadence.flooding(30), true, "30 remote hits flood")
	t.assertEq(Cadence.flooding(29), false, "29 remote hits do not flood")
	t.assertEq(AntiCheat.minFlightBaseSec, Pipeline.Skip.params.flightBaseSec, "flight floor matches the pipeline")
	t.assertEq(
		AntiCheat.minFlightPerBounceSec,
		Pipeline.Skip.params.flightPerBounceSec,
		"bounce floor matches the pipeline"
	)

	t.assertEq(Social.groupId, 0, "group id stays disabled")
	t.assertEq(BoostMath.groupPerk(0, true), 1, "group id 0 disables the perk")
	t.assertEq(BoostMath.groupPerk(123, true), 1.05, "a real group id applies +5%")
end
