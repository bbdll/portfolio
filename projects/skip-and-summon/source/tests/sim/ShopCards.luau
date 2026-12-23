--!strict

-- Shop cards: exact price, Details before Buy, fail closed, owned passes.

return function(t: any)
	local ShopModel = t.load("common/client/Util/ShopModel.luau")
	local ClientStore = t.load("common/client/Util/ClientStore.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")
	local FloatPlan = t.load("common/client/Util/FloatPlan.luau")
	local TextScale = t.load("common/client/Util/TextScale.luau")

	local function findRow(rows, id: string)
		for _, row in rows do
			if row.id == id or row.text == id then
				return row
			end
		end
		return nil
	end

	local open = ClientStore.empty()
	open.restricted = false
	open.unlocked = { [1] = true }
	local boosts = ShopModel.rows(open, "Boosts")
	local potion = findRow(boosts, "Luck Potion")
	t.assertEq(potion ~= nil, true, "luck potion card")
	assert(potion ~= nil, "luck potion")
	t.assertEq(string.find(potion.detail, "39 R$", 1, true) ~= nil, true, "exact potion price")
	t.assertEq(string.find(potion.detail, Strings.shop.soon, 1, true) ~= nil, true, "unpublished potion is Coming soon")
	t.assertEq(string.find(potion.detail, "Buy", 1, true) == nil, true, "potion card is not Buy")
	t.assertEq(string.sub(potion.art, 1, 5), "icon:", "potion icon")

	open.oneTime = { StarterPack = true }
	local hidden = ShopModel.rows(open, "Boosts", { pending = "", thanks = "" })
	local starter = findRow(hidden, "Starter Pack")
	t.assertEq(starter ~= nil, true, "starter card")
	assert(starter ~= nil, "starter")
	t.assertEq(starter.enabled, false, "bought starter cannot buy again")
	t.assertEq(string.find(starter.detail, Strings.shop.already, 1, true) ~= nil, true, "already bought")

	local robux = ShopModel.rows(open, "Robux")
	local ripple = findRow(robux, "Ripple")
	t.assertEq(ripple ~= nil, true, "ripple card")
	assert(ripple ~= nil, "ripple")
	t.assertEq(ripple.enabled, false, "range price holds Buy")
	t.assertEq(string.find(ripple.detail, "R$", 1, true) == nil, true, "range is not a checkout price")
	local serverPass = findRow(robux, "pass:AutoSkip")
	t.assertEq(serverPass ~= nil, true, "auto skip card")
	assert(serverPass ~= nil, "auto skip")
	t.assertEq(serverPass.enabled, false, "unpublished pass is Coming soon")
	t.assertEq(string.find(serverPass.detail, Strings.shop.soon, 1, true) ~= nil, true, "pass Coming soon copy")
	t.assertEq(string.find(serverPass.detail, "199 R$", 1, true) ~= nil, true, "auto skip price")

	open.autoSkipPass = true
	local ownedRows = ShopModel.rows(open, "Robux")
	local owned = findRow(ownedRows, "pass:AutoSkip")
	t.assertEq(owned ~= nil, true, "owned pass card")
	assert(owned ~= nil, "owned pass")
	t.assertEq(owned.enabled, false, "owned pass is not Buy")
	t.assertEq(string.find(owned.detail, Strings.shop.owned, 1, true) ~= nil, true, "owned label")

	local closed = ClientStore.empty()
	closed.restricted = true
	local blocked = ShopModel.rows(closed, "Robux")
	for _, row in ShopModel.rows(closed, "Boosts") do
		table.insert(blocked, row)
	end
	local splash = false
	local restrictedStarter = false
	local paidStarter = false
	for _, row in blocked do
		if row.text == "Coin Splash S" or row.text == "Coin Splash M" or row.text == "Coin Splash L" then
			splash = true
		end
		if row.text == "Restricted Starter" then
			restrictedStarter = true
		end
		if row.text == "Starter Pack" then
			paidStarter = true
		end
	end
	t.assertEq(splash, false, "coin splash hidden while restricted")
	t.assertEq(paidStarter, false, "paid starter hidden while restricted")
	t.assertEq(restrictedStarter, true, "restricted starter shows when confirmed restricted")
	local allowed = ShopModel.rows(open, "Robux")
	local shownRestricted = false
	for _, row in allowed do
		if row.text == "Restricted Starter" then
			shownRestricted = true
		end
	end
	t.assertEq(shownRestricted, false, "restricted starter stays hidden for allowed players")
	t.assertEq(ShopModel.footer(closed, "Boosts"), Strings.shop.restrictedFooter, "fail-closed footer")

	local private = findRow(robux, "private:server")
	t.assertEq(private ~= nil, true, "private server card")
	assert(private ~= nil, "private server")
	t.assertEq(string.find(private.detail, "50 R$", 1, true) ~= nil, true, "private server price")
	t.assertEq(private.enabled, false, "private server has no developer-product prompt")

	t.assertEq(FloatPlan.cap, 12, "float cap")
	t.assertEq(FloatPlan.admit(12, false), false, "the 13th float waits")
	t.assertEq(FloatPlan.admit(3, true), true, "low-end still shows a few")
	t.assertEq(FloatPlan.admit(4, true), false, "low-end cap")
	t.assertEq(FloatPlan.ready(2, 1), true, "float interval elapsed")
	t.assertEq(TextScale.factor("Enum.PreferredTextSize.Large"), 1.5, "150% text")
	t.assertEq(TextScale.factor("Enum.PreferredTextSize.Medium"), 1, "default text scale")
	t.assertEq(Strings.shop.stale, "Details changed. Review again.", "stale quote copy")
end
