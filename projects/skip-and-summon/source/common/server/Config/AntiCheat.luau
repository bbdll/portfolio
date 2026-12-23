--!strict

-- GDD §14.5 and §14.6. Thresholds stay on the server so clients cannot read the kick budget.

local AntiCheat = {
	tokenTtlSec = 20,
	latencyAllowanceSec = 0.150,
	lockAngleMinGapSec = 0.120,
	tokenPrefetchSec = 0.3,
	violationWindowThrows = 100,
	kickAfterViolations = 5,
	violationWindowSec = 10 * 60,
	saveProofTimeoutSec = 15,
	receiptRing = 300,
	-- Same flight floor as Config/Pipeline. A throw accepted sooner than this is a cadence break.
	minFlightBaseSec = 0.6,
	minFlightPerBounceSec = 0.18,
	floodWindowSec = 10 * 60,
	floodKickAfter = 30,
}

table.freeze(AntiCheat)
return AntiCheat
