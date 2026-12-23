local Heist = require("../src/shared/Heist")

local RULES = {
	shieldSeconds = 600,
	pairCooldown = 300,
	victimGrace = 60,
	carryTimeout = 60,
	lockDuration = 60,
	lockCooldown = 120,
}

local function facts(overrides)
	local base = {
		now = 1000,
		sameOwner = false,
		thiefInVictimBase = true,
		thiefNearCreature = true,
		thiefCarrying = false,
		thiefHasFreeSlot = true,
		creatureBusy = false,
		victimShielded = false,
		victimLocked = false,
		victimLastStolenAt = nil,
		pairLastAttemptAt = nil,
	}
	for key, value in overrides do
		base[key] = value
	end
	return base
end

local function snapshot(overrides)
	local base = { elapsed = 5, thiefAlive = true, ownerTouching = false, thiefHome = false, speedViolation = false }
	for key, value in overrides do
		base[key] = value
	end
	return base
end

return function(t)
	t.test("kalkan: yeni oyuncuda kalan süre, bozulunca 0", function()
		t.eq(Heist.shieldRemaining(0, false, RULES), 600)
		t.eq(Heist.shieldRemaining(599, false, RULES), 1)
		t.eq(Heist.shieldRemaining(600, false, RULES), 0)
		t.eq(Heist.shieldRemaining(10, true, RULES), 0, "kalkanlıyken çaldı")
	end)

	t.test("çalma: tüm koşullar sağlanınca izin", function()
		local ok, err = Heist.checkSteal(facts({}), RULES)
		t.ok(ok, "izin")
		t.eq(err, nil)
	end)

	t.test("çalma: her engel kendi hatasını verir", function()
		local cases = {
			{ { sameOwner = true }, "kendi" },
			{ { victimLocked = true }, "kilitli" },
			{ { thiefInVictimBase = false }, "uzak" },
			{ { thiefNearCreature = false }, "uzak" },
			{ { thiefCarrying = true }, "tasiyor" },
			{ { creatureBusy = true }, "mesgul" },
			{ { victimShielded = true }, "kalkan" },
			{ { victimLastStolenAt = 1000 - 59 }, "koruma" },
			{ { pairLastAttemptAt = 1000 - 299 }, "tekrar" },
			{ { thiefHasFreeSlot = false }, "yer" },
		}
		for _, case in cases do
			local ok, err = Heist.checkSteal(facts(case[1]), RULES)
			t.ok(not ok, "reddedilmeli: " .. case[2])
			t.eq(err, case[2])
		end
	end)

	t.test("çalma: kilit konumdan bağımsız ilk engel", function()
		local _, err = Heist.checkSteal(facts({ victimLocked = true, thiefInVictimBase = false, victimShielded = true }), RULES)
		t.eq(err, "kilitli")
	end)

	t.test("çalma: süreler dolunca yeniden izin", function()
		t.ok(Heist.checkSteal(facts({ victimLastStolenAt = 1000 - 60 }), RULES), "koruma bitti")
		t.ok(Heist.checkSteal(facts({ pairLastAttemptAt = 1000 - 300 }), RULES), "5 dk geçti")
	end)

	t.test("iki hırsız aynı yaratığa: ikincisi meşgul görür", function()
		-- Sunucu ilk kabulde yaratığı meşgul işaretler; ikinci istek bu bilgiyle değerlendirilir.
		local first = Heist.checkSteal(facts({}), RULES)
		local second, err = Heist.checkSteal(facts({ creatureBusy = true }), RULES)
		t.ok(first, "ilk kazanır")
		t.ok(not second, "ikinci reddedilir")
		t.eq(err, "mesgul")
	end)

	t.test("taşıma: olay yoksa nil", function()
		t.eq(Heist.evaluateCarry(snapshot({}), RULES), nil)
	end)

	t.test("taşıma: kenar durumları", function()
		t.eq(Heist.evaluateCarry(snapshot({ thiefAlive = false }), RULES), "hirsizOldu")
		t.eq(Heist.evaluateCarry(snapshot({ speedViolation = true }), RULES), "hile")
		t.eq(Heist.evaluateCarry(snapshot({ ownerTouching = true }), RULES), "sahipYakaladi")
		t.eq(Heist.evaluateCarry(snapshot({ thiefHome = true }), RULES), "teslim")
		t.eq(Heist.evaluateCarry(snapshot({ elapsed = 60 }), RULES), "sureDoldu")
		t.eq(Heist.evaluateCarry(snapshot({ elapsed = 59.9 }), RULES), nil)
	end)

	t.test("taşıma: öncelikler (ölüm > hile > yakalanma > teslim > süre)", function()
		t.eq(Heist.evaluateCarry(snapshot({ thiefAlive = false, thiefHome = true, ownerTouching = true }), RULES), "hirsizOldu")
		t.eq(Heist.evaluateCarry(snapshot({ speedViolation = true, thiefHome = true }), RULES), "hile")
		t.eq(Heist.evaluateCarry(snapshot({ ownerTouching = true, thiefHome = true }), RULES), "sahipYakaladi", "savunan kazanır")
		t.eq(Heist.evaluateCarry(snapshot({ thiefHome = true, elapsed = 999 }), RULES), "teslim")
	end)

	t.test("sonuç: sadece geçerli teslim + boş yuva aktarır", function()
		t.eq(Heist.resolve("teslim", true), "aktar")
		t.eq(Heist.resolve("teslim", false), "iade", "teslim anında yuva dolmuş")
		for _, event in { "sahipYakaladi", "hirsizOldu", "hirsizCikti", "kurbanCikti", "sureDoldu", "hile" } do
			t.eq(Heist.resolve(event, true), "iade", event)
		end
	end)

	t.test("hız ihlali eşiği", function()
		-- taşıma hızı 9.6 stud/sn, 0.2 sn: izin verilen 9.6*0.2*1.5+4 = 6.88
		t.ok(not Heist.isSpeedViolation(1.9, 0.2, 9.6), "normal yürüyüş")
		t.ok(not Heist.isSpeedViolation(6.8, 0.2, 9.6), "sınırın altında")
		t.ok(Heist.isSpeedViolation(7, 0.2, 9.6), "sınırın üstünde")
		t.ok(Heist.isSpeedViolation(150, 0.2, 9.6), "ışınlanma")
	end)

	t.test("çok erken teslim", function()
		-- 160 stud, 9.6 stud/sn: en az 160/9.6*0.8 = 13.33 sn
		t.ok(Heist.isTooFast(160, 10, 9.6), "10 sn çok hızlı")
		t.ok(not Heist.isTooFast(160, 14, 9.6), "14 sn makul")
	end)

	t.test("kilit: kilitle, süre, bekleme", function()
		local lock, wait = Heist.tryLock(nil, 100, RULES)
		t.ok(lock ~= nil, "ilk kilit")
		t.eq(wait, nil)
		t.ok(Heist.isLocked(lock, 100), "hemen kilitli")
		t.ok(Heist.isLocked(lock, 159.9), "süre içinde")
		t.ok(not Heist.isLocked(lock, 160), "süre bitti")
		local again, remaining = Heist.tryLock(lock, 170, RULES)
		t.eq(again, nil, "bekleme süresinde reddedilir")
		t.eq(remaining, 110)
		local later = Heist.tryLock(lock, 280, RULES)
		t.ok(later ~= nil, "bekleme bitti")
		t.ok(not Heist.isLocked(nil, 0), "kilit yok")
	end)
end
