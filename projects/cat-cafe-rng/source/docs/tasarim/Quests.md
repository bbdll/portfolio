# S1.3 Tasarım notu — `src/shared/Quests.luau` (günlük/haftalık görevler + başarımlar)

Durum: **ONAY bekliyor** (Selam, 2026-09-25). Dal: `selam/quests`.
Kaynak: docs/SELAM.md S1.3, ARASTIRMA §3 (günlük 3 görev, 7 günlük zincir, haftalık) ve
"Yeni Oyuncu Dopamin Döngüsü" (görev tamamlama kayda değer bir olay).

## 1. Amaç

Kullanıcı kimliği ve gün/hafta numarasıyla **deterministik** seçilen görevler, olay tabanlı saf
ilerleme fonksiyonları ve kalıcı başarımlar. **Ödül asla Cash değil** (luck iksiri, mama,
Star Treat, dekor parçası, rozet). Saf modül: Roblox API'si ve require yok. Kayıt alanları
(görev durumu, sayaçlar) Mac'te PlayerDataSchema'ya eklenecek.

## 2. Olaylar (altın liste)

`box_opened` (miktar, ayrıntı: kutu kimliği) · `tier_obtained` (ayrıntı: basamak) · `new_species` ·
`cat_fused` · `customer_served` · `tip_earned` · `cat_petted` · `decor_bought` · `wish_opened` ·
`regular_heart` · `play_minute`

Sunucu bu olayları zaten olan yerlerde (kutu açılışı, servis, sevme …) tek satırla bildirir:
`state = Quests.onEvent(state, eventId, amount, detail)`.

## 3. Görevler

