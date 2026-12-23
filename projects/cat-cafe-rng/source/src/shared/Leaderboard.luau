--!strict
-- S4.6 Haftalık Café Points: emek temelli sıralama puanı. Kutu/RNG ve Cash puan vermez (gelir p90 medyanın
-- ~4.5 katı; bu tablo şansı dengeler). Hafta UTC Pazartesi 00:00'da sıfırlanır. Hile sınırı: saatlik tavan
-- (ör. oto-tıklayıcıyla sevme ya da görev tekrarı sınırsız puan getirmez). Puanlar GameActions olaylarından.
-- Saf modül: Roblox API'si ve require yok (OrderedDataStore yazımı Mac'te).

local Leaderboard = {}

Leaderboard.DAY = 86400
-- Olay türü → puan (altın liste; kimlikler GameActions olay türleri).
Leaderboard.POINTS = {
	customer_served = 5,
	tip = 2,
	cat_petted = 1,
	cat_cared = 3,
	quest_complete = 20,
	daily_claimed = 10,
} :: { [string]: number }
Leaderboard.HOURLY_CAP = 600 -- saatte en fazla (tipik aktif oyuncu ~150–300)

export type State = { week: number, points: number, hour: number, hourPoints: number }

-- Pazartesi başlangıçlı UTC hafta (1 Ocak 1970 Perşembe → +3 gün).
function Leaderboard.weekKey(now: number): number
	return math.floor((math.floor(now / Leaderboard.DAY) + 3) / 7)
end

function Leaderboard.secondsToReset(now: number): number
	local nextWeek = Leaderboard.weekKey(now) + 1
	return (nextWeek * 7 - 3) * Leaderboard.DAY - now
end

function Leaderboard.newState(now: number): State
	return { week = Leaderboard.weekKey(now), points = 0, hour = math.floor(now / 3600), hourPoints = 0 }
end

-- Hafta ya da saat değiştiyse sıfırlanmış kopya.
function Leaderboard.current(state: State, now: number): State
	local week = Leaderboard.weekKey(now)
	local hour = math.floor(now / 3600)
	local s = table.clone(state)
	if s.week ~= week then
		s.week, s.points = week, 0
	end
	if s.hour ~= hour then
		s.hour, s.hourPoints = hour, 0
	end
	return s
end

-- Olaylardan puan: (yeni durum, eklenen puan). Saatlik tavanı aşan kısım atılır.
function Leaderboard.fromEvents(state: State, events: { { kind: string } }, now: number): (State, number)
	local s = Leaderboard.current(state, now)
	local added = 0
	for _, e in events do
		local p = Leaderboard.POINTS[e.kind]
		if p then
			local room = Leaderboard.HOURLY_CAP - s.hourPoints
			local take = math.clamp(p, 0, room)
			s.hourPoints += take
			s.points += take
			added += take
		end
	end
	return s, added
end

return Leaderboard
