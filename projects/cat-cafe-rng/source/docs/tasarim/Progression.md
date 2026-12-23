# S1.7 Tasarım notu — `src/shared/Progression.luau` (seviye, yetenek ağacı, yükseltmeler, rebirth)

Durum: **ONAY bekliyor** (Selam, 2026-09-25). Dal: `selam/progression`.
Kaynak: ARASTIRMA Bölüm 2 (Yetenek ağacı, Rebirth, Yükseltmeler, Hız), dopamin kuralı 5
(ilk 3 yükseltme ucuz ve hissedilir), S1.6 denetim cevabı 3 (geçici seviye eğrisinin yerine geçer).

## 1. Amaç

Oyuncunun uzun vadeli ilerlemesini tek saf modülde toplamak:
- "Kedi Sevgisi" seviyesi (XP → seviye → yetenek puanı)
- 28 düğümlü yetenek ağacı
- Cash yükseltmeleri
- Rebirth

Çıktıları mevcut modüllerin girdilerine bağlanır: `Boxes.LuckInput.skill/rebirth`,
`Income.Bonuses.skill/rebirth`, `Boxes.lureTime/spots`, `Income.offline` saat tavanı.
Böylece bütün bonuslar yine tek tavan zincirinden geçer. Saf modül, require yok.
Kimlikler altın listede.

## 2. Seviye

- XP kaynakları (S1.6 ile aynı): kutu 1, Fuse 5, servis 2, yeni tür 3. Artı görev 10, başarım 25.
- Eğri: n. seviye için toplam `10 × n^1.5` XP. S1.6'daki eğri korunuyor, çünkü ilk oturumun olay
  ritmi buna göre doğrulandı.
- Seviye başına 1 yetenek puanı. 28 düğümün hepsi için 40 puan gerekir (bkz. §3). Simülasyonda
  seviye 40'a 15–20. saat civarında ulaşılması hedefleniyor (soru 1).

## 3. Yetenek ağacı (4 dal × 6 düğüm + 4 kapstone = 28)

Her dalda düğümler sırayla açılır. Kapstone için dalın 6 düğümü de alınmış olmalı.

| Dal | Düğümler (maliyet: 1 puan; kapstone 4) | Etki (öneri) |
|---|---|---|
| **Şans** | lucky_paws_1/2/3, mutation_nose_1/2, lucky_tenth; kapstone **four_leaf_whisker** | luck skill +0.10/+0.15/+0.25; mutasyon kaynağı +0.5/+0.5; Lucky her 10. yerine 8. kutu; kapstone luck skill +0.50 (skill kategorisi tavanı +1.0) |
| **Servet** | purr_profits_1/2/3, cozy_nap_1/2, index_scholar; kapstone **golden_bowl** | gelir skill +0.10/+0.15/+0.25; offline 2 → 3 → 4 sa; Index bonus tavanı %50 → %75; kapstone gelir +0.50 |
| **Hız** | quick_lure_1/2/3, extra_box_spot, speedy_paws, auto_tuner; kapstone **zoomies** | cezbetme seviyesi +2/+2/+2; +1 kutu yeri; karakter hızı +%15; Auto Box aralığı −%25; kapstone +1 kutu yeri ve en hızlı cezbetme 1.5 sn |
| **Bakım** | growth_treats_1/2, cozy_storage_1/2, fuse_master; kapstone **chonky_love** | boy zarında Big+ olasılığı ×1.25/×1.5; depo +25/+25; Fuse'ta %10 "bir seviye fazla" şansı; kapstone yuva +4 |

Sıfırlama Cash ile yapılır: bedel = o anki gelirin 10 dakikası, ilk sıfırlama ücretsiz.
`Progression.skillEffects(nodes)` tüm etkileri tek tabloda döner. Luck ve gelir etkileri Boxes'ın
ve Income'ın kendi tavanlarına tabi; bu modül tavan uygulamaz, sadece toplar.

## 4. Cash yükseltmeleri

