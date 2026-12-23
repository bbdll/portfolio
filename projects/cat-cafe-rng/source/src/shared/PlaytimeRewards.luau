--!strict
-- S5.6 Oynama süresi ödülleri (kullanıcı 2026-09-27: "AUTO oyunda 30 dakika durulunca verilsin, öncesine birkaç
-- ödül yap"). Oturum içi süre (sunucu: ctx.session.joinedAt'tan) basamaklarında hediye; 30. dakikada ilk kez
-- AUTO kalıcı açılır (data.claims "auto_unlock"), sonraki oturumlarda 30. dakika büyük hediye.
-- Elmas toplamı küçük tutuldu (1. saat elmas hedefi 25–40). Saf modül: Roblox API'si ve require yok.

local PlaytimeRewards = {}

PlaytimeRewards.AUTO_CLAIM = "auto_unlock"

export type Step = { minutes: number, rewards: { string }?, boxes: { [string]: number }?, diamonds: number?, auto: boolean? }

-- Basamaklar (altın liste: sıra sabit; içerik ayarlanabilir). rewards: Quests ödül kimlikleri.
-- 2026-09-28: alınanlar günlük (yeniden girişle tekrar alınmaz) olduğu için kutular dolgunlaştırıldı.
PlaytimeRewards.STEPS = {
	{ minutes = 1, rewards = { "star_treats_50" }, diamonds = 1 },
	{ minutes = 3, boxes = { cozy = 2 } },
	{ minutes = 5, rewards = { "mini_snack" }, diamonds = 2 },
	{ minutes = 10, boxes = { cozy = 3 } },
	{ minutes = 15, rewards = { "lucky_sip" } },
	{ minutes = 20, boxes = { fancy = 2 }, diamonds = 3 },
	{ minutes = 25, rewards = { "star_treats_250" } },
	{ minutes = 30, boxes = { fancy = 2 }, auto = true },
} :: { Step }
-- 30. dakika, AUTO zaten açıksa (sonraki oturumlar): büyük hediye.
PlaytimeRewards.REPEAT_FINAL = { minutes = 30, boxes = { royal = 1 }, diamonds = 5 } :: Step

-- step basamağının ödülü (AUTO açıksa son basamak REPEAT_FINAL).
function PlaytimeRewards.reward(step: number, autoUnlocked: boolean): Step?
	local s = PlaytimeRewards.STEPS[step]
	if s and s.auto and autoUnlocked then
		return PlaytimeRewards.REPEAT_FINAL
	end
	return s
end

-- Alınabilir mi? reason: "not_found" | "already_claimed" | "not_ready".
function PlaytimeRewards.canClaim(step: number, elapsed: number, claimed: { [number]: boolean }): (boolean, string?)
	local s = PlaytimeRewards.STEPS[step]
	if not s then
		return false, "not_found"
	end
	if claimed[step] then
		return false, "already_claimed"
	end
	if elapsed < s.minutes * 60 then
		return false, "not_ready"
	end
	return true, nil
end

-- Arayüz: sıradaki alınmamış basamak, kalan sn, hazır mı; ayrıca hazır basamak sayısı.
function PlaytimeRewards.status(elapsed: number, claimed: { [number]: boolean }): { step: number?, secondsLeft: number, ready: boolean, readyCount: number }
	local nextStep, readyCount = nil, 0
	for i, s in PlaytimeRewards.STEPS do
		if not claimed[i] then
			if elapsed >= s.minutes * 60 then
				readyCount += 1
			end
			nextStep = nextStep or i
		end
	end
	if not nextStep then
		return { step = nil, secondsLeft = 0, ready = false, readyCount = 0 }
	end
	local left = math.max(0, PlaytimeRewards.STEPS[nextStep].minutes * 60 - elapsed)
	return { step = nextStep, secondsLeft = left, ready = left == 0, readyCount = readyCount }
end

-- Günün (UTC) alınmış basamakları: kayıttaki liste (yeniden girişte tekrar alınmaz) + oturum kümesi.
-- data.playtime başka güne aitse boş sayılır.
function PlaytimeRewards.claimedToday(playtime: { day: number, steps: { number } }?, now: number, session: { [number]: boolean }?): { [number]: boolean }
	local set: { [number]: boolean } = {}
	if playtime and playtime.day == math.floor(now / 86400) then
		for _, step in playtime.steps do
			set[step] = true
		end
	end
	for step in session or {} do
		set[step] = true
	end
	return set
end

return PlaytimeRewards
