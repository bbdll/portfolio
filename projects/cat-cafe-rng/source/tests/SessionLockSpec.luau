local SessionLock = require("../src/shared/SessionLock")

local NOW = 1_790_000_000
local STALE = 180

return function(t)
	t.test("kilit yoksa serbest", function()
		t.eq(SessionLock.evaluate(nil, "A", NOW, STALE), "free")
		t.eq(SessionLock.evaluate({}, "A", NOW, STALE), "free")
	end)

	t.test("kendi kilidimiz", function()
		t.eq(SessionLock.evaluate({ jobId = "A", time = NOW - 1000 }, "A", NOW, STALE), "mine")
	end)

	t.test("başka sunucuda taze kilit meşgul", function()
		t.eq(SessionLock.evaluate({ jobId = "B", time = NOW - 10 }, "A", NOW, STALE), "busy")
	end)

	t.test("eski kilit devralınabilir", function()
		t.eq(SessionLock.evaluate({ jobId = "B", time = NOW - STALE }, "A", NOW, STALE), "stale")
	end)

	t.test("bozuk zaman damgası oyuncuyu kilitli bırakmaz", function()
		t.eq(SessionLock.evaluate({ jobId = "B", time = NOW + 10 * STALE }, "A", NOW, STALE), "stale", "gelecek")
		t.eq(SessionLock.evaluate({ jobId = "B", time = "x" }, "A", NOW, STALE), "stale", "tür")
		t.eq(SessionLock.evaluate({ jobId = "B", time = 0 / 0 }, "A", NOW, STALE), "stale", "NaN")
	end)

	t.test("claim ve isOwnedBy", function()
		local session = SessionLock.claim("A", NOW)
		t.ok(SessionLock.isOwnedBy(session, "A"), "A sahibi")
		t.ok(not SessionLock.isOwnedBy(session, "B"), "B değil")
		t.ok(not SessionLock.isOwnedBy(nil, "A"), "nil")
	end)
end