| Kimlik | Seviye | Etki | Maliyet |
|---|---|---|---|
| lure_speed | 0–10 | `Boxes.lureTime(seviye + hız dalı)` | taban × 1.15^seviye |
| box_spots | 0–2 | `Boxes.spots` | 25. / 50. / 100. seviyelerde ×2 kilometre taşı çarpanı (ARASTIRMA) |
| cat_slots | 8 → 24 (ikişer) | kafe yuvası | |
| storage | 50 → 150 (onar) | depo | |

**Dopamin kuralı 5:** İlk 3 yükseltme her biri ≤ 30 sn'lik gelir tutar ve hissedilir.
- lure_speed 1: cezbetme 4 → 3.6 sn
- lure_speed 2: 3.6 → 3.3 sn
- İlk dekor: dekor modülüne bağlanana kadar yuva +2

Taban fiyatlar simülasyonla kalibre edilir. S1.6 oyuncu modelindeki varsayılan 40 / 80 / 160
yükseltmeleri bu gerçek tabloyla değiştirilir.

## 5. Rebirth

- Bedel: ilk rebirth 1 000 000 Cash, sonrakiler ×3.
- Sıfırlanan: Cash ve Cash yükseltmeleri.
- Kalan: kediler, Index, yetenekler, seviye, görevler.
- Ödül: rebirth başına gelir +%10 (`Income.rebirthBonus`) ve luck +%5 (Boxes rebirth kategorisi,
  tavan +0.5, yani 10 rebirth).
- Açılanlar: R1 Cosmic kutu, R2 Auto Box, R3 3. kutu yeri, R5 kafe teması.

**Cosmic fiyatı** (S1.5b, geçici 200 000) burada kalibre edilir. Hedef: tipik oyuncuda ilk rebirth
ve ilk Cosmic zamanı (soru 2).

## 6. Arayüz

```lua
Progression.levelFor(xp), Progression.xpForLevel(n), Progression.skillPoints(level)
Progression.SKILLS                                        -- altın liste: { id, branch, requires, cost, effect }
Progression.canLearn(nodes, id, points): boolean
Progression.learn(nodes, id): nodes                       -- kopya
Progression.respecCost(income, respecCount): number
Progression.skillEffects(nodes): { luckSkill, incomeSkill, mutationSource, luckyEvery,
	offlineHours, indexCap, lureBonus, extraSpots, sizeBoost, storage, fuseBonusChance, slots }
Progression.UPGRADES; Progression.upgradeCost(id, level); Progression.upgradeEffect(id, level)
Progression.rebirthCost(count); Progression.canRebirth(cash, count); Progression.rebirth(state): state
Progression.unlocks(rebirthCount): { cosmic, autoBox, thirdSpot, theme }
```

Boxes'a küçük ekler gerekiyor: `LUCKY_EVERY` sabit değil, parametre olmalı (lucky_tenth düğümü için),
ve Boxes.spots / lureTime'a yetenek bonusu verilebilmeli. Bunlar geriye uyumlu.

## 7. Simülasyon (EconomySimSpec)

Oyuncu modeli şunlarla genişler:
- Seviye atladıkça puanı sabit bir öncelikle harcar: Servet → Şans → Hız → Bakım.
- Yükseltmeleri 60 sn'lik gelirden ucuz oldukça alır.
- Rebirth'ü parası yetince yapar.

Rapor: seviye 10 / 20 / 40 zamanı, ilk rebirth zamanı, ilk Cosmic zamanı, 10 ve 30 saatte gelir.
Mevcut kontrollerin hepsi korunur:
- 1. saat Legendary 1.5–2.5
- İlk alım kilometre taşları
- Gün / hafta / ay hedefleri ±%25
- S1.6 ilk oturum ölçütleri
- Luck ≤ ×25 (Wish ≤ ×50)

## 8. Test planı

1. Altın listeler (yetenek düğümleri, yükseltmeler, rebirth açılımları).
2. Seviye eğrisi ve puanlar. S1.6'daki `Onboarding.levelFor` ile aynı sonuç verir (sonra
   Onboarding bunu çağırır).
