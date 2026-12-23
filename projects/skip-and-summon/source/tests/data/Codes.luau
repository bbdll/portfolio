--!strict

-- any: runner harness
return function(t: any)
	local CodeRedeem = t.load("common/server/CodeRedeem.luau")
	local Codes = t.load("common/server/Config/Codes.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")

	local data = ProfileSchema.template()
	local coins = data.Coins
	t.assertEq(CodeRedeem.apply(data, "SKIPSTART", Codes), true, "SKIPSTART redeems once")
	t.assertEq(data.Items.LuckyBait, 3, "SKIPSTART grants three Lucky Bait")
	t.assertEq(data.Codes.SKIPSTART, true, "SKIPSTART is marked redeemed")
	t.assertEq(data.Coins, coins, "a code does not grant coins")
	t.assertEq(CodeRedeem.apply(data, "SKIPSTART", Codes), false, "a second SKIPSTART is refused")
	t.assertEq(data.Items.LuckyBait, 3, "a second SKIPSTART does not add bait")
	t.assertEq(CodeRedeem.apply(data, "skipstart", Codes), false, "lowercase codes are refused")
	t.assertEq(CodeRedeem.apply(data, "NOPE", Codes), false, "unknown codes are refused")
	t.assertEq(Codes.SKIPSTART.luckyBait, 3, "the catalog reward is bait")
	t.assertEq(Codes.SKIPSTART.likes, nil, "codes do not reward likes")
	t.assertEq(Codes.SKIPSTART.favorites, nil, "codes do not reward favorites")

	local full = ProfileSchema.template()
	full.Items.LuckyBait = 99
	t.assertEq(CodeRedeem.apply(full, "SKIPSTART", Codes), false, "a full bait stack does not redeem")
	t.assertEq(full.Codes.SKIPSTART, nil, "a full stack does not burn SKIPSTART")
	t.assertEq(full.Items.LuckyBait, 99, "a full stack stays at 99")

	local almost = ProfileSchema.template()
	almost.Items.LuckyBait = 96
	t.assertEq(CodeRedeem.apply(almost, "SKIPSTART", Codes), true, "room for three bait redeems")
	t.assertEq(almost.Items.LuckyBait, 99, "96 bait grants the remaining 3")
	t.assertEq(almost.Codes.SKIPSTART, true, "a full grant marks the code")
	t.assertEq(CodeRedeem.apply(almost, "SKIPSTART", Codes), false, "the second redeem after a full grant is refused")
end
