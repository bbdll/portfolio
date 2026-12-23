# Araştırma Raporu: Kedi Toplama Oyunu (Windows Claude, 2026-09-25)

Kullanıcının isteğiyle tasarım kararları bu araştırmaya dayanır; son onay kullanıcındır.

## 1. Çevre, harita, sanat yönü: "Pati Kasabası" (pastel kedi kasabası)
- **Merkez meydan:** Kutu Tezgâhı, Mama Makinesi (kapsül oyuncak), Index Kitaplığı, 3 lider tablosu panosu (yarım daire), etkinlik alanı. Ortada büyük bir kedi ağacı ya da çeşme işaret noktası.
- **Kafesler:** 8 kafes, meydandan çıkan iki yol boyunca 4+4 dizili, meydana ≤10–15 sn yürüme. Her kafeste önde kutu yeri, ortada kedi yatakları, arkada vitrin (en nadir 3 kedi), kapıda sahibin adı ve Cash/s tabelası.
- **Doğma:** Oyuncu kendi kafesinde doğar, meydan buradan görünür.
- **Işık:** Sabit "altın saat", yumuşak gölge, hafif Bloom, pastel renk düzeltme, hafif pus. Gece-gündüz döngüsü yok; hava değişimi etkinliklere ait (Catnip Rain gökyüzünü leylak rengine çevirir).
- **Palet:** Krem, pudra pembe, nane yeşili, lavanta, bebek mavisi. Basamak renkleri bunlardan ayrışan doygun tonlar.
- **Dekor:** Yün yumakları, balık biçimli çitler, pati izi yollar, bulut çalılar, kutu yığınları. Hepsi az parçalı.

## 2. Oyun akışı ve onboarding
Görünmez onboarding, yaparak öğretme. D1 hedefi %30+, D7 %15+.

| Zaman | Olan |
|---|---|
| 0:00–0:10 | Kafeste doğ; kutu yerinde ücretsiz Başlangıç Kutusu ve parlayan ok ("Tap the box!") |
| 0:10–0:30 | İlk açılış: garantili Uncommon, tatlı bir kedi, "+$X/s" uçan yazısı |
| 0:30–1:30 | Ok meydandaki Kutu Tezgâhı'nı gösterir, ilk Basic kutu alınır |
| 1:30–3:00 | 2–3 kutu daha, biri garantili aynı ırk: ilk Fuse öğretilir |
| 3:00–5:00 | İlk seviye ve yetenek puanı (kutlama), günlük ödül, Index "4/310" |
| İlk saat | Rare ve Epic, ilk yükseltmeler, Auto Box, rebirth hedefi görünür |
| Uzun vade | Index satırları, Mythic+ avı, haftalık yarış, sezon kutuları |

## 3. Tutunma ve rekabet
- **Kutu Arabası:** Meydanda 5 dakikada bir stoğu yenilenir, oyuncu başına sınırlı özel kutular.
- **Zaman tabanlı etkinlikler:** Her 30 dakikada 3 dakikalık Catnip Rain. Her Cumartesi 1 saatlik "Cat Party" (şans ×2 + özel kutu). Tüm sunucularda aynı saatte.
- **Aylık sezon:** Temalı sınırlı kutu, 5–10 sezon kedisi, Index'te ayrı "Seasonal" sekmesi.
- **Günlük:** 7 günlük giriş zinciri, 3 görev, tavanlı çevrimdışı kazanç.
- **Rekabet:**
  - Panolar: Cash/s, Toplam Kazanç, Haftanın En Nadir Çekilişi.
  - Taç: Sunucuda Cash/s'si en yüksek oyuncuya.
  - Sosyal: Kafes vitrini, kalp beğenisi, ortak şans bonusu.
  - Haftalık ödüller: Sadece kozmetik.

## 4. UI/UX ve mobil
- **Yerleşim:**
  - Üst orta: Cash ve Cash/s.
  - Sol dikey menü: Index, Skills, Upgrades, Shop, Settings.
  - Alt orta: Büyük "Open Box / Auto" butonu (56 px+). Mobil kontrollerin kapladığı köşelerden uzak durur.