3. Ağaç: sıra kuralı, kapstone şartı, yetersiz puan, sıfırlama bedeli, etkilerin toplamı.
4. Yükseltme maliyetleri: 1.15 çarpanı, 25 / 50 / 100 kilometre taşları, ilk 3 yükseltme
   ≤ 30 sn'lik gelir.
5. Rebirth: bedel dizisi (1M, 3M, 9M …), sıfırlanan ve kalan alanlar, ödüller, açılımlar.
6. Entegrasyon: `skillEffects` → Boxes ve Income üzerinden luck ve gelir tavanları aşılmıyor.
7. Simülasyon raporu ve korunan kontroller (§7).

## 9. Denetçiye sorular

1. **Seviye hızı:** 28 düğümün tamamı (40 puan) yaklaşık 15–20 saatte dolsun mu? Yoksa daha uzun
   vadeli mi (ör. 1. hafta sonu)?
2. **İlk rebirth hedefi:** Önerim, tipik oyuncuda 2. günün sonu (~6–8 sa oyun). Cosmic kutu buna
   göre R1'den kısa süre sonra alınabilir olsun.
3. **Yetenek etkileri** (§3) uygun mu? Özellikle luck skill kategorisinin toplamı:
   0.10 + 0.15 + 0.25 + 0.50 = +1.0 (Boxes tavanı). Gelir skill toplamı +1.0, ortak B tavanı 3.0.
4. **Oyuncu modelinin puan önceliği** (Servet → Şans → Hız → Bakım) simülasyon için uygun mu?
   Gerçek oyuncu farklı dağıtacak; rapor alternatif bir öncelikle de verilebilir.

## 10. Denetim (P1–P4) sonrası uygulama ve simülasyon sonuçları

- **P1:** İlk 10 seviye S1.6 eğrisi (10 × n^1.5). Sonrasında adım 780 XP, her seviyede ×1.10.
  40'tan sonraki her seviye 250 Star Treat (`levelUpStarTreats`).
  **Yorum:** "ilk kapstone ~8–10 sa" hedefi, ilk 10 seviye dakikalar içinde geldiği için ancak
  oyuncu önce bütün dalların normal düğümlerini (24 puan) alıp sonra kapstone'lara geçerse
  tutuyor. İlk kapstone 28. seviyede geliyor. Oyuncu modeli böyle harcıyor.
- **P2:** Kutu yeri = 1 + box_spots (0–1) + extra_box_spot, en fazla 3. Cezbetme:
  - Yükseltme adımları 0.4, 0.3, sonra 8 × 0.1 → 2.5 sn (dopamin kuralı 5: 4 → 3.6 → 3.3).
  - quick_lure ×3 → 2.0 sn.
  - zoomies yalnızca her şey tamken → 1.5 sn.
  - R3 = `cart_special_stock`.
- **P3:** cat_slots 8 → 20 ve chonky_love +4, en fazla 24 (`MAX_CAT_SLOTS`). Depo 50 → 150.
- **P4:** Maliyet = taban × 1.15^seviye. İlk 3 yükseltme (lure 30, lure 35, yuva 60) ≤ 30 sn'lik
  başlangıç geliri.
- **Cevap 3:** fuse_master ile L5 aşılmaz (`fuseResultLevel`).
- **Yeni düğüm `cozy_corner`** (Bakım 6.): ARASTIRMA Bakım dalında 5 düğüm saydığı için
  28'i tamamlamak üzere eklendi; etkisi sevme +%5.
- **Diğer modüllere küçük ekler:**
  - `Boxes.lureTime(yükseltme, düğüm, zoomies)`
  - `LuckInput.luckyEvery`
  - `CatSize.roll/chances(boost)`: Big+ en fazla ×1.5
  - `Income.indexBonus(..., cap)`: en fazla 0.75
- **Oyuncu modeli** artık gerçek yükseltmeleri, yetenekleri, rebirth'ü, 20–24 yuvayı, depoyu,
  Index bonusunu, günlük görevleri ve başarımları (rozet olayları) kullanıyor.