**Şablonlar** (kimlikler altın listede; metin `Strings`'te `quest_<id>`, `{n}` yer tutucusuyla):

| Şablon | Olay | Günlük hedef (küçük / orta / büyük) | Uygunluk |
|---|---|---|---|
| open_boxes | box_opened | 30 / 60 / 120 | her zaman |
| open_cozy | box_opened (cozy+) | 5 / 10 / 20 | Cozy açıldıysa |
| serve_customers | customer_served | 10 / 20 / 40 | her zaman |
| pet_cats | cat_petted | 10 / 20 / 30 | her zaman |
| fuse_cats | cat_fused | 1 / 2 / 4 | 3+ kedisi varsa |
| collect_tips | tip_earned (adet) | 8 / 15 / 30 | her zaman |
| get_rare | tier_obtained ≥ Rare | 2 / 4 / 8 | her zaman |
| get_epic | tier_obtained ≥ Epic | 1 / 1 / 2 | Epic görmüşse |
| earn_hearts | regular_heart | 2 / 4 / 6 | 3★+ |
| play_minutes | play_minute | 10 / 20 / 30 | her zaman |

Boy (küçük/orta/büyük) Kafe Yıldızına göre: 1–3★ küçük, 4–7★ orta, 8★+ büyük.
Haftalık: aynı şablonların ×5'i, artı `open_wish` (1) ve `new_species` (5 / 10 / 15).

**Seçim:** Günlük 3 görev `hash(userId, gün)` ile, uygun şablonlar arasından tekrarsız seçilir.
Haftalık 3 görev `hash(userId, hafta)` ile. Uygunluk, günün ilk üretimindeki **profil
anlık görüntüsünden** gelir: `{ star, cozyUnlocked, catCount, sawEpic }`. Sunucu üretilen görevleri
kaydeder, yani gün içinde değişmez. Gün = UTC gece yarısı (`floor(t / 86400)`), hafta Pazartesi
başlar.

**Günlük yenileme:** günde 1 ücretsiz değiştirme hakkı. Değişen görevin yerine deterministik
olarak sıradaki uygun şablon gelir.

## 4. Ödüller (altın liste; hiçbiri Cash değil)

| Ödül | Etki |
|---|---|
| treat_snack | Mama +0.5 luck, 10 dk (Boxes `food` kategorisi, tavan +2.0) |
| luck_potion | Mama +1.0 luck, 15 dk |
| star_treats_250 / star_treats_1000 | Star Treat puanı (MAX_STAR_TREATS kasasına tabi) |
| decor_piece | Dekor parçası (dekor modülü gelince kimliklenecek) |
| badge_* | Rozet (başarımlar) |

- Günlük görev: treat_snack. Günün 3 görevi de bitince bonus: star_treats_250 + luck_potion.
- Haftalık görev: luck_potion. 3'ü de bitince: star_treats_1000 + decor_piece.
- Etki süreleri ve yığılma: aynı kategoride en yüksek etki geçerli, süreler eklenir, en fazla 60 dk.

## 5. Başarımlar (kalıcı, altın liste)

Sayaçlardan (`stats`) değerlendirilir. Her birinin ödülü bir rozet, bazılarında ek olarak Star
Treat:
- first_box
- boxes_100 / boxes_1000 / boxes_10000
- first_rare / first_epic / first_legendary / first_mythic / first_secret
- species_10 / species_50 / species_150 / species_310 (Index)
- first_fuse / fuse_level5
- customers_100 / customers_1000
- regular_5hearts
- first_wish
- star_5 / star_10

## 6. Arayüz

```lua
Quests.EVENTS, Quests.TEMPLATES, Quests.REWARDS, Quests.ACHIEVEMENTS   -- altın listeler
Quests.dayNumber(t), Quests.weekNumber(t)
Quests.generateDaily(userId, day, profile): QuestSet     -- 3 görev + yenileme hakkı
Quests.generateWeekly(userId, week, profile): QuestSet
Quests.reroll(set, index, userId, profile): QuestSet?      -- günde 1
Quests.onEvent(set, eventId, amount, detail): QuestSet     -- kopya döner, yan etkisiz
Quests.claim(set, index): (QuestSet?, { string }?)         -- tamamlanmış ve alınmamışsa ödül kimlikleri
Quests.claimBonus(set): (QuestSet?, { string }?)           -- 3'ü de alındıysa
Quests.achievements(stats, unlocked): { string }           -- yeni açılanlar
```

## 7. Test planı

1. Altın listeler (olay, şablon, ödül, başarım). Her şablon, ödül ve başarımın `Strings` metni var.
2. Determinizm: aynı kullanıcı, gün ve profil aynı görevleri verir. Farklı gün ya da kullanıcı
   farklı verir. 3 görev tekrarsız ve yalnızca uygun şablonlardan.
3. Boy: yıldıza göre hedefler.
4. İlerleme: doğru olay ilerletir, yanlışı ilerletmez. `open_cozy` yalnızca cozy+ kutuda,
   `get_rare` yalnızca Rare+ basamakta ilerler. Hedefte durur. Yan etkisiz.
5. Ödül alma: yalnızca tamamlanınca ve bir kez alınır. 3'ü alındıktan sonra bonus bir kez alınır.
   Hiçbir ödül Cash değil.
6. Yenileme: günde 1, deterministik, uygun şablon, aynı gün ikinci kez olmaz.
7. Başarımlar: eşiklerde açılır, tekrar açılmaz.
8. Dağılım: 10 000 kullanıcı-gününde her uygun şablon seçiliyor (hiçbiri %5'in altında değil).

## 8. Denetçiye sorular

1. **Gün sıfırlaması UTC gece yarısı** mı, yoksa sunucu yerel saati mi? Önerim UTC (tüm
   sunucularda aynı).
2. **Ödül büyüklükleri:** Görev ödülü olarak mama +0.5 / +1.0 luck ve 10–15 dk uygun mu? Boxes'ın
   `food` tavanı +2.0.
3. **S1.6 ile ilişki:** İlk oturum için ayrı "başlangıç görevleri" (ör. ilk 3 kutu, ilk servis)
   S1.6'da mı olsun, yoksa burada özel bir günlük set olarak mı?

## 9. Denetim (Q1–Q3) sonrası uygulamada değişenler

- **Q1:** 7 günlük giriş zinciri eklendi: `nextStreak(lastDay, today, streak)`, `loginReward(gün)`,
  `loginPreview(gün)`. Kaçırılan gün zinciri sıfırlamaz. 8. günden itibaren döngü baştan başlar.
  Ödüller: 50 Star Treat, snack, 100 Star Treat, iksir, 250 Star Treat, iksir + 250 Star Treat,
  **1000 Star Treat + dekor parçası**.
- **Q2:** Gün UTC gece yarısı, hafta Pazartesi (UTC). `generateStarter()` 5 adımlık zinciri kurar:
  ilk kutu, ilk servis, ilk Fuse, ilk yükseltme, sevme.
  - Adımlar sırayla gösterilir ve sırayla **alınır**, ama olaylar her adıma sayılır. Böylece 3.
    kutudaki ilk Fuse servisten önce gelse de boşa gitmez.
  - Ödüller küçük ve anında: 50 / 100 Star Treat, snack, iksir.
  - `upgrade_bought` olayı eklendi (EVENTS sonuna).
- **Q3:** Başarımlarda `badge` alanı isteğe bağlı. Hiçbiri işaretli değil; hangilerinin Roblox
  rozeti olacağına Mac karar verecek.
- Mama etkisi: `applyBuff` / `foodLuck`. Aynı kategoride en yüksek etki geçerli, süreler eklenir,
  en fazla 60 dk, food tavanı +2.0.
- S1.5b takibi: EconomySimSpec'teki 1. saat bandı 1.5–2.5 oldu (denetim cevabı 1a).
