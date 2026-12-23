--!strict

-- Offline watermark (GDD §14.7): backward clock, cap, both claim paths, pass bought while away.

-- any: runner harness
return function(t: any)
	local Offline = t.load("common/server/Offline.luau")
	local Profile = t.load("common/server/ProfileSchema.luau")
	local Snapshot = t.load("common/server/Util/Snapshot.luau")

	local HOUR = 3600
	local CAP = 3 * HOUR

	local function purse(rate: number, paidThrough: number, coinsPass: boolean)
		local data = Profile.template()
		data.Offline.Rate = rate
		data.Offline.PaidThrough = paidThrough
		data.Offline.CoinsPass = coinsPass
		data.Offline.BalanceAtPaidThrough = data.Coins
		return data
	end

	t.assertEq(Offline.capSec(0, false), CAP, "base offline cap is 3h")
	t.assertEq(Offline.capSec(4, false), 6 * HOUR, "Night Light 4 raises the cap to 6h")
	t.assertEq(Offline.capSec(0, true), 6 * HOUR, "Double Offline Cap doubles the 3h base")
	t.assertEq(Offline.capSec(4, true), 12 * HOUR, "Night Light 4 and the pass cap at 12h")

	local back = purse(100, 5000, false)
	back.Offline.Pending = 4
	back.Coins = 9
	back.Offline.BalanceAtPaidThrough = 9
	t.assertEq(Offline.credit(back, 1000), 0, "backward clock credits 0")
	t.assertEq(back.Offline.PaidThrough, 5000, "backward clock leaves the watermark")
	t.assertEq(back.Offline.Pending, 4, "backward clock leaves Pending")
	t.assertEq(back.Coins, 9, "backward clock leaves coins")
	t.assertEq(back.Offline.BalanceAtPaidThrough, 9, "backward clock leaves the saved balance")

	local short = purse(100, 1000, false)
	t.assertEq(Offline.credit(short, 1059), 0, "under 60s credits 0")
	t.assertEq(short.Offline.PaidThrough, 1059, "a short gap still closes")
	t.assertEq(short.Offline.Pending, 0, "a short gap does not fill Pending")

	local capped = purse(10, 0, false)
	t.assertEq(Offline.credit(capped, 12 * HOUR), 32400, "12h away pays the 3h cap")
	t.assertEq(capped.Coins, 0, "offline credit waits in Pending")
	t.assertEq(capped.Offline.Pending, 32400, "Pending holds the capped grant")

	local room = purse(10, 0, false)
	room.Offline.Pending = 100
	t.assertEq(Offline.credit(room, CAP), 32300, "Pending already held counts against the cap")
	t.assertEq(room.Offline.Pending, 32400, "Pending does not exceed one cap payout")

	local night = purse(10, 0, false)
	night.Offline.NightLight = 4
	t.assertEq(Offline.credit(night, 20 * HOUR), 64800, "Night Light 4 pays 6h")

	local both = purse(10, 0, false)
	both.Offline.NightLight = 4
	both.Offline.DoubleOffline = true
	t.assertEq(Offline.credit(both, 20 * HOUR), 129600, "pass and Night Light 4 pay 12h")

	local free = purse(10, 0, false)
	local now = CAP
	t.assertEq(Offline.credit(free, now), 32400, "a pass that is not in the snapshot does not multiply")
	t.assertEq(free.Offline.CoinsPass, false, "credit does not write a pass bought while away")
	Offline.checkpoint(free, now, 10, false, true)
	t.assertEq(free.Offline.Pending, 32400, "checkpoint does not reprice the closed window")
	t.assertEq(free.Offline.CoinsPass, true, "the pass is stored for the next interval")
	t.assertEq(Offline.claim(free, "button"), 32400, "the closed window is claimed at the old rate")
	local added = Offline.credit(free, now + CAP)
	t.assertEq(added, 64800, "the pass bought while away applies on the next interval")

	local paid = purse(10, 0, true)
	t.assertEq(Offline.credit(paid, CAP), 64800, "2x Coins in the logout snapshot doubles that window")

	local rejoined = purse(10, 1000, false)
	local once = Offline.credit(rejoined, 1000 + CAP)
	t.assertEq(once, 32400, "the first rejoin credits the gap")
	t.assertEq(rejoined.Offline.PaidThrough, 1000 + CAP, "the rejoin closes the watermark")
	t.assertEq(Offline.credit(rejoined, 1000 + CAP), 0, "a second rejoin at the same watermark credits 0")
	t.assertEq(rejoined.Offline.Pending, 32400, "the second rejoin does not add Pending")

	local saved = purse(20, 5000, false)
	saved.Coins = 100
	saved.LifetimeCoins = 100
	saved.Offline.BalanceAtPaidThrough = 100
	local crashed = Snapshot.clone(saved)
	local accrued, _rest = Offline.accrueOnline(crashed, 5060, 80, 60, 0)
	t.assertEq(accrued, true, "unsaved online ticks can accrue on a live copy")
	t.assertEq(crashed.Coins > saved.Coins, true, "the crashed copy gained coins that were not saved")
	local restored = Snapshot.clone(saved)
	local gap = Offline.credit(restored, 5000 + HOUR)
	t.assertEq(gap, 21600, "rejoin after a crash pays the saved gap once")
	t.assertEq(restored.Coins, 100, "the crash gap waits in Pending")
	t.assertEq(Offline.credit(restored, restored.Offline.PaidThrough), 0, "rejoin after the saved checkpoint credits 0")

	local button = purse(0, 0, false)
	button.Offline.Pending = 500
	button.Coins = 3
	button.LifetimeCoins = 3
	button.Offline.PaidThrough = 80
	t.assertEq(Offline.claim(button, "button"), 500, "the Claim button pays Pending")
	t.assertEq(button.Coins, 503, "the Claim button moves Pending into Coins")
	t.assertEq(button.LifetimeCoins, 503, "a claim counts as lifetime coins")
	t.assertEq(button.Offline.Pending, 0, "the Claim button clears Pending")
	t.assertEq(button.Offline.BalanceAtPaidThrough, 503, "the claim updates the saved balance")
	t.assertEq(button.Offline.PaidThrough, 80, "a claim does not move the watermark")
	t.assertEq(Offline.claim(button, "button"), 0, "a second claim in the same state pays 0")
	t.assertEq(button.Coins, 503, "the second claim does not grant again")

	local auto = purse(0, 0, false)
	auto.Offline.Pending = 500
	auto.Coins = 3
	auto.LifetimeCoins = 3
	t.assertEq(Offline.claim(auto, "auto"), 500, "the 30s auto-claim pays the same Pending")
	t.assertEq(auto.Coins, button.Coins, "both claim paths grant the same coins")
	t.assertEq(Offline.claim(auto, "auto"), 0, "the auto-claim also pays once")

	local online = Profile.template()
	online.Offline.PaidThrough = 100
	online.Offline.Rate = 1
	online.Offline.Pending = 7
	online.Offline.CoinsPass = false
	local ok, rem = Offline.accrueOnline(online, 102, 2.5, 2, 0)
	t.assertEq(ok, true, "online accrual succeeds")
	t.assertEq(rem, 0, "2.5 coins/s for 2s has no remainder")
	t.assertEq(online.Coins, 5, "online accrual grants the whole coins")
	t.assertEq(online.LifetimeCoins, 5, "online accrual counts as lifetime coins")
	t.assertEq(online.Offline.PaidThrough, 102, "online accrual moves the watermark with the balance")
	t.assertEq(online.Offline.BalanceAtPaidThrough, 5, "online accrual stores the new balance")
	t.assertEq(online.Offline.Pending, 7, "online accrual does not touch Pending")
	t.assertEq(online.Offline.Rate, 1, "online accrual does not rewrite the logout rate")
	t.assertEq(online.Offline.CoinsPass, false, "online accrual does not rewrite the logout pass")

	local fraction = Profile.template()
	fraction.Offline.PaidThrough = 1
	local step1, rem1 = Offline.accrueOnline(fraction, 2, 2.5, 1, 0)
	t.assertEq(step1, true, "a fractional second accrues")
	t.assertEq(fraction.Coins, 2, "2.5 coins/s grants 2 on the first second")
	t.assertEq(rem1, 0.5, "the half coin waits for the next tick")
	local step2, rem2 = Offline.accrueOnline(fraction, 3, 2.5, 1, rem1)
	t.assertEq(step2, true, "the next second keeps the remainder")
	t.assertEq(fraction.Coins, 5, "the remainder plus 2.5 grants 3 more")
	t.assertEq(rem2, 0, "the second tick clears the remainder")

	local reversed = Profile.template()
	reversed.Offline.PaidThrough = 500
	reversed.Coins = 4
	local held, heldRem = Offline.accrueOnline(reversed, 100, 9, 5, 0.25)
	t.assertEq(held, true, "a backward online clock does not fail the tick")
	t.assertEq(heldRem, 0.25, "a backward online clock keeps the remainder")
	t.assertEq(reversed.Coins, 4, "a backward online clock grants nothing")
	t.assertEq(reversed.Offline.PaidThrough, 500, "a backward online clock leaves the watermark")
end