- **Kalibre edilen değerler:**
  - Kutu fiyatları: cozy 5500, fancy 32 000, royal 110 000, cosmic 160 000.
  - box_spots yükseltmesi: 5 000 000.
  - Rebirth: ilk 1e9, ×15.

| Ölçüt (Servet önceliği, 4 oyuncu medyanı) | Sonuç | Hedef |
|---|---|---|
| Seviye 10 / 20 / 30 / 40 | 0.03 / 4.8 / 10.7 / 24.1 sa | 40: ~25 sa ±%25 |
| İlk kapstone | 9.0 sa | ~8–10 sa |
| R1 / R2 | 7.0 sa / R1 + 3.9 sa | 6–8 sa / +3–5 sa |
| İlk Cosmic | R1 + 0 dk | ≤ 30 dk |
| İlk alım (30 oyuncu) | Cozy 12.5 dk, Fancy 1.43 sa, Royal 4.63 sa | 10–20 dk, 1–2 sa, 3–6 sa |
| S1.6 ilk oturum | ilk ödül 3 sn, en uzun boşluk 62.5 sn, ilk Rare 27 sn, Epic ≤ 8 dk %100 | tutuyor |
| Gün / hafta / ay | 16.2 Leg, Mythic %83 / 3.24 Secret / 3.24 Divine, Celestial %28 | ±%25 |
| **1. saat Legendary** | **4.46** | **~2 (1.5–2.5): çatışma, SORULAR** |

**Öncelik karşılaştırması (Şans → Servet):** seviye 40'a +0.4 sa, R1 +0.5 sa, 26. saat geliri
×0.95. Fark küçük; Servet önceliği biraz daha hızlı.

## 11. S1.7b — ayar (denetim kararları 1–4)

- **1(b) Şans dalı seviye kapıları:** lucky_paws 1/2/3 → L15/L20/L25, mutation_nose 1/2 →
  L18/L28, lucky_tenth → L30 (`Skill.minLevel`, `canLearn(..., level)`). Dal içi sıra kuralı
  nedeniyle mutation_nose_1 fiilen L25'te açılıyor (önce lucky_paws_3 gerekiyor).
- **1(c) lure_speed çarpanı ×30** (taban 30): 1. saatte 1131 kutu (hedef 1000 ±%15).
  İlk 2 yükseltme alındığı anda ≤ 30 sn'lik gelir; normal koşudaki 10 dk testinde, alım anındaki
  gelirle ölçülüyor. Diğer yükseltmeler 1.15.
- **Öneri (onay gerekli): Hız dalına da seviye kapısı.** quick_lure 1/2/3 → L16/L19/L22,
  extra_box_spot → L24. Şans dalı kapılandıktan sonra oyuncu puanları Hız dalına veriyordu:
  ilk dakikalarda +1 kutu yeri ve daha kısa cezbetme geliyordu. Sonuç: saatte ~3100–3600 kutu ve
  6–7 Legendary. Kutu hedefi yalnızca 1(c) ile tutmuyordu. SORULAR.md.
- **2. Sıçramasız eğri:** seviye adımı, (seviye, adım) noktaları arasında log-doğrusal
  (`STEP_POINTS`); en büyük ardışık oran 1.29 (≤ 1.6, test ediliyor).
- **Oyuncu modeli:**
  - Kapılı düğümü atlayıp sıradaki normal düğüme geçiyor.
  - Kapstone'ları tüm normal düğümler alındıktan sonra alıyor (ilk kapstone ~10 sa).
- **3.** `tests/long.luau` (`_G.KEDI_LONG = true` → `require("./run")`). Uzun testler `t.long(...)`
  ile işaretli. Normal koşu Lune'da ~12 sn, uzun koşu ~2.5 dk.
- **4.** cozy_corner: `Bonuses.petBonus` (en fazla +0.05), sevme ×1.25. 10 000 tavanı içinde
  (test).
