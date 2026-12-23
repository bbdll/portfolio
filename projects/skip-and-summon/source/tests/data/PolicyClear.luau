--!strict

-- PolicyGate.clear fails waiters and drops the running flag (GDD §10.4).

-- any: runner harness
return function(t: any)
	local policy = t.service("PolicyService")
	policy.GetPolicyInfoForPlayerAsync = function(_self, _player)
		return {
			ArePaidRandomItemsRestricted = false,
			IsPaidItemTradingAllowed = true,
		}
	end

	local PolicyGate = t.load("common/server/Services/PolicyGate.luau")
	local PolicyCache = t.load("common/server/PolicyCache.luau")
	-- any: the stand-in only needs Parent for the lookup's leave check.
	local player = { Parent = {} } :: any

	local paid, trade = PolicyGate.lookup(player)
	t.assertEq(paid, "eligible", "a finished lookup opens paid luck")
	t.assertEq(trade, "eligible", "a finished lookup opens trading")
	t.assertEq(PolicyGate.isRunning(player), false, "a finished lookup leaves the running flag false")
	t.assertEq(PolicyGate.canReceivePaidLuck(player), true, "the last finished decision is eligible")

	local closed = PolicyCache.new()
	local ticket = PolicyCache.begin(closed)
	PolicyCache.finish(closed, ticket, "eligible", "eligible")
	PolicyCache.fail(closed)
	t.assertEq(closed.paid, "failed", "fail closes paid luck")
	t.assertEq(closed.trade, "failed", "fail closes trading")
	t.assertEq(PolicyCache.canReceivePaidLuck(closed), false, "a failed cache stays ineligible")
	t.assertEq(
		PolicyCache.finish(closed, ticket, "eligible", "eligible"),
		false,
		"a stale ticket cannot reopen a failed cache"
	)

	PolicyGate.clear(player)
	t.assertEq(PolicyGate.isRunning(player), nil, "clear nils running")
	t.assertEq(PolicyGate.canReceivePaidLuck(player), false, "clear leaves paid luck closed")

	local calls = 0
	local resultB: any = nil
	local waiterErr: any = nil
	local statusBefore = ""
	local statusAfter = ""
	policy.GetPolicyInfoForPlayerAsync = function(_self, _player)
		calls += 1
		if calls ~= 1 then
			return {
				ArePaidRandomItemsRestricted = false,
				IsPaidItemTradingAllowed = true,
			}
		end
		local coB = coroutine.create(function()
			resultB = table.pack(PolicyGate.lookup(player))
		end)
		local okB, errB = coroutine.resume(coB)
		if not okB then
			waiterErr = errB
		end
		statusBefore = coroutine.status(coB)
		PolicyGate.clear(player)
		statusAfter = coroutine.status(coB)
		return {
			ArePaidRandomItemsRestricted = false,
			IsPaidItemTradingAllowed = true,
		}
	end

	local resultA = table.pack(PolicyGate.lookup(player))
	t.assertEq(waiterErr, nil, "the waiter returns without error")
	t.assertEq(statusBefore, "suspended", "the second lookup waits on the in-flight one")
	t.assertEq(statusAfter, "dead", "clear fires the waiter")
	t.assertEq(calls, 1, "a fired waiter does not call PolicyService")
	t.assertEq(resultB[1], "failed", "the waiter fails closed")
	t.assertEq(resultB[2], "failed", "the waiter does not read trading")
	t.assertEq(resultA[1], "failed", "the in-flight lookup cannot publish after clear")
	t.assertEq(resultA[2], "failed", "the in-flight trade result is failed")
	t.assertEq(PolicyGate.isRunning(player), nil, "the finished lookup does not put the player back")
	t.assertEq(PolicyGate.canReceivePaidLuck(player), false, "pending and failed stay ineligible")
end
