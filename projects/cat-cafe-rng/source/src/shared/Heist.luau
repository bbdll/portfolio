--!strict
-- Çalma kuralları, taşıma durum makinesi, üs kilidi zamanlaması ve hile eşikleri. Saf modül:
-- zaman, konum ve durumlar dışarıdan verilir; sunucu (HeistService, BaseLockService) kararları buradan alır.
--
-- Taşıma durum makinesi:
--   Yuvada --(checkSteal ok)--> Taşınıyor --(evaluateCarry olayı)--> resolve: "aktar" | "iade"
--   Taşıma boyunca yaratık KURBANIN kaydında kalır (bellekte "meşgul"); "aktar" tek, yield'siz işlemle yapılır.

local Heist = {}

export type Rules = {
	shieldSeconds: number,
	pairCooldown: number,
	victimGrace: number,
	carryTimeout: number,
	lockDuration: number,
	lockCooldown: number,
}

-- ── Kalkan ─────────────────────────────────────────────────────────────

-- Yeni oyuncu kalkanının kalan süresi (sn). Kalkanlıyken çalmaya kalkan oyuncunun kalkanı kalıcı olarak biter.
function Heist.shieldRemaining(playSeconds: number, shieldBroken: boolean, rules: Rules): number
	if shieldBroken then
		return 0
	end
	return math.max(0, rules.shieldSeconds - playSeconds)
end

-- ── Çalmaya başlama ───────────────────────────────────────────────────

export type StealFacts = {
	now: number,
	sameOwner: boolean, -- kendi yaratığını çalmaya çalışıyor
	thiefInVictimBase: boolean, -- hırsızın karakteri kurbanın üs sınırı içinde (sunucu konumu)
	thiefNearCreature: boolean, -- yaratığa menzil + pay kadar yakın
	thiefCarrying: boolean, -- zaten bir şey taşıyor
	thiefHasFreeSlot: boolean,
	creatureBusy: boolean, -- başka biri taşıyor
	victimShielded: boolean,
	victimLocked: boolean,
	victimLastStolenAt: number?,
	pairLastAttemptAt: number?,
}

export type StealError =
	"kendi"
	| "kilitli"
	| "uzak"
	| "tasiyor"
	| "mesgul"
	| "kalkan"
	| "koruma"
	| "tekrar"
	| "yer"

-- Sıra önemli: kilit konumdan bağımsız her zaman ilk engeldir.
function Heist.checkSteal(f: StealFacts, rules: Rules): (boolean, StealError?)
	if f.sameOwner then
		return false, "kendi"
	end
	if f.victimLocked then
		return false, "kilitli"
	end
	if not f.thiefInVictimBase or not f.thiefNearCreature then
		return false, "uzak"
	end
	if f.thiefCarrying then
		return false, "tasiyor"
	end
	if f.creatureBusy then
		return false, "mesgul"
	end
	if f.victimShielded then
		return false, "kalkan"
	end
	if f.victimLastStolenAt ~= nil and f.now - f.victimLastStolenAt < rules.victimGrace then
		return false, "koruma"
	end
	if f.pairLastAttemptAt ~= nil and f.now - f.pairLastAttemptAt < rules.pairCooldown then
		return false, "tekrar"
	end
	if not f.thiefHasFreeSlot then
		return false, "yer"
	end
	return true, nil
end

-- ── Taşıma ─────────────────────────────────────────────────────────────

export type CarryEvent =
	"teslim" -- hırsız kendi üssüne vardı
	| "sahipYakaladi" -- kurban taşıyıcıya dokundu
	| "hirsizOldu"
	| "hirsizCikti"
	| "kurbanCikti"
	| "sureDoldu"
	| "hile" -- hız/konum ihlali

export type CarrySnapshot = {
	elapsed: number,
	thiefAlive: boolean,
	ownerTouching: boolean,
	thiefHome: boolean,
	speedViolation: boolean,
}

-- Her denetimde çağrılır; olay yoksa nil. Öncelik: ölüm > hile > yakalanma > teslim > süre.
-- Yakalanma teslimden önce gelir: aynı anda olursa savunan kazanır.
function Heist.evaluateCarry(s: CarrySnapshot, rules: Rules): CarryEvent?
	if not s.thiefAlive then
		return "hirsizOldu"
	end
	if s.speedViolation then
		return "hile"
	end
	if s.ownerTouching then
		return "sahipYakaladi"
	end
	if s.thiefHome then
		return "teslim"
	end
	if s.elapsed >= rules.carryTimeout then
		return "sureDoldu"
	end
	return nil
end

export type CarryOutcome = "aktar" | "iade"

-- Sadece geçerli bir teslim ve hedefte boş yuva varsa aktarılır; diğer her durumda yaratık sahibinde kalır.
function Heist.resolve(event: CarryEvent, thiefHasFreeSlot: boolean): CarryOutcome
	if event == "teslim" and thiefHasFreeSlot then
		return "aktar"
	end
	return "iade"
end

-- ── Hile eşikleri ──────────────────────────────────────────────────────

-- İki denetim arasında yatay yer değiştirme, taşıma hızına göre imkânsız mı? (%50 pay + 4 stud gecikme payı)
function Heist.isSpeedViolation(horizontalDistance: number, dt: number, carrySpeed: number): boolean
	return horizontalDistance > carrySpeed * dt * 1.5 + 4
end

-- Teslim, alma noktasından düz çizgi mesafesine göre çok mu erken? (en az mesafe / hız × 0.8)
function Heist.isTooFast(straightDistance: number, elapsed: number, carrySpeed: number): boolean
	return elapsed < straightDistance / carrySpeed * 0.8
end

-- ── Üs kilidi ──────────────────────────────────────────────────────────

export type LockState = { lockedUntil: number, readyAt: number }

function Heist.isLocked(lock: LockState?, now: number): boolean
	return lock ~= nil and now < lock.lockedUntil
end

-- Kilitlemeyi dener. Başarılıysa yeni durum; değilse nil ve kalan bekleme (sn).
function Heist.tryLock(lock: LockState?, now: number, rules: Rules): (LockState?, number?)
	if lock ~= nil and now < lock.readyAt then
		return nil, lock.readyAt - now
	end
	return { lockedUntil = now + rules.lockDuration, readyAt = now + rules.lockDuration + rules.lockCooldown }, nil
end

return Heist