- **Stil:** Yuvarlak köşeler, kalın pastel dolgu, koyu kontur, FredokaOne ya da Builder Sans Bold. İkonlar kodla ya da emoji.
- **Olasılıklar:** Her kutuda "i" butonu ile olasılık tablosu açılır.
- **Ayarlar:** Müzik ve efekt sesi ayrı, "azaltılmış hareket/flaş", düşük grafik modu.

## 5. Ses ve müzik
- **Müzik:** Sakin lo-fi ya da akustik kafe döngüsü. Etkinliklerde hareketli bir parça.
- **Efektler:** Kutu hışırtısı, basamağa göre yükselen reveal sesleri, her basamakta farklı perdeden miyav, Fuse sesi, hafif bir "tink".
- **Kaynak:** Roblox'un lisanslı APM/Monstercat kütüphanesi Roblox'ta telifsiz. Ses dosyaları script içeremez, bu yüzden "hazır asset yok" kuralına istisna öneriliyor (kullanıcı kararı).

## 6. Para kazanma ve ücretli rastgele öğe kuralları
- **Ne satıyor:** 2× gelir, otomatik açma, VIP, ek kapasite passları (~150–300 Robux). En yüksek satış sınırlı etkinliklerde.
- **Kural:** Robux ile ya da Robux'la alınabilen parayla alınan rastgele öğeler "Paid Random Item" sayılır. Tüm sonuçların yüzde oranları, toplamı %100 olacak şekilde, satın almadan önce gösterilmeli. Bazı bölgelerde bu öğeler yasak. 2026'dan beri bu açıklama dünya çapında zorunlu.
- **Öneri:** Cash Robux'la satılmasın (kutular bu kapsamın dışında kalır). Gelir passlarla sağlansın. Olasılık tablosu yine her zaman gösterilsin.

## Mekanik notları
- **Sol's RNG:**
  - Havuz: 468 aura. Common 1/2, en nadiri 1/2,5 milyar.
  - Luck: Kategori içinde toplamsal, kategoriler arasında çarpımsal.
  - Biyomlar: Olasılık tablosunu değiştirir.
- **Pet Simulator 99:**
  - Varyantlar: Golden 1,5×, Rainbow 3×, Shiny 5×.
  - Huge'lar: En değerli kovalamaca.
  - Rebirth: Özellik açar, en fazla 9.
- **Adopt Me:** Yumurtalar farklı basamak dağılımları kullanır (Royal Egg Common vermez).