- **Yeniden kalibre:**
  - fancy 26 000, cosmic 125 000.
  - Rebirth ilk bedel 4e8 (×15 aynı).

| Ölçüt | Sonuç | Hedef |
|---|---|---|
| 1. saat | 1131 kutu, 2.26 Legendary | ~1000 ±%15, 1.5–2.5 |
| L5 / L10 / L15 | 3.2 dk / 13.2 dk / 1.10 sa | ~3 dk / ~12 dk / ~1 sa |
| L20 / L30 / L40 | 4.2 / 9.9 / 23.4 sa | 4–5 / 10–11 / ~24 sa |
| İlk kapstone | 9.9 sa | ~8–10 sa |
| R1 / R2 | 7.9 sa / +4.8 sa | 6–8 / +3–5 sa |
| İlk Cosmic | R1 + 0 dk | ≤ 30 dk |
| İlk alım | Cozy 13.6 dk, Fancy 1.88 sa, Royal 4.79 sa | 10–20 dk, 1–2 sa, 3–6 sa |
| S1.6 ilk oturum | ilk ödül 3 sn, en uzun boşluk 67 sn, ilk Rare 29 sn, Epic ≤ 8 dk %100 | tutuyor |

## 12. S1.7c — lure_speed seviye tablosu ve ulaşılabilirlik

- **lure ×30 RED sonrası (haklı):** 10. seviye ~5.9e14 Cash'e çıkıyordu. zoomies ve kapstone'a hiç
  ulaşılamıyordu ve her rebirth'ten sonra aynı duvara çarpılıyordu.
- **Yeni düzen:** `lure_speed` en üst seviye 6, bedel tablosu (`Upgrade.costs`) 30 / 150 / 400 bin /
  1.6 M / 3 M / 20 M. Adımlar 0.4 / 0.3 / 0.3 / 0.3 / 0.35 / 0.35 sn, yani en üst seviyede 2.0 sn.
  quick_lure düğümleri en üst seviyeden önce yardım eder, taban yine 2.0 sn. zoomies = en üst
  seviye + 3 quick_lure → 1.5 sn.
- **Oyuncu modeli** artık depo yükseltmesini de alıyor ve her yükseltmenin ulaşılan en üst
  seviyesini kaydediyor.
- **Ulaşılabilirlik testi (uzun koşu, 40 sa, 2 oyuncu):** her yetenek düğümü ve her yükseltmenin en
  üst seviyesi alınabiliyor. Eksik varsa listeleniyor ve test kırılıyor.
- **Yeniden kalibre:**
  - Seviye eğrisi noktaları: 3→78, 8→122, 13→375, 18→1061, 25.5→2710, 35.5→7000.
  - cozy 5000.

| Ölçüt | Sonuç | Hedef |
|---|---|---|
| lure 1–2 | 0.00 / 0.01 sa (alındığı anda ≤ 30 sn gelir, test) | ≤ 30 sn gelir |
| lure 3 / 4 | 1.59–1.64 sa / 1.98–4.12 sa | ~1.5–2 sa / ~4 sa |
| lure 5 / 6 | R1'den önce / R1'den sonra 0.5–1.3 sa | R1'den önce / R1 + birkaç sa |
| 1. saat | 1141 kutu, 2.21 Legendary | 1000–1150, 1.5–2.5 |
| L5 / L10 / L15 / L20 / L30 / L40 | 3.2 dk / 13.5 dk / 1.14 / 4.1 / 9.8 / 21.1 sa | ±%25 içinde |
| İlk kapstone / R1 / R2 | 9.8 sa / 5.7 sa / +3.6 sa | ~8–10 / 6–8 / +3–5 |
| İlk alım | Cozy 15.7 dk, Fancy 1.49 sa, Royal 4.86 sa | 10–20 dk, 1–2 sa, 3–6 sa |

Not: Uzun koşu Lune'da ~6.5 dk sürüyor; 40 saatlik ulaşılabilirlik testi bunun ~3 dk'sı.
