--!strict

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

-- any: runner harness
return function(t: any)
	local ClientStore = t.load("common/client/Util/ClientStore.luau")
	local HudModel = t.load("common/client/Util/HudModel.luau")
	local ShopModel = t.load("common/client/Util/ShopModel.luau")
	local LakeModel = t.load("common/client/Util/LakeModel.luau")
	local QuestModel = t.load("common/client/Util/QuestModel.luau")
	local IndexModel = t.load("common/client/Util/IndexModel.luau")
	local SettingsModel = t.load("common/client/Util/SettingsModel.luau")
	local SocialModel = t.load("common/client/Util/SocialModel.luau")
	local AquariumModel = t.load("common/client/Util/AquariumModel.luau")
	local OddsModel = t.load("common/client/Util/OddsModel.luau")
	local QuotePrompt = t.load("common/shared/Util/QuotePrompt.luau")
	local AquariumController = t.load("common/client/Controllers/AquariumController.luau")
	local TextNum = t.load("common/client/Util/TextNum.luau")
	local Boosts = t.load("common/shared/Config/Boosts.luau")
	local Events = t.load("common/shared/Config/Events.luau")
	local NoticeMap = t.load("common/client/Util/NoticeMap.luau")
	local AnnounceText = t.load("common/client/Util/AnnounceText.luau")
	local MotionPlan = t.load("common/client/Util/MotionPlan.luau")
	local FocusPlan = t.load("common/client/Util/FocusPlan.luau")
	local LayoutPlan = t.load("common/client/Util/LayoutPlan.luau")
	local InputMap = t.load("common/client/Util/InputMap.luau")
	local AudioPlan = t.load("common/client/Util/AudioPlan.luau")
	local CreatureLook = t.load("common/client/Util/CreatureLook.luau")
	local AquariumLod = t.load("common/client/Util/AquariumLod.luau")
	local ThrowRead = t.load("common/client/Util/ThrowRead.luau")
	local Notices = t.load("common/server/Config/Notices.luau")
	local ServerSettings = t.load("common/server/Settings.luau")
	local CreatureModels = t.load("common/shared/Config/CreatureModels.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")
	local Audio = t.load("common/shared/Config/Audio.luau")

	local state = ClientStore.empty()
	state.ready = true
	state.restricted = false
	state.coins = 100
	state.incomePerSec = 1300
	state.ownedStones = { 1 }
	state.ownedLaunchers = { 1 }
	state.unlocked = { [1] = true }

	t.assertEq(HudModel.coins(12400, true), "12.4K", "coin suffix")
	t.assertEq(HudModel.coins(0, false), "", "coins stay blank until the snapshot")
	t.assertEq(HudModel.income(12400, true), "+12.4K/s", "income per second")
	local early = HudModel.goal(state)
	t.assertEq(early.text, "Flat Slate · 200", "next goal is the next stone")
	state.coins = 2000
	state.ownedStones = { 1, 2 }
	local sling = HudModel.goal(state)
	t.assertEq(sling.text, "Willow Sling · 1,500", "willow sling follows flat slate")
	t.assertEq(sling.progress > 1, false, "goal bar clamps")
	state.ownedStones = { 1, 2, 3, 4 }
	state.ownedLaunchers = { 1, 2, 3, 4 }
	state.coins = 1000
	state.index = { [101] = 1, [102] = 1, [103] = 1, [104] = 1 }
	local lakeGoal = HudModel.goal(state)
	t.assertEq(string.find(lakeGoal.text, "Plinkwillow Lake", 1, true) ~= nil, true, "lake goal names Plinkwillow Lake")
	t.assertEq(string.find(lakeGoal.text, "Pebble Pond", 1, true) ~= nil, true, "lake goal names the origin lake")

	state.tide = 214
	state.tideEndsAt = 0
	t.assertEq(HudModel.tide(state, 0), "Tide 214/300", "tide points")
	state.tideEndsAt = 200
	t.assertEq(HudModel.tide(state, 39), "Tide ×2 Luck · 2:41", "live tide clock")
	state.tideEndsAt = 0
	state.event = Events.byId[2].id
	state.eventEndsAt = 1800
	t.assertEq(
		HudModel.tide(state, 0),
		"Tide ×" .. TextNum.mult(Events.byId[2].luckMult) .. " Luck · 30:00",
		"admin golden tide uses the event multiplier"
	)
	state.tideEndsAt = 200
	state.resolvedTideMult = 9
	t.assertEq(
		string.find(HudModel.tide(state, 39), "×9", 1, true) ~= nil,
		true,
		"both tides use the server multiplier"
	)
	t.assertEq(string.find(Strings.hud.tideLive, "×2", 1, true) == nil, true, "tide copy has no baked multiplier")
	state.event = 0
	state.eventEndsAt = 0
	state.resolvedTideMult = 0
	state.tideEndsAt = 0
	state.weather = 1
	state.weatherEndsAt = 1000
	t.assertEq(HudModel.weather(state, 158), "Rain 14:02", "rain chip")
	state.weather = 2
	t.assertEq(HudModel.weather(state, 0), Strings.hud.tailwind, "tailwind chip")
	state.surging = { [1] = 207 }
	state.lake = 1
	state.surgingEndsAt = 4000
	t.assertEq(HudModel.surging(state, 400), "Surge · Hush Jelly · 1:00:00", "surging chip")
	t.assertEq(HudModel.weatherLine("Wind", "Night in 2:01"), "Wind · Night in 2:01", "mobile merges the night clock")
	t.assertEq(HudModel.weatherLine("", "Night · 1:02"), "Night · 1:02", "clear weather keeps the mobile clock")
	t.assertEq(HudModel.weatherLine("Wind", ""), "Wind", "weather without a clock")
	t.assertEq(HudModel.night(state, 1500 * 1000 + 358), "Night in 11:02", "daytime night countdown chip")
	t.assertEq(HudModel.night(state, 1500 * 1000 + 1020 + 75), "Night · 6:45", "active night remaining chip")
	state.baitSec = 250
	state.potionSec = 750
	state.friendMult = 1.2
	state.serverMult = 2
	local boosts = HudModel.boosts(state)
	t.assertEq(string.find(boosts, "Luck ×2", 1, true) ~= nil, true, "luck timer")
	t.assertEq(string.find(boosts, "Bait ×1.5", 1, true) ~= nil, true, "bait timer")
	t.assertEq(string.find(boosts, "Friends ×1.2", 1, true) ~= nil, true, "friend chip")
	local pair = table.clone(state)
	pair.serverMult = 1
	pair.baitSec = 0
	t.assertEq(HudModel.boosts(pair), "Luck ×2 · 12:30\nFriends ×1.2", "boost clock stays with its label")
	local paused = table.clone(state)
	paused.restricted = true
	paused.earnedPotionSec = 0
	paused.paidPotionSec = 600
	paused.earnedSuperSec = 0
	paused.paidSuperSec = 0
	paused.potionSec = 750
	paused.superSec = 0
	paused.baitSec = 0
	paused.serverMult = 2
	local pausedText = HudModel.boosts(paused, 0)
	t.assertEq(string.find(pausedText, "Luck", 1, true) == nil, true, "restricted paid potion is hidden")
	local serverChip = table.clone(state)
	serverChip.restricted = false
	serverChip.potionSec = 0
	serverChip.superSec = 0
	serverChip.baitSec = 0
	serverChip.earnedPotionSec = 0
	serverChip.paidPotionSec = 0
	serverChip.serverLuckEndsAt = 8 * 60 + 55
	local serverText = HudModel.boosts(serverChip, 0)
	t.assertEq(string.find(serverText, "Server ×2 · 8:55", 1, true) ~= nil, true, "server luck clock")
	t.assertEq(HudModel.autoVisible(state), false, "AUTO stays hidden without the pass")
	state.autoSkipPass = true
	t.assertEq(HudModel.autoVisible(state), true, "AUTO shows when the pass is owned")

	state.coins = 500
	state.ownedStones = { 1 }
	state.ownedLaunchers = { 1 }
	state.stone = 1
	state.unlocked = { [1] = true }
	local stones = ShopModel.rows(state, "Stones")
	t.assertEq(stones[2].id, "stone:2:buy", "flat slate is affordable")
	t.assertEq(string.find(stones[3].detail, "✕ Need", 1, true) ~= nil, true, "river disc shows the shortfall")
	state.unlocked = {}
	local locked = ShopModel.rows(state, "Stones")
	t.assertEq(string.find(locked[2].detail, "🔒 Unlock", 1, true) ~= nil, true, "locked stone names the lake")
	state.unlocked = { [1] = true }
	state.restricted = true
	local hidden = ShopModel.rows(state, "Boosts")
	local sawPotion = false
	for _, row in hidden do
		if string.find(row.text, "Luck Potion", 1, true) ~= nil then
			sawPotion = true
		end
	end
	t.assertEq(sawPotion, false, "restricted players do not see paid potions")
	t.assertEq(ShopModel.footer(state, "Boosts"), Strings.shop.restrictedFooter, "boosts footer while restricted")
	state.restricted = false
	local shown = ShopModel.rows(state, "Boosts")
	local potionId = ""
	for _, row in shown do
		if row.text == "Luck Potion" then
			potionId = row.id
		end
	end
	t.assertEq(string.sub(potionId, 1, 8), "product:", "details row keeps the product index")
	t.assertEq(shown[1].enabled, false, "unpublished boost shows Coming soon")
	local robux = ShopModel.rows(state, "Robux")
	local extra = nil
	local ripple = ""
	for _, row in robux do
		if row.id == "pass:ExtraSlots" then
			extra = row
		end
		if row.text == "Ripple" then
			ripple = row.detail
		end
	end
	t.assertEq(extra ~= nil and extra.enabled == false, true, "unpublished pass shows Coming soon")
	t.assertEq(extra ~= nil and string.sub(extra.id, 1, 8) == "product:", false, "extra slots is not a product row")
	t.assertEq(string.find(ripple, "0 R$", 1, true) == nil, true, "trail range is not 0 R$")
	state.restricted = true
	local stillHidden = ShopModel.rows(state, "Boosts")
	local sawLuck = false
	for _, row in stillHidden do
		if string.find(row.text, "Luck Potion", 1, true) ~= nil then
			sawLuck = true
		end
	end
	t.assertEq(sawLuck, false, "restricted boosts still hide luck potion")
	state.restricted = false

	state.lake = 1
	state.unlocked = { [1] = true }
	state.index = { [101] = 1 }
	local lakes = LakeModel.rows(state)
	t.assertEq(lakes[1].id, "lake:1:here", "current lake")
	t.assertEq(lakes[2].id, "lake:2:unlock", "mistwood can unlock")
	t.assertEq(string.find(lakes[2].detail, "6/10", 1, true) ~= nil, true, "gate shows 6 of 10")
	t.assertEq(lakes[4].enabled, false, "later lakes stay coming soon")

	state.daily = { { id = "Skip stones", progress = 40, claimed = false } }
	state.lake = 1
	local quests = QuestModel.rows(state, "Quests")
	t.assertEq(quests[1].enabled, true, "finished quest can be claimed")
	t.assertEq(string.find(quests[1].text, "40/40", 1, true) ~= nil, true, "quest progress")
	local login = QuestModel.rows(state, "Login")
	t.assertEq(string.find(login[4].text, "30 min of income", 1, true) ~= nil, true, "day 4 login reward")

	state.index = { [103] = 2 }
	local cards = IndexModel.rows(state, 1)
	t.assertEq(cards[1].text, "1/10", "index milestone")
	local hiddenName = false
	for _, row in cards do
		if row.id == "index:101:hidden" and string.find(row.text, "Mossback", 1, true) ~= nil then
			hiddenName = true
		end
	end
	t.assertEq(hiddenName, false, "uncaught cards hide the name")

	state.music = 60
	state.turboPass = false
	state.autoSkipPass = true
	t.assertEq(SettingsModel.step(state, "Music", 1), 70, "music slider steps by 10")
	t.assertEq(SettingsModel.step(state, "SkipSpeed", 1), 0, "skip speed wraps and refuses turbo")
	state.skipSpeed = 1
	t.assertEq(SettingsModel.accept("SkipSpeed", 2, false, false), nil, "turbo speed needs the pass")
	t.assertEq(SettingsModel.label("ClipCam", 1), "Big moments", "clip camera default label")
	t.assertEq(SettingsModel.label("AutoSell", 1), "Commons", "auto-sell default label")
	state.autoSkipPass = false
	local autoRow = nil
	for _, row in SettingsModel.rows(state) do
		if string.find(row.id, "AutoSkip", 1, true) ~= nil then
			autoRow = row
		end
	end
	t.assertEq(autoRow ~= nil and autoRow.enabled == false, true, "auto skip stays disabled without the pass")
	t.assertEq(autoRow ~= nil and autoRow.detail == Strings.settings.passOnly, true, "auto skip names the pass")
	t.assertEq(SettingsModel.label("Spooky", 0), "Full", "spooky effects default to full")
	t.assertEq(SettingsModel.label("Spooky", 1), "Mild", "spooky effects mild label")
	local spookyNote = false
	for _, row in SettingsModel.rows(state) do
		if row.id == "note:Spooky" and row.text == Strings.settings.spookyNote then
			spookyNote = true
		end
	end
	t.assertEq(spookyNote, true, "spooky effects note is not a setting row")
	for key, _value in
		{ Shake = 60, Music = 60, Flashes = 0, ClipCam = 1, AutoSell = 1, SkipSpeed = 1, AutoSkip = 0, Spooky = 0 }
	do
		for value = 0, 3 do
			local client = SettingsModel.accept(key, value, true, true)
			local server = ServerSettings.accept(key, value, { turbo = true, autoSkip = true })
			t.assertEq(client, server, `setting {key} {value} matches the server`)
		end
	end

	state.welcomeOffline = 0
	state.throwsDone = 0
	state.streak = 1
	state.ready = true
	t.assertEq(SocialModel.showWelcome(state, false), false, "no popup before the first throw")
	state.throwsDone = 1
	t.assertEq(SocialModel.showWelcome(state, false), true, "login card after a throw")
	t.assertEq(SocialModel.showWelcome(state, true), false, "the join popup shows once")
	state.welcomeOffline = 4200000
	local welcome = SocialModel.welcomeRows(state)
	t.assertEq(string.find(welcome[1].text, "4.2M", 1, true) ~= nil, true, "offline claim amount")
	t.assertEq(SocialModel.holdReady(2.9), false, "gift hold is not done early")
	t.assertEq(SocialModel.holdReady(3), true, "gift hold completes at 3 seconds")
	t.assertEq(
		string.find(SocialModel.giftHold("Golden Hush Jelly", "Ren"), "one-way", 1, true) ~= nil,
		true,
		"gift confirm copy"
	)

	state.inventory = {
		{
			uid = 7,
			creatureId = 107,
			muts = {},
			shiny = false,
			huge = false,
			locked = false,
			slot = 0,
		},
	}
	state.lake = 1
	state.slots = 6
	state.plotId = 1
	state.plots = {}
	local tank = AquariumModel.rows(state, 7, false, false)
	local placeId = ""
	local sellFirst = false
	for index, row in tank do
		if row.id == "place:7" then
			placeId = row.id
		end
		if index == 1 and FocusPlan.isSell(row.id) then
			sellFirst = true
		end
	end
	t.assertEq(placeId, "place:7", "place action")
	t.assertEq(sellFirst, false, "sell is not the first aquarium row")
	local ids = {}
	for _, row in tank do
		if row.enabled then
			table.insert(ids, row.id)
		end
	end
	t.assertEq(FocusPlan.isSell(FocusPlan.choose(ids) or ""), false, "default focus is not sell")
	t.assertEq(AquariumModel.sellCoins(state.inventory[1], 1), 360, "pondlight koi sells for 360")

	local queue, nextId, item = NoticeMap.push({}, Notices.Placed, 10, 1)
	t.assertEq(item.surface, "hud", "place toast is outside the reveal card")
	t.assertEq(item.text, Strings.toast.placed, "placed notice copy")
	t.assertEq(NoticeMap.code.BucketFull, Notices.BucketFull, "bucket code matches")
	t.assertEq(NoticeMap.code.QuoteStale, Notices.QuoteStale, "stale quote code matches")
	t.assertEq(NoticeMap.closesQuote(Notices.QuoteStale), true, "stale quote closes the panel")
	t.assertEq(NoticeMap.head(NoticeMap.tick(queue, 14)), "", "toast expires")
	t.assertEq(nextId, 2, "toast ids advance")

	local banner = AnnounceText.banner("Rare", "Mika", 108, {}, 2045, 0)
	t.assertEq(string.find(banner, "LEGENDARY", 1, true) ~= nil, true, "legendary banner")
	t.assertEq(string.find(banner, "Mika", 1, true) ~= nil, true, "banner keeps the filtered name")
	local chain = AnnounceText.banner("Chain", "Mika", 0, {}, 0, 22)
	t.assertEq(chain, "Mika · Chain 22!", "chain banner")

	local rows = {
		{ creatureId = 101, muts = {}, shiny = false, huge = false, probability = 0.5 },
		{ creatureId = 102, muts = { 2 }, shiny = true, huge = false, probability = 0.5 },
	}
	local sections = OddsModel.sections(rows, 102)
	local labels = {}
	for _, line in sections[1].lines do
		local percent = string.match(line.text, "(%d+%.%d%d)%%$")
		table.insert(labels, percent .. "%")
	end
	t.assertNear(OddsModel.labelSum(labels), 100, 0.001, "creature percents sum to 100")
	t.assertEq(string.find(sections[1].lines[2].text, "Surging", 1, true) ~= nil, true, "surging creature is marked")
	local footer = OddsModel.footer({
		luck = 18.2,
		stone = 1.8,
		launcherName = "Willow Sling",
		launcher = 1.1,
		zone = "Far",
		skips = 11,
		perfects = 7,
		chain = 5,
	})
	t.assertEq(string.find(footer, "LUCK ×18.2", 1, true) ~= nil, true, "odds footer luck")
	t.assertEq(string.find(footer, "Far ×2.5", 1, true) ~= nil, true, "odds footer uses the zone multiplier")
	t.assertEq(OddsModel.stale("1:207:1", 1, 207, 2), true, "weather change closes the odds panel")
	local compare = OddsModel.compare(21, 17, 212, 169, 1908, 1523)
	t.assertEq(string.find(compare, "1 in 21 → 1 in 17", 1, true) ~= nil, true, "paid odds compare line")

	t.assertEq(MotionPlan.seconds(0.2, true), 0, "reduced motion skips the tween")
	t.assertNear(MotionPlan.roll(0, 100, 1), 100, 1e-6, "number roll finishes on the target")
	t.assertEq(MotionPlan.scale(true, true), 1, "reduced motion does not squash")
	local hud = t.load("common/client/UI/Theme.luau").hud
	local project = serde.decode("json", fs.readFile("places/main/default.project.json"))
	local path = project.tree.ReplicatedStorage.MainHUD["$path"]
	local roots = roblox.deserializeModel(fs.readFile("places/main/" .. path))
	t.assertEq(#roots, 1, "one HUD template")
	local gui = roots[1]
	t.assertEq(gui.ClassName, "ScreenGui", "HUD is a ScreenGui")
	t.assertEq(gui.Name, "MainHUD", "SkipHud can find the mounted template")
	t.assertEq(gui.ResetOnSpawn, false, "keep the HUD bindings across respawns")
	local counts = {}
	for _, child in gui:GetDescendants() do
		local class = child.ClassName
		counts[class] = (counts[class] or 0) + 1
		if
			child:IsA("LuaSourceContainer")
			or child:IsA("RemoteEvent")
			or child:IsA("RemoteFunction")
			or child:IsA("BindableEvent")
			or child:IsA("BindableFunction")
		then
			t.fail("Unexpected HUD object " .. child:GetFullName())
		end
	end
	for class, count in
		{
			ImageLabel = 263,
			ImageButton = 42,
			UIGradient = 272,
			UIStroke = 480,
			UICorner = 12,
			UIScale = 56,
			UIListLayout = 7,
			UIAspectRatioConstraint = 10,
			UIPadding = 40,
			TextLabel = 200,
			TextButton = 39,
		}
	do
		t.assertEq(counts[class], count, "imported HUD preserves " .. class)
	end
	local shadows = 0
	for _, child in gui:GetDescendants() do
		if child:IsA("TextButton") then
			t.assertEq(child.Text, "", "hit targets carry no copy")
		elseif child:IsA("TextLabel") then
			local face = child.FontFace
			t.assertEq(
				face.Family == "rbxasset://fonts/families/Montserrat.json"
					and face.Weight == roblox.Enum.FontWeight.Heavy
					and face.Style == roblox.Enum.FontStyle.Normal,
				true,
				child:GetFullName() .. " keeps the source face"
			)
			local base = string.match(child.Name, "^(.+)Shadow$")
			if base and base ~= "Title" then
				shadows += 1
				local front = child.Parent[base]
				local offset = if child.Parent == gui.Skip then 3 else 2
				local outline = front.TextOutline
				t.assertEq(
					front.Text == child.Text
						and front.Size == child.Size
						and front.ZIndex > child.ZIndex
						and child.Position == front.Position + roblox.UDim2.fromOffset(0, offset),
					true,
					front:GetFullName() .. " aligned shadow"
				)
				t.assertEq(
					front.TextScaled
						and front:FindFirstChildOfClass("UIPadding") ~= nil
						and front.TextStrokeTransparency == 1
						and outline.Color:ToHex() == "000000"
						and outline.LineJoinMode == roblox.Enum.LineJoinMode.Round
						and outline.ApplyStrokeMode == roblox.Enum.ApplyStrokeMode.Contextual
						and outline.StrokeSizingMode == roblox.Enum.StrokeSizingMode.ScaledSize
						and outline.Thickness >= 0.09
						and outline.Thickness <= 0.13,
					true,
					front:GetFullName() .. " single scalable outline"
				)
			end
		end
	end
	t.assertEq(shadows, 16, "buttons, balances and main chips have shadows")
	for _, name in { "Windows", "Settings", "ShopMenu" } do
		t.assertEq(gui[name].Visible, false, "hidden source panel " .. name)
	end
	t.assertEq(gui.LeftMenu.ShopButton.Icon.Image, "rbxassetid://98532188147612", "original Shop asset")
	t.assertEq(gui.LeftMenu.ShopButton.OuterStroke.Color:ToHex(), "141024", "void outline")
	local stops = gui.LeftMenu.LuckyWheelButton.ButtonBackground.BackgroundGradient.Color.Keypoints
	for i, color in { "ffce45", "2fd6c3", "57ccff", "b44cff", "5b2a86" } do
		t.assertEq(stops[i].Value:ToHex(), color, "Dock Jobs gradient stop " .. i)
	end
	local hooks = {}
	for _, key in
		{ "shop", "aquarium", "quests", "lakes", "jobs", "index", "pets", "invite", "visit", "settings", "auto" }
	do
		hooks[key] = function()
			return key
		end
	end
	local bindings = t.load("common/client/UI/HudScreen.luau").bindings(gui, hooks)
	for key in hooks do
		local name = string.upper(string.sub(key, 1, 1)) .. string.sub(key, 2)
		t.assertEq(bindings[name] ~= nil, true, "bound HUD hook " .. key)
	end
	for name, binding in bindings do
		local panel = binding.panel
		t.assertEq(panel.Visible, name ~= "Auto", "initial visibility " .. name)
		t.assertEq(panel.HitTarget.Visible, true, "visible input surface " .. name)
		if panel.Parent == gui.RightOffers then
			t.assertEq(panel.PriceTag.Visible, false, "no purchase prompt on " .. name)
			t.assertEq(panel.Shine.Image, "rbxassetid://131090264316783", "original rays " .. name)
		end
		t.assertEq(binding.action(), string.lower(name), "HUD action " .. name)
		t.assertEq(
			panel.HitTarget:IsA("TextButton") and panel.HitTarget.Active and panel.HitTarget.Interactable,
			true,
			"active " .. name
		)
		t.assertEq(panel.ButtonScale.ClassName, "UIScale", "press scale " .. name)
		if name ~= "Settings" then
			t.assertEq(
				panel.Label.Text,
				if name == "Aquarium" then Strings.hud.aquarium else name,
				"HUD label " .. name
			)
		end
	end
	t.assertEq(gui.Skip.Label.Text, "SKIP", "imported SKIP action")
	t.assertEq(
		gui.Skip.ButtonBackground.Image,
		gui.LeftMenu.LuckyWheelButton.ButtonBackground.Image,
		"SKIP stud texture"
	)
	t.assertEq(gui.Skip.ButtonScale.ClassName, "UIScale", "SKIP press scale")
	for _, name in { "Goal", "Boosts", "Tide", "Banner", "Toast" } do
		t.assertEq(gui[name].Message.Text, "", "await live text for " .. name)
		t.assertEq(gui[name].ToastScale.ClassName, "UIScale", "imported notice scale " .. name)
	end
	t.assertEq(gui.Skip.HitTarget.Active and gui.Skip.HitTarget.Interactable, true, "SKIP target accepts input")
	t.assertEq(gui.Tide.Weather.ClassName, "TextLabel", "weather and night line")
	t.assertEq(gui.Income.Amount.Text, "+0/s", "income counter")
	t.assertEq(gui.Coins.Amount.Text, "0", "coins counter")
	for _, size in
		{
			{ 1920, 1080 },
			{ 844, 390 },
			{ 390, 844 },
			{ 1280, 720 },
			{ 748, 369 },
			{ 390, 763 },
			{ 375, 667 },
			{ 568, 320 },
			{ 320, 568 },
			{ 360, 640 },
			{ 1366, 768 },
		}
	do
		local width, height = size[1], size[2]
		local plan = LayoutPlan.hud(width, height)
		local boxes = plan.boxes
		local tag = `HUD {width}x{height}`
		t.assertEq(
			boxes.Night == nil and boxes.Weather == nil and boxes.Tide ~= nil,
			true,
			tag .. " has a single event panel"
		)
		t.assertEq(
			HudModel.weatherLine("Rain 5:04", "Night in 1:02"),
			"Rain 5:04 · Night in 1:02",
			tag .. " merges night"
		)
		local names = {
			"Coins",
			"Income",
			"Goal",
			"Tide",
			"Surging",
			"Boosts",
			"Status",
			"Hint",
			"Dial",
			"Power",
			"Hand",
			"Auto",
			"Settings",
			"Skip",
		}
		for _, name in LayoutPlan.rails do
			table.insert(names, name)
			t.assertEq(
				bindings[name].panel.Icon.Image ~= "" and bindings[name].panel.Label.TextScaled,
				true,
				tag .. " imported art and text for " .. name
			)
		end
		t.assertEq(boxes.Jobs.w, boxes.Aquarium.x + boxes.Aquarium.w - boxes.Shop.x, tag .. " spans both columns")
		t.assertEq(boxes.Shop.w, boxes.Shop.h, tag .. " square tile")
		t.assertEq(boxes.Index ~= nil and bindings.Index ~= nil, true, tag .. " collection shortcut")
		t.assertEq(boxes.Visit.x > plan.width / 2 and boxes.Shop.x < plan.width / 2, true, tag .. " split rails")
		local function bounds(name: string)
			local b = boxes[name]
			local pad = if name == "Hint" or name == "Hand" then 0 else hud.stroke
			local pulse = if name == "Skip" then 0.05 elseif bindings[name] then 0.025 else 0
			local dx, dy = pad + (b.w / 2 + pad) * pulse, pad + (b.h / 2 + pad) * pulse
			return b.x - dx, b.y - dy, b.x + b.w + dx, b.y + b.h + dy
		end
		for i, name in names do
			local b = boxes[name]
			local x, y, right, bottom = bounds(name)
			t.assertEq(
				x >= 0 and y * plan.scale >= 48 and right * plan.scale <= width and bottom * plan.scale <= height,
				true,
				tag .. " fits " .. name
			)
			if name == "Skip" or bindings[name] then
				t.assertEq(math.min(b.w, b.h) * plan.scale >= 44, true, tag .. " touch " .. name)
			end
			for j = 1, i - 1 do
				local other = names[j]
				local x2, y2, r2, b2 = bounds(other)
				t.assertEq(
					right <= x2 or r2 <= x or bottom <= y2 or b2 <= y,
					true,
					`{tag} separates {name} and {other}`
				)
			end
		end
		t.assertEq(
			boxes.Skip.x > plan.width / 2 and boxes.Skip.y > plan.height * 0.70,
			true,
			tag .. " right thumb reach"
		)
	end
	t.assertEq(LayoutPlan.kind(390, 844), "portrait", "portrait phone")
	t.assertEq(LayoutPlan.kind(844, 390), "landscape", "landscape phone")
	t.assertEq(LayoutPlan.frame(390, 844).revealW, 0.8, "portrait reveal width")
	t.assertEq(LayoutPlan.frame(844, 390).icon, 44, "touch target")
	t.assertEq(InputMap.menu("DPadUp"), "Aquarium", "d-pad up opens the aquarium")
	t.assertEq(InputMap.menu("DPadRight"), "Shop", "d-pad right opens the shop")
	t.assertEq(InputMap.menu("DPadDown"), "Lakes", "d-pad down opens lakes")
	t.assertEq(InputMap.menu("DPadLeft"), "Quests", "d-pad left opens quests")
	t.assertEq(InputMap.auto("ButtonL1"), true, "LB toggles auto")
	t.assertEq(InputMap.lock("ButtonA"), true, "A locks the meter")
	t.assertEq(InputMap.reveal("ButtonX"), "Place", "X places")
	t.assertEq(InputMap.reveal("ButtonB"), "Sell", "B sells and asks for confirm")
	t.assertEq(FocusPlan.revealDefault(), "Place", "console reveal starts on Place")
	t.assertEq(FocusPlan.revealDefault() == "Sell", false, "console reveal does not start on Sell")

	t.assertNear(AudioPlan.bounceRate(1), 1, 1e-9, "first bounce is the root pitch")
	t.assertNear(AudioPlan.bounceRate(25), AudioPlan.bounceRate(40), 1e-9, "pitch caps at +24 semitones")
	t.assertEq(AudioPlan.asset("plip"), 9120507364, "plip uses the uploaded asset")
	t.assertEq(Audio.groups.music, "Music", "music bus")
	t.assertEq(AudioPlan.volume(80), 0.8, "sfx slider maps to a volume")

	local look = CreatureLook.resolve(101, false)
	t.assertEq(look.source, "blocks", "missing upload uses blocks")
	t.assertEq(look.blocks[1].color, "#A8F679", "placeholder uses the body palette")
	local rarityCount = 0
	local blushCount = 0
	local tealCount = 0
	for _, piece in look.blocks do
		if piece.name == "Rarity" and piece.color == "#B9AFC9" then
			rarityCount = rarityCount + 1
		elseif piece.name == "Blush" then
			blushCount = blushCount + 1
		elseif piece.name == "Teal" then
			tealCount = tealCount + 1
		end
	end
	t.assertEq(rarityCount, 1, "block fallback keeps the common rarity stud")
	t.assertEq(blushCount, 2, "blush is two cheek blocks")
	t.assertEq(tealCount, 1, "teal is one accent block")
	t.assertEq(CreatureModels.byId[101].file, "art/models/creatures/101_mossback_minnow.fbx", "mesh file path")
	t.assertEq(CreatureModels.byId[101].slots.Blush, "#FF9EC7", "blush slot")
	t.assertEq(CreatureModels.byId[101].slots.Teal, "#2FD6C3", "teal slot")
	t.assertEq(CreatureModels.byId[101].meshAssetId, 0, "mesh id waits for upload")
	local huge = CreatureLook.resolve(109, true)
	t.assertEq(huge.scale, 2, "huge is double scale")
	local saved = CreatureModels.byId[103].meshAssetId
	CreatureModels.byId[103].meshAssetId = 42
	local mesh = CreatureLook.resolve(103, false)
	t.assertEq(mesh.source, "mesh", "uploaded mesh is used")
	t.assertEq(mesh.meshId, "rbxassetid://42", "mesh content id")
	CreatureModels.byId[103].meshAssetId = saved

	t.assertEq(AquariumLod.band(79), "full", "full motion inside 80 studs")
	t.assertEq(AquariumLod.band(80), "slow", "4 Hz from 80 studs")
	t.assertEq(AquariumLod.band(200), "hidden", "hidden past 200 studs")
	local skips, perfects, best = ThrowRead.tally({
		{ perfect = true },
		{ perfect = true },
		{ perfect = false },
		{ perfect = true },
	})
	t.assertEq(skips, 4, "skip count")
	t.assertEq(perfects, 3, "perfect count")
	t.assertEq(best, 2, "best chain")
	t.assertEq(ThrowRead.zoneName(3), "Far", "zone 3 is Far")

	local snap = ClientStore.applySnapshot(ClientStore.empty(), {
		coins = 10,
		incomePerSec = 2,
		data = {
			slots = 6,
			filter = 0,
			nightLight = 0,
			stone = 1,
			launcher = 1,
			lake = 1,
			streak = 0,
			throwsDone = 0,
			autoSkip = 0,
			skipSpeed = 1,
			autoSell = 1,
			showStones = 1,
			announcements = 1,
			pendingOffline = 0,
			ownedStones = { 1 },
			ownedLaunchers = { 1 },
			quests = { daily = {}, weekly = {} },
		},
		inventory = {},
		index = {},
		unlockedLakes = { 1 },
		plots = {},
		world = {
			weather = 0,
			weatherEndsAt = 0,
			surging = {},
			surgingEndsAt = 0,
			tide = 0,
			tideEndsAt = 0,
			event = 0,
		},
		boosts = {
			earnedBaitSec = 0,
			earnedPotionSec = 0,
			earnedSuperSec = 0,
			paidPotionSec = 0,
			paidSuperSec = 0,
			friendMult = 1,
			serverLuckMult = 1,
		},
		clipCam = 1,
		flashes = 0,
		shake = 60,
		numbers = 1,
		autoSkipPass = false,
		turboPass = false,
		extraSlotsPass = false,
		doubleOfflinePass = false,
		plotId = 1,
		bucketCap = 50,
	})
	t.assertEq(snap.ready, true, "snapshot marks the HUD ready")
	t.assertEq(snap.music, 60, "music stays when the wire omits it")
	local round = ClientStore.applySnapshot(snap, {
		coins = 10,
		music = 0,
		sfx = 80,
		ui = 70,
		autoPlace = 1,
		boosts = {
			groupMult = 1.05,
			earnedPotionSec = 0,
			paidPotionSec = 0,
			earnedSuperSec = 0,
			paidSuperSec = 0,
		},
	})
	t.assertEq(round.music, 0, "music 0 round-trips")
	t.assertEq(round.autoPlace, 1, "auto-place 1 round-trips")
	t.assertEq(round.groupMult, 1.05, "group multiplier is kept")
	local kept = ClientStore.applySnapshot(round, { coins = 11 })
	t.assertEq(kept.music, 0, "omitted music leaves the previous value")
	local world = ClientStore.applyWorld(kept, {
		weather = 4,
		weatherEndsAt = 0,
		surging = { 207, 0, 0 },
		surgingEndsAt = 0,
		tide = 0,
		tideEndsAt = 0,
		event = 0,
		eventEndsAt = 0,
		resolvedTideMult = 0,
	})
	t.assertEq(world.weather, 4, "world weather is applied")
	t.assertEq(world.surging[1], 207, "world surging is applied")
	local prior = OddsModel.fingerprint(kept.lake, kept.surging[kept.lake] or 0, kept.weather)
	t.assertEq(
		OddsModel.stale(prior, world.lake, world.surging[world.lake] or 0, world.weather),
		true,
		"world payload makes the odds fingerprint stale"
	)
	world.throwsDone = 9
	local traveled = ClientStore.applyDelta(world, {
		lake = 2,
		unlockedLakes = { 1, 2 },
		throwsDone = 0,
	})
	t.assertEq(traveled.lake, 2, "delta sets the current lake")
	t.assertEq(traveled.throwsDone, 0, "delta keeps throws at 0")
	local travelOn = false
	for _, row in LakeModel.rows(traveled) do
		if row.id == "lake:1:travel" and row.enabled then
			travelOn = true
		end
	end
	t.assertEq(travelOn, true, "unlocked lake can travel")
	local tankState = ClientStore.applyTank(traveled, {
		plot = 1,
		slots = {
			{ creatureId = 101, muts = {}, shiny = false, huge = false },
		},
		decor = {},
		shells = 0,
	})
	tankState.plotId = 1
	local placed = AquariumController.wanted(tankState)
	t.assertEq(placed[1] ~= nil and placed[1].creatureId, 101, "tank update fills slot 1")
	local shelled = ClientStore.applyDelta(tankState, { shellPlot = 2 })
	t.assertEq(shelled.shellsGiven[2], true, "a shell marks the plot")
	t.assertEq(shelled.shellsToday, 1, "a shell counts toward the daily cap")
	t.assertEq(QuotePrompt.allow(false, true, true, false, 10), false, "failed policy does not prompt luck potion")
	t.assertEq(QuotePrompt.allow(true, false, true, false, 0), false, "product id 0 does not prompt")
	t.assertEq(QuotePrompt.allow(false, true, false, true, 79), true, "restricted starter still prompts")
	local giftState = ClientStore.empty()
	giftState.slots = 6
	giftState.inventory = {
		{ uid = 1, creatureId = 101, muts = {}, shiny = false, huge = false, locked = false, slot = 1 },
		{ uid = 2, creatureId = 102, muts = {}, shiny = false, huge = false, locked = true, slot = 0 },
		{ uid = 3, creatureId = 103, muts = {}, shiny = false, huge = false, locked = false, slot = 0 },
	}
	local function hasGift(giftRows): boolean
		for _, row in giftRows do
			if string.sub(row.id, 1, 5) == "gift:" then
				return true
			end
		end
		return false
	end
	t.assertEq(hasGift(AquariumModel.rows(giftState, 1, false, false)), false, "placed creatures hide gift")
	t.assertEq(hasGift(AquariumModel.rows(giftState, 2, false, false)), false, "locked creatures hide gift")
	t.assertEq(hasGift(AquariumModel.rows(giftState, 3, false, false)), true, "a free creature can be gifted")
	local serverBanner = AnnounceText.banner("ServerLuck", "Mika", 0, {}, 0, 600)
	t.assertEq(serverBanner, "Mika · Server Luck ×2 · 10:00", "server luck banner")
	t.assertEq(string.find(Strings.hud.bannerServer, "×2", 1, true) == nil, true, "banner multiplier is a placeholder")
	t.assertEq(string.find(Strings.skip.zoneShore, "×4", 1, true) == nil, true, "shore multiplier is a placeholder")
	local sx, _ox, sy, oy, rowMin = LayoutPlan.menu("Settings", 390, 844)
	t.assertEq(rowMin, 84, "portrait settings rows are 84")
	t.assertEq(sx, 0.92, "portrait settings width")
	local _dx, shopW, _dy, shopH, shopRow = LayoutPlan.menu("Shop", 1920, 1080)
	t.assertEq(shopW, 1100, "desktop shop width")
	t.assertEq(shopH, 864, "desktop shop height")
	t.assertEq(shopRow, 44, "shop rows stay at least 44")
	local _ix, indexW = LayoutPlan.menu("Index", 1920, 1080)
	t.assertEq(indexW, 1160, "desktop index width")
	t.assertEq(sy, 0.88, "settings height scale")
	t.assertEq(oy, 0, "portrait settings has no height offset")
	t.assertEq(Boosts.serverLuck.mult, 2, "server luck config is ×2")
	local bumped = ClientStore.applySetting(snap, "Music", 40)
	t.assertEq(bumped.music, 40, "setting write")
	t.assertEq(snap.music, 60, "setting write does not mutate the previous state")
end