## Kaynaklar
[S1](https://www.sportskeeda.com/roblox-news/steal-brainrot-map-guide) · [S2](https://kidsmediaiscool.substack.com/p/the-roblox-game-thats-hooked-22-million) · [S3](https://growagarden.fandom.com/wiki/Admin_Abuse) · [S4](https://solsrngguide.wiki/guides/potions-and-luck) · [S5](https://github.com/Roblox/creator-docs/blob/main/content/en-us/production/game-design/onboarding.md) · [S6](https://create.roblox.com/docs/production/analytics/retention) · [S7](https://generalistprogrammer.com/tutorials/roblox-game-monetization-complete-revenue-strategy-guide) · [S8](https://create.roblox.com/docs/ui/position-and-size) · [S9](https://devforum.roblox.com/t/the-correct-way-to-design-mobile-buttons/2494558) · [S10](https://en.help.roblox.com/hc/en-us/articles/360000927163-Using-Licensed-Music-on-Roblox) · [S11](https://create.roblox.com/store/audio) · [S12](https://ugccraft.com/blog/roblox-game-passes-pricing-guide/) · [S13](https://create.roblox.com/docs/production/monetization/paid-random-items) · [S14](https://www.techtimes.com/articles/319148/20260626/koreas-loot-box-rules-push-roblox-disclose-item-odds-worldwide.htm) · [S15](https://adoptme.fandom.com/wiki/Royal_Egg) · [S16](https://bloxodes.com/wiki/pet-simulator-99) · [S17](https://solrng.wiki/en/auras/aura-rarities/) · [S18](https://pet-simulator.fandom.com/wiki/Rebirth_(Pet_Simulator_99))

---

# Bölüm 2: RNG, ekonomi, açılış sunumu, yetenek ağacı (sayısal öneriler)

## RNG
- **Basamaklar:**
  - Uncommon 1/4, Rare 1/20, Epic 1/100, Legendary 1/1.000, Mythic 1/10.000, Secret 1/100.000, Divine 1/1M, Celestial 1/10M.
  - **Unique:** 1/5.000.000.000, luck'tan etkilenmez, küresel tek.
- **Luck:** effectiveLuck = Kutu × (1+Yetenek) × (1+Mama) × (1+Etkinlik) × (1+Rebirth). **Tavan ×25.**
  - Kutu: Basic ×1, Cozy ×1,5, Fancy ×2,5, Royal ×4, Cosmic ×7.
  - Kategori tavanları: Yetenek +%100, Mama +%200, Etkinlik +%200, Rebirth +%50.
  - "Her 10. kutu Lucky" ×2.
  - Luck sadece Rare+ basamaklarda N'yi böler.
- **Pity:**
  - Epic: soft 110, hard 150.
  - Legendary: soft 1.100, hard 1.500.
  - Mythic+ için pity yok; yerine "Star Treat" puanı: 1.000 puan = 1 Wish Box (×10 luck).
- **Mutasyon** (tek mutasyon, üst üste binmez):
  - Golden ×2 (1/20), Rainbow ×5 (1/200), Galaxy ×10 (1/2.000).
  - Mutasyon şansı kaynakları en fazla ×3.
- **Hız:** Temel cezbetme 4 sn, 1 kutu yeri. En iyi durumda 1,5 sn ve 3 yer; tavan ~2 kutu/sn.

## Hedef ilerleme (simülasyon testine, ±%25)
| Süre | Hedef |
|---|---|
| İlk 10 dk (~150 kutu) | 5+ Rare, ilk Epic ≥%75 |
| İlk saat | ~1 Legendary |
| 1. gün (~3 saat, ~5.400 kutu, luck ~×3) | ~15 Legendary, ilk Mythic ~%80 |
| 1. hafta (~15 saat, ~54.000 kutu, luck ~×6) | ~3 Secret |
| 1. ay (~50 saat, ~270.000 kutu, luck ~×12) | ~3 Divine, Celestial ~%28 |
| Tavan (×25, 2 kutu/sn) | Celestial ~55 saat, Divine ~5,5 saat |

## Ekonomi
- **Taban gelir** ≈ N^0,8: Common 1, Uncommon 3, Rare 11, Epic 40, Legendary 250, Mythic 1.600, Secret 10.000, Divine 63.000, Celestial 400.000. Aynı basamakta ±%20.
- **Gelir formülü:** Taban × Fuse × mutasyon × boy × (1 + Index + yetenek + rebirth, tavan +%300).
  - Toplam tavan: taban × 10.000.
- **Kutu fiyatı:** Basic ≈ 20 sn'lik başlangıç geliri. Her üst kutu 8× pahalı, luck artışı 1,5–1,75×. Cosmic kutu rebirth 1 ile açılır.
- **Yükseltmeler:** Maliyet r = 1,15; 25, 50 ve 100. seviyelerde ×2 kilometre taşı.
- **Rebirth:** İlk rebirth 1M Cash, sonrakiler ×3 pahalanır.
  - Sıfırlanan: Cash ve Cash yükseltmeleri.
  - Kalan: kediler, Index, yetenekler.
  - Ödül: +%10 gelir, +%5 luck. Açılanlar: R1 Cosmic kutu, R2 Auto Box, R3 3. kutu yeri, R5 kafes teması.
- **Çevrimdışı kazanç:** En fazla 2 saat, gelirin %50'si. Yetenekle 4 saate çıkar.
- **Kafes ve depo:** Kafes 8 → 24 yuva, depo 50 → 150. Otomatik satış filtresi var.

## Açılış sunumu (basamağa göre)
- **Süreler:**
  - Common/Uncommon ≤0,8 sn.
  - Rare 1,2 sn.
  - Epic 2 sn.
  - Legendary 3,5 sn: altın ışık sütunu, kamera yaklaşır, duyuru.
  - Mythic+ 5–7 sn: "renk merdiveni" sinematiği, küresel duyuru.
- **Auto Box:** Sadece Legendary+ için tam animasyon.
- **Kurallar:** Her animasyon 0,5 sn sonra geçilebilir. Sonuç önce sunucuda kaydedilir, animasyon sadece gösterimdir.

## Yetenek ağacı
4 dal × 6 düğüm + her dalda 1 kapstone = 28 düğüm. Her "Kedi Sevgisi" seviyesinde 1 puan.
- **Şans:** Lucky Paws I–III, Mutation Nose I–II, Lucky Tenth. Kapstone: Four-Leaf Whisker.
- **Servet:** Purr Profits I–III, Cozy Nap I–II, Index Scholar. Kapstone: Golden Bowl.
- **Hız:** Quick Lure I–III, Extra Box Spot, Speedy Paws, Auto Tuner. Kapstone: Zoomies.
- **Bakım:** Growth Treats I–II, Cozy Storage I–II, Fuse Master. Kapstone: Chonky Love.

Sıfırlama Cash ile yapılır. Düğüm kimlikleri altın listeye girer.

## Kaynaklar (Bölüm 2)
[K1](https://solsrngguide.wiki/guides/potions-and-luck) · [K2](https://sol-rng.fandom.com/wiki/Rolling) · [K3](https://bloxodes.com/wiki/pet-simulator-99) · [K4](https://pet-simulator.fandom.com/wiki/Rebirth_(Pet_Simulator_99)) · [K5](https://dotgg.gg/how-gacha-pity-systems-actually-work-soft-pity-hard-pity-and-the-50-50/) · [K6](https://www.gamedeveloper.com/design/the-math-of-idle-games-part-i) · [K7](https://devforum.roblox.com/t/what-makes-a-good-loot-box-opening-animation/1999029) · [K8](https://github.com/Roblox/creator-docs/blob/main/content/en-us/production/game-design/onboarding.md)

---

# Yeni Oyuncu Dopamin Döngüsü (Mac araştırması, 2026-09-25)

Kullanıcı isteği: "oyun yapısı aynı zamanda yeni oyunculara yüksek dopamin de versin".

## Bulgular
- **Karar süresi çok kısa:** Yeni oyuncular birkaç dakika içinde karar veriyor. İkna etmek için
  yaklaşık 30 sn var; ayrılanların çoğu ilk 2 dakikada ayrılıyor [D3][D4]. Roblox, oyunun eğlenceli
  kısmına **5 dakika veya daha kısa** sürede ulaşılmasını öneriyor [D1].
- **İlk 2 dakika kritik:** Oyuncu ne yapacağını anlamazsa, erken ödül almazsa ya da sinir bozucu bir
  mekaniğe takılırsa ayrılıp bir daha dönmüyor. İlk oturum küçük bir zaferle bitmeli [D4][D5].
- **Erken "vay" anı:** İlk 5 dakikada oyuncuya ileride neye ulaşabileceğini gösteren bir güç ya da
  sahne; katılır katılmaz bir "kazanma" durumu [D6][D7].
- **Ölçüm:** En iyi oyunlar ilk 3 dakikayı ve ilk oturumu tamamlama oranını 2. gün tutunmasıyla
  karşılaştırarak test ediyor. D1 hedefi: iyi %20, çok iyi %30, mükemmel %40+ [D5][D6].
- **Geri dönüş sebebi:** 2. gün ödülü küçük ama görünür olmalı, zincirin büyüdüğünü göstermeli [D5].
- **Merhamet mekaniği:** Pity (soft → hard) şanssız oyuncuyu korur [D7]. Bizde var (S1.5).

## Kurallar (ölçülebilir, S1.6 ve simülasyon kabul şartı)
1. **İlk 15 sn:** Doğunca tek bir parlayan hedef var: ücretsiz Başlangıç Kutusu. Açılış ≤ 3 sn,
   garantili Uncommon. Kedi hemen kafede yürümeye başlar ve "+$X/s" uçan yazısı çıkar.
2. **Ödül yoğunluğu (0–10. dk):** "Kayda değer olay" en az 30 sn'de bir gelir (medyan ≤ 30 sn),
   en uzun boşluk ≤ 90 sn. Kayda değer olay şunlardan biridir: yeni tür (Index +1), nadirlik
   rekoru, ilk Fuse, seviye veya yetenek puanı, görev tamamlama, müşteri bahşişi (ilk 3'ü), ilk
   yükseltme, rozet.
3. **Başlangıç garantileri (oyuncu başına bir kez, kayıtlı bayrak):** 1. kutu Uncommon, 3. kutu
   önceki kediyle aynı ırk (Fuse öğretir), 5. kutu en az Rare. İlk Epic en geç 40. kutuda (hard);
   normal şansla daha erken çıkarsa garanti tüketilir. Garantiler arayüzde **açıkça** görünür
   ("Next box: guaranteed Rare!"). Gizli manipülasyon yok.
4. **Yeni Kedi Sever (başlangıç şansı):** İlk 30 dakikalık oynama süresinde luck çarpanı
   ×2'den ×1'e **doğrusal** iner. Normal ×25 tavanının içinde kalır. Kalan süre arayüzde sayaçla
   gösterilir. Uzun vade hedefleri (1. gün, hafta, ay) bozulmamalı; simülasyonla doğrulanır.
5. **İlk yükseltmeler ucuz ve hissedilir:** İlk 3 yükseltmenin her biri ≤ 30 sn gelir tutar ve
   görünür etkisi olur (cezbetme 4 → 3.6 → 3.3 sn, +1 kutu yeri, ilk dekor).
6. **Kutlama merdiveni (nadirliğe göre artan):**
   - Common: 0.8 sn.
   - Uncommon ve Rare: 1.5 sn, parıltı ve perdesi yükselen miyav.
   - Epic: 2.5 sn, ekran kenarı ışıması ve konfeti.
   - Legendary ve üstü: 4 sn; Mythic ve üstü tüm sunucuya duyurulur.
   - Oyuncunun **ilk** Rare ve Epic'inde ek "First Epic!" bandı olur.
   - Hepsinde hızlı kapatma (atla) var. Aynı anda birden fazla açılış kuyruğa girer.
7. **İlk müşteri** oturumun 20. saniyesinde gelir (S1.2). İlk 3 bahşiş uçan para ve ses ile
   kutlanır.
8. **İlerleme görünürlüğü:** Index çubuğu ("4/310"), ilk 10 dakikada ilk rozet, bir sonraki
   kutu türü ve kilometre taşı her zaman ekranda.
9. **Dönüş kancası:** İlk oturumdan çıkarken 2. gün ödülünün önizlemesi ve "kedilerin sen yokken
   $X kazanacak" (çevrimdışı kazanç) gösterilir.
10. **Etik sınırlar (çocuk kitlesi):**
    - Sahte "kıl payı kaçırdın" animasyonu yok.
    - Garantiler ve başlangıç şansı açıkça gösterilir.
    - Kutular Robux'la satılmaz (sadece Cash).
    - Bildirim ve açılır pencere bombardımanı yok; kutlamalar atlanabilir.

## Kaynaklar
[D1] https://create.roblox.com/docs/production/game-design/onboarding ·
[D2] https://devforum.roblox.com/t/learn-more-about-first-time-user-experience-onboarding/2621940 ·
[D3] https://www.spaceport.xyz/blog/how-to-hook-players-in-the-first-2-minutes-game-retention-tips-for-roblox-devs ·
[D4] https://rolearn.dev/guidance/first-week-retention-optimization/ ·
[D5] https://segwise.ai/blog/mobile-gaming-app-user-retention-strategies ·
[D6] https://gamedesignskills.com/game-design/player-retention/ ·
[D7] https://demo-1.adjust.com/blog/gacha-mechanics-for-mobile-games-explained/
