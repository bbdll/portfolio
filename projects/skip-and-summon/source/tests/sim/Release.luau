--!strict
local rb = require("@lune/roblox")
local fs = require("@lune/fs")

-- any: tests/run harness
return function(t: any)
	local function read(path: string)
		return fs.readFile(t.root .. "/" .. path)
	end
	local hud = rb.deserializeModel(read("places/main/MainHUD.rbxm"))[1]
	local images, unsafe = 0, 0
	for _, v in hud:GetDescendants() do
		if v:IsA("ImageLabel") or v:IsA("ImageButton") then
			images += 1
		end
		if
			v:IsA("LuaSourceContainer")
			or v:IsA("RemoteEvent")
			or v:IsA("RemoteFunction")
			or v:IsA("BindableEvent")
			or v:IsA("BindableFunction")
		then
			unsafe += 1
		end
	end
	t.assertEq(images, 305, "intact imported HUD images")
	t.assertEq(unsafe, 0, "no imported executable or messaging objects")
	t.assertEq(hud.Skip.Label.FontFace.Family, "rbxasset://fonts/families/Montserrat.json", "Skip family")
	t.assertEq(hud.Skip.Label.FontFace.Weight, rb.Enum.FontWeight.Heavy, "Skip weight")
	local root = rb.deserializeModel(read("places/main/world/Map.rbxm"))[1]
	for _, stall in { "Shop_Stones", "Shop_Launchers", "Shop_TankDecor" } do
		t.assertEq(root.Map.Hub.Shops[stall].Pad:IsA("BasePart"), true, stall .. " browse pad")
	end
	local water = root.Map.Hub.PebblePond.Water
	t.assertNear(water.CFrame.Position.Y + water.Size.Y / 2, -0.88, 0.0001, "actual casting waterline")
	local models = t.load("common/shared/Config/WorldModels.luau")
	local used = {}
	local signs, panes, files = 0, 0, 0
	for _, v in root:GetDescendants() do
		local key = v:GetAttribute("WorldModel")
		if key then
			assert(models[key], key)
			used[key] = true
		end
		if v:GetAttribute("Inscription") then
			assert(key, v.Name)
			signs += 1
		end
		if v:IsA("BasePart") and v.Material == rb.Enum.Material.Glass then
			panes += 1
			assert(math.abs(v.Transparency - 0.59) < 0.001, v:GetFullName())
		end
	end
	for key, spec in models do
		assert(used[key] and fs.isFile(t.root .. "/art/models/world/" .. spec.file), key)
		files += 1
	end
	t.assertEq(files, 51, "FBX keys placed in Map")
	t.assertEq(signs, 53, "inscriptions attached to model slots")
	t.assertEq(panes, 104, "ice glass panes")
	local net = read("common/shared/Net/Client.luau")
	for name, controller in { PetState = "Pet", FunState = "Fun", FunPing = "Fun" } do
		local source = read("common/client/Controllers/" .. controller .. "Controller.luau")
		assert(net:match(name .. " = table.freeze%({%s+On = noop"))
		t.assertEq(source:find("Net." .. name .. ".On(", 1, true) ~= nil, true, name .. " uses Zap listener")
	end
	local audio = t.load("common/client/Util/AudioPlan.luau")
	for _, key in { "whoosh", "bedMistwood", "bedGlacier" } do
		t.assertEq(audio.asset(key), 0, key .. " pending, silent")
	end
	local data = t.load("common/server/ProfileSchema.luau").template()
	local referral = t.load("common/server/Referral.luau")
	local invitee = t.load("common/server/ProfileSchema.luau").template()
	invitee.Aquarium.Placed = { 1, 2, 3, 4, 5, 6 }
	t.assertEq(referral.qualify(invitee, 1, 1), false, "no self referral")
	t.assertEq(referral.qualify(invitee, 1, 2), false, "wait for 30 minutes")
	invitee.PlaytimeSec = 1800
	invitee.Aquarium.Placed[4] = 0
	t.assertEq(referral.qualify(invitee, 1, 3), false, "wait for six creatures")
	t.assertEq(invitee.Social.Referrer, 2, "original inviter retained")
	invitee.Aquarium.Placed[4] = 4
	t.assertEq(referral.qualify(invitee, 1, 0), true, "earned pack across sessions")
	t.assertEq(referral.qualify(invitee, 1, 0), false, "one pack for invitee")
	t.assertEq(invitee.Items.LuckPotionEarned, 2, "two earned potions")
	t.assertEq(invitee.Cosmetics.Owned.Ripple, true, "Ripple granted")
	local inviter = t.load("common/server/ProfileSchema.luau").template()
	t.assertEq(referral.receive(inviter, 2, 1), true, "inviter rewarded")
	t.assertEq(referral.receive(inviter, 2, 1), false, "redelivery deduplicated")
	for uid = 3, 15 do
		referral.receive(inviter, 2, uid)
	end
	t.assertEq(inviter.Social.ReferralsRewarded, 10, "inviter cap")
	t.assertEq(inviter.Items.LuckPotionEarned, 20, "no excess potions")
	local login = t.load("common/server/LoginStreak.luau")
	local event = t.load("common/shared/Config/Events.luau").byId[1]
	local now = event.startsAt
	for i = 0, 7 do
		local day = now + i * 86400
		t.assertEq(login.available(data, day), i % 7 + 1, "login preview " .. i)
		t.assertEq(login.claim(data, day, 1), i % 7 + 1, "login claim " .. i)
		t.assertEq(login.available(data, day), 0, "no duplicate claim " .. i)
	end
	local rules = t.load("common/server/ShopRules.luau")
	rules.earnMoon(data, now - 1, 20, { event.mutationId })
	t.assertEq(data.Event.Shards, 0, "no shards outside window")
	for _ = 1, 20 do
		rules.earnMoon(data, now, 20, { event.mutationId })
	end
	t.assertEq(data.Event.Shards, 200, "throws, bounces and Blood")
	t.assertEq(data.Event.Claimed["200"], true, "first milestone")
	t.assertEq(rules.buyOffer(data, 3, now), true, "buy event bait")
	t.assertEq(rules.moonProgress(data), 200, "spending preserves progress")
	local before = data.Items.LuckyBait
	rules.syncMoon(data, now + event.windowSec + event.expireDays * 86400)
	t.assertEq(data.Items.LuckyBait, before + 3, "convert leftover shards")
	t.assertEq(data.Event.Shards, 0, "no duplicate conversion")
	local store = t.load("common/client/Util/ClientStore.luau")
	local quests = t.load("common/client/Util/QuestModel.luau")
	local shop = t.load("common/client/Util/ShopModel.luau")
	local state = store.applyDelta(
		store.empty(),
		{ items = { luckyBait = 1, luckPotionPaid = 1 }, moon = { earned = 300, shards = 300, owned = {} }, streak = 1 }
	)
	local aquarium = t.load("common/client/Util/AquariumModel.luau")
	state.plotId = 1
	state = store.applyTank(state, { plot = 1, decor = { 0, 0, 0, 0, 0, 0 } })
	local count, _, first = aquarium.decorStatus(state)
	t.assertEq(count, 0, "empty slots do not fill decor")
	t.assertEq(first, 1, "first spot available")
	state = store.applyTank(state, { plot = 1, decor = { 3, 0, 1, 0, 0, 0 } })
	local usedCount, style, free = aquarium.decorStatus(state)
	t.assertEq(usedCount, 2, "occupied decor count")
	t.assertEq(style, 4, "decor style")
	t.assertEq(free, 2, "first free gap")
	local flow = t.load("common/client/Util/ShopFlow.luau")
	for _, id in { "moon:1", "use:LuckyBait:Earned" } do
		t.assertEq(flow.pickFirst(id, false, "Shop"), true, "select before spending")
		t.assertEq(flow.detail(id, true), "detail:" .. id, "show action")
	end
	state.restricted = true
	local boosts = shop.rows(state, "Boosts")
	t.assertEq(boosts[1].id, "use:LuckyBait:Earned", "earned boost actionable")
	for _, row in boosts do
		assert(row.id ~= "use:LuckPotion:Paid", "restricted paid boost")
	end
	t.assertEq(shop.rows(state, "Moon")[1].enabled, true, "affordable Moon offer")
	t.assertEq(quests.rows(state, "Login")[1].id, "login:claim", "preview claim action")
	state.daily = { { id = "Chain", goal = 17, progress = 16, claimed = false } }
	t.assertEq(quests.rows(state, "Daily")[1].enabled, false, "server goal retained")
	local hint = quests.rows(state, "Story")[1].detail
	state.throwsDone = 1
	t.assertEq(quests.rows(state, "Story")[1].detail ~= hint, true, "first story unlocked")
	t.assertEq(quests.rows(state, "Codes")[2].id, "code:submit", "code action")
end
