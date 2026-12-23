--!strict

-- any: runner harness
return function(t: any)
	local Economy = t.load("common/server/Services/EconomyService.luau")
	local wallet = { Gems = 10 }
	t.assertEq(Economy:trySpend(wallet, "Gems", math.huge), false, "trySpend rejects infinity")
	t.assertEq(wallet.Gems, 10, "rejected spend leaves balance")
	t.assertEq(Economy:grant(wallet, "Gems", 1.5), false, "grant rejects fraction")
	t.assertEq(wallet.Gems, 10, "rejected grant leaves balance")
	t.assertEq(Economy:grant(wallet, "Gems", 5), true, "grant integer gems")
	t.assertEq(wallet.Gems, 15, "grant adds gems")

	local coins = { Coins = 4 }
	t.assertEq(Economy:trySpend(coins, "Coins", 3), true, "trySpend coins")
	t.assertEq(coins.Coins, 1, "coin spend subtracts")
end
