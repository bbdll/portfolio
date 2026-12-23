--!strict
-- S4.3 7 günlük giriş takvimi. Yalnızca sunucu zamanı (UTC günü; saat hilesine karşı istemci zamanı
-- kullanılmaz). Her gün bir kez alınır. Bir gün kaçırmak seriyi bozmaz ("Grace Paw", 7 günlük döngüde
-- bir kez); daha uzun ara ya da ikinci kaçırma seriyi 1. güne döndürür. 7. günden sonra döngü başa
-- döner (seri sayısı artmaya devam eder). Karar: Quests.LOGIN_REWARDS zincirinin yerini alır (çift ödül
-- olmasın); GameActions.claimDaily bunu kullanır. Saf modül: Roblox API'si ve require yok.

local DailyReward = {}

DailyReward.DAY = 86400
DailyReward.CYCLE = 7

-- Ödül: star_treats / food → Quests ödül kimliği; boxes → hediye kutusu; cosmetic → kalıcı süs kimliği;
-- diamonds → elmas (S5.1). Kullanıcı 2026-09-27: "giriş ödülünü arttır, geri dönsünler" → her gün elmas,
-- kutular iki katına yakın, 7. gün büyük ödül.
export type Reward = { rewards: { string }?, boxes: { [string]: number }?, cosmetic: string?, diamonds: number? }
-- Günler (altın liste: sıra sabit; içerik ayarlanabilir).
DailyReward.DAYS = {
	{ rewards = { "star_treats_250" }, boxes = { cozy = 1 }, diamonds = 3 },
	{ rewards = { "lucky_sip" }, boxes = { cozy = 2 }, diamonds = 5 },
	{ rewards = { "star_treats_250" }, boxes = { fancy = 1 }, diamonds = 5 },
	{ rewards = { "treat_snack" }, boxes = { fancy = 2 }, diamonds = 8 },
	{ rewards = { "star_treats_1000" }, boxes = { royal = 1 }, diamonds = 8 },
	{ rewards = { "luck_potion" }, boxes = { royal = 2 }, diamonds = 10 },
	{ rewards = { "star_treats_1000", "luck_potion" }, boxes = { fancy = 3, royal = 2 }, diamonds = 20, cosmetic = "daily_crown" },
} :: { Reward }

export type State = { streak: number, lastDay: number?, graceUsed: boolean }

function DailyReward.newState(): State
	return { streak = 0, lastDay = nil, graceUsed = false }
end

function DailyReward.dayNumber(now: number): number
	return math.floor(now / DailyReward.DAY)
end

export type Status = {
	canClaim: boolean,
	streak: number, -- alınırsa yeni seri
	day: number, -- 1–7: alınacak takvim günü
	grace: boolean, -- bu alımda Grace Paw kullanılacak mı
	reset: boolean, -- seri sıfırlanacak mı
	nextAt: number, -- bir sonraki alımın mümkün olduğu an (UTC gün başı)
}

-- Şu an alınırsa ne olur (arayüz ve doğrulama).
function DailyReward.status(state: State, now: number): Status
	local today = DailyReward.dayNumber(now)
	local last = state.lastDay
	local streak, grace, reset = state.streak + 1, false, false
	if last == nil then
		streak = 1
	elseif today <= last then
		return { canClaim = false, streak = state.streak, day = ((state.streak - 1) % DailyReward.CYCLE) + 1, grace = false, reset = false, nextAt = (last + 1) * DailyReward.DAY }
	elseif today - last == 2 and not state.graceUsed then
		grace = true -- bir gün kaçtı: Grace Paw
	elseif today - last >= 2 then
		streak, reset = 1, true
	end
	return { canClaim = true, streak = streak, day = ((streak - 1) % DailyReward.CYCLE) + 1, grace = grace, reset = reset, nextAt = today * DailyReward.DAY }
end

-- Alım: (yeni durum, ödül) ya da (nil, nil). Grace hakkı her 7 günlük döngü başında yenilenir.
function DailyReward.claim(state: State, now: number): (State?, Reward?)
	local s = DailyReward.status(state, now)
	if not s.canClaim then
		return nil, nil
	end
	local graceUsed = (state.graceUsed and not s.reset) or s.grace
	if s.day == 1 then
		graceUsed = s.grace -- yeni döngü: hak yenilenir (bu alımda kullanıldıysa kullanılmış sayılır)
	end
	local reward = DailyReward.DAYS[s.day]
	return { streak = s.streak, lastDay = DailyReward.dayNumber(now), graceUsed = graceUsed }, reward
end

return DailyReward
