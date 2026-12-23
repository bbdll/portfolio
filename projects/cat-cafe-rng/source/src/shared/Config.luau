--!strict
-- Oyun genelindeki ayarlar. Saf tablo: Roblox API'sine bağımlı değil.

local Config = {
	-- Harita
	MAX_PLOTS = 8, -- Game Settings > Places > Max Players da 8 olmalı
	PLOT_SIZE = 60,
	PLOT_RING_RADIUS = 160,
	CENTER_RADIUS = 60, -- merkez alan: bant (M2), Göktaşı Yağmuru (M4)

	-- Ekonomi
	STARTING_MONEY = 300, -- ilk girişte 2 Blip ya da 1 Zıpzıp alınabilsin
	INCOME_TICK = 1, -- saniye

	-- Üs yuvaları (M2)
	MAX_SLOTS = 12,

	-- Bant (M2)
	CONVEYOR_LENGTH = 110,
	CONVEYOR_SPEED = 5, -- stud/sn
	CONVEYOR_SPAWN_INTERVAL = 2.5,
	CONVEYOR_MAX_ITEMS = 10,
	PROMPT_DISTANCE = 10, -- ProximityPrompt menzili; sunucu +4 pay ile ayrıca kontrol eder

	-- Kayıt
	DATASTORE_NAME = "UzayKacakcilari_Oyuncu_v1",
	AUTOSAVE_INTERVAL = 60,
	SESSION_LOCK_STALE_SECONDS = 180, -- otomatik kaydın 3 katı
	LOAD_LOCK_RETRIES = 6,
	LOAD_LOCK_RETRY_WAIT = 5,
	DATASTORE_RETRIES = 3,

	-- Çalma ve koruma (M3)
	NEW_PLAYER_PROTECTION_SECONDS = 600, -- toplam oyun süresi bunun altındaysa üssünden çalınamaz
	STEAL_PAIR_COOLDOWN = 300, -- aynı hırsız aynı kurbana 5 dk'da en fazla 1 deneme
	STEAL_VICTIM_GRACE = 60, -- kendisinden çalınan oyuncuya 60 sn kimse dokunamaz
	STEAL_HOLD = 1.5, -- "Çal" için basılı tutma süresi (sn)
	CARRY_TIMEOUT = 60, -- taşıma bu sürede bitmezse yaratık sahibine döner (en uzak üs ~35 sn)
	CARRY_SPEED_FACTOR = 0.6, -- taşıyıcı yürüme hızı çarpanı
	OWNER_TOUCH_DISTANCE = 6, -- sahibi bu kadar yaklaşırsa hırsızı yakalar
	LOCK_DURATION = 60, -- üs kilidi süresi
	LOCK_COOLDOWN = 120, -- kilit bittikten sonra yeniden kilitleme için bekleme

	-- Sadece Studio'da çalışan kontrol betiği (canlı sunucuda hiçbir etkisi yok)
	STUDIO_DEV_CHECKS = true,
}

return table.freeze(Config)
