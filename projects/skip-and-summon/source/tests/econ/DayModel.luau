--!strict

-- any: runner harness
return function(t: any)
	local Simulate = t.load("tests/econ/lib/Simulate.luau")
	local summary = Simulate.summary()
	Simulate.printReport(summary)
	for _, check in summary.checks do
		t.checkTrue(check.ok, check.name, check.expected, check.actual)
	end
end
