# Denetim şartları ve kayıtlar

Denetçi: Mac oturumu (2026-09-25'ten beri; önceki denetçi Windows oturumu). Her aşama bu
maddelere göre ONAY/RED alır. RED'de gerekçe ve düzeltme şartı aşağıdaki kayda yazılır.

## Açık şartlar (Windows'un devir listesi + model kuralları)

1. **Kimlik sabitliği:** kedi, mutasyon, aksesuar, yetenek düğümü, müşteri türü, görev ve dekor
   kimlikleri için altın listeler; silme veya yeniden adlandırma testi kırsın.
2. **Oranlar:** gösterilen oran = gerçek oran (aynı fonksiyon). effectiveLuck ×25 tavanı. Unique
   luck'tan etkilenmez (1/5G), Studio'da ayrı küresel store, animasyondan önce talep.
3. **Tek gelir fonksiyonu:** bahşiş, sevme, dekor, dostluk dahil; 1 ve 10 saatlik simülasyon;
   toplam çarpan tavanı.
4. **İlerleme hedefleri:** 10 dk Epic / 1. gün Mythic / 1. hafta Secret / 1. ay Divine (±%25).
5. **Performans:** 8 kafe × dolu kafe + 12 müşteri senaryosunda parça, ışık, parçacık sayısı ve
   kare süresi; mobil düşük grafik ekran görüntüsü. Kedi başına ≤ ~18k üçgen (şu an ≈ 18k).
6. **Sunucu yetkisi:** kutu sonucu, cezbetme zamanlayıcısı, servis/bahşiş doğrulaması, oy tekliği
   sunucuda; oran sınırları ve `[UK:Ag]` kanıtı.
7. **Kalıcılık:** yeni store'da Play 1 → Play 2 kanıtı.
8. **Mesh:** ters sarılımlı kontur kabuğu; parça başına ≤ 3–5k üçgen; OBJ vertex rengi taşımadığı
   için renk MeshPart.Color + desen kabuklarıyla.
9. **"Goofy değil":** kafa genişliği gövde uzunluğunun ~%60–70'i; 4 vuruşlu yürüyüş, patiler
   kaymaz; yürürken baş sabit; kuyruk ≤ 0.4 Hz ve ≤ 20°; baş eğimi ≤ 45°; pozlar arası 0.4–0.8 sn
   yumuşak geçiş; zıplama/abartılı squash yok.

## Kayıtlar

| Tarih | Aşama | Karar | Not |
|---|---|---|---|
| 2026-09-25 | Kedi mesh kütüphanesi v1 (45 parça, 30k üçgen) | ONAY | Kedi başına ~18k üçgen; bacak çizgi bölgesi ters yazılmıştı, düzeltildi; QEM sadeleştirme + yüzeye oturtma eklendi. |
| 2026-09-25 | CatRig + gerçek mesh ile 21 ırk | ONAY (görsel) | Animatör (CatAnimator) ve davranış çizelgesi (CatBehavior) bekliyor. Eski CatModels.luau bozuk; aksesuar/özel ekler yeni rig'e taşınınca silinecek. |
| 2026-09-25 | S1.1 CatBehavior tasarım notu (selam/cat-behavior, 8ac760e) | **ŞARTLI ONAY** | Aşağıdaki D1–D8 değişiklikleriyle uygula. |
| 2026-09-25 | S1.1 CatBehavior uygulaması (selam/cat-behavior, b04216c) | **ONAY — main'e birleştirildi** | Studio'da 118/118 test, 24 kedi blok başına 10.3 ms; dağılım Lune ile birebir aynı (platformlar arası determinizm). Küçük takip işi: S1.1b (aşağıda). |
| 2026-09-25 | S1.1b yürüme tavanı (selam/cat-behavior-cap, 8f7ef30) | **ONAY — main'e birleştirildi** | Studio'da 120/120 test, 10.4 ms/blok. |
| 2026-09-25 | S1.2 CafeCustomers tasarım notu (selam/cafe-customers, 044e15b) | **ŞARTLI ONAY** | Aşağıdaki E1–E3 ve soru cevaplarıyla uygula. |
| 2026-09-25 | S1.2 CafeCustomers uygulaması (selam/cafe-customers, a8938a9) | **ONAY — main'e birleştirildi** | Studio'da 135/135 test, 1.62 ms. E3 yeni kuralı onaylandı. Takip: S1.2b (VIP yeniden deneme açığı). |
| 2026-09-25 | S1.4 Income tasarım notu (selam/income, 8c54f9e) | **ŞARTLI ONAY** | G1–G3 ile uygula; simülasyon ve ilerleme tablosu S1.5 Boxes'a taşındı. |
| 2026-09-25 | S1.2b VIP gerçek zaman penceresi (selam/vip-window, df5fbe0) | **ONAY — main'e birleştirildi** | Pencere oranı 0.287; çık-gir ile yeniden deneme yok; ilk müşterinin blok sınırını aşması çakışma yaratmıyor (test). |
| 2026-09-25 | S1.4 Income uygulaması (selam/income, ec95d5f) | **ONAY — main'e birleştirildi** | Studio'da 142/142 test (S1.2b ile birlikte). G1–G3 karşılandı; bozuk girdiye karşı `safe()` var. |
| 2026-09-25 | S1.5 Boxes tasarım notu (selam/boxes, 472ff67) | **ŞARTLI ONAY** | H1–H3 ile uygula. |
| 2026-09-25 | S1.5 Boxes uygulaması + simülasyon (selam/boxes, 0ee39f0) | **ONAY — main'e birleştirildi** | Studio'da 155/155 test; sayılar Lune ile aynı. 1. gün/hafta/ay hedefleri tuttu. Takip: S1.5b (kutu fiyat tablosu, puan kasası tavanı). |
| 2026-09-25 | S1.5b kutu fiyat tablosu (selam/boxes-prices, b59992f) | **ONAY — main'e birleştirildi** | Kilometre taşları tuttu: Cozy 18.7 dk, Fancy 1.45 sa, Royal 4.59 sa. 1. sa hedefi ~2 olarak güncellendi (aşağıda). |
| 2026-09-25 | S1.1c zaman pencereli POI / masaya gelen kedi (selam/timed-pois, 6a99bb0) | **ONAY — main'e birleştirildi** | Studio'da 157/157 test (S1.5b ile birlikte); müşteri pencerelerinin %47'sine kedi geliyor; ihlal yok. |
| 2026-09-25 | S1.3 Quests tasarım notu (selam/quests, 9198b48) | **ŞARTLI ONAY** | Q1–Q3 ile uygula. |
| 2026-09-25 | S1.6 Onboarding tasarım notu (selam/onboarding, bd63ff3) | **ŞARTLI ONAY** | Soru cevaplarıyla uygula. |
| 2026-09-25 | S1.3 Quests uygulaması (selam/quests, 57e1dfb) | **ONAY — main'e birleştirildi** | Q1–Q3 karşılandı (7 günlük zincir, başlangıç zinciri, UTC). |
| 2026-09-25 | S1.6 Onboarding uygulaması (selam/onboarding, 9501ba6) | **ONAY — main'e birleştirildi** | Studio'da 174/174 test. İlk ödül ≤ 3 sn, olay aralığı medyanı ≤ 3.3 sn, en uzun boşluk ≤ 66 sn, ilk Rare ≤ 26 sn, ilk Epic ≤ 8 dk %100; uzun vade hedefleri korunuyor. |
| 2026-09-25 | S1.7 Progression tasarım notu (selam/progression, ca769b7) | **ŞARTLI ONAY** | P1–P4 ve soru cevaplarıyla uygula. |
| 2026-09-25 | S1.7 Progression uygulaması (selam/progression, e2cf8af) | **ONAY — main'e birleştirildi** | Studio'da 182/182 test. P1–P4 karşılandı; R1 7.0 sa, tüm ağaç 24.1 sa, ilk kapstone 9.0 sa. Ayar takibi: S1.7b (1. saat Legendary 4.46 → ~2, seviye eğrisi, uzun test ayrımı). |
| 2026-09-25 | S1.7b Progression ayarı (selam/progression-tuning, a809689) | **ONAY — main'e birleştirildi** | 1. sa 1131 kutu / 2.26 Legendary; seviye zamanları hedefte; R1 7.9 sa. Hız kapıları kabul. **lure ×30 RED → S1.7c (öncelikli):** zoomies kapstone'u ulaşılamaz oluyordu. |
| 2026-09-26 | S1.7c lure seviye tablosu + ulaşılabilirlik (selam/lure-table, 637fc4f) | **ONAY — main'e birleştirildi** | Studio: normal 179/179 (12 sn), uzun 185/185 (~8.5 dk). Alınamayan içerik yok; lure L3 1.6 sa, L4 4.1 sa, L6 R1'den sonra; R1 ortanca 5.7 sa. |
| 2026-09-26 | p10–p90 raporu (selam/report-spread, 627e930) | **ONAY — main'e birleştirildi** | R1 p10 3.7 / p50 7.9 / p90 8.2 sa; 26. saat geliri p90 ortancanın ~4.5 katı. |
| 2026-09-26 | S2.1 CafeSave tasarım notu (selam/cafe-save, 25c442f) | **ŞARTLI ONAY** | Soru cevapları + **B1 büyük sayı politikası (zorunlu)**. |

## S1.1 CatBehavior — denetim notu (2026-09-25)

Genel: mimari doğru. Blok + hash çapası O(1) süreklilik sağlıyor, olay sırası deterministik,
test planı kapsamlı. Uygulamaya geçilebilir, **şu değişikliklerle**:

**D1 — Yürüme hızı (soru 2'nin cevabı).** Kedi rig'inde patilerin kaymadığı hız boy 1.0'da
≈ 1.29 stud/sn (`CatPoses.walkSpeed`). 4–8 stud/sn "kayan/koşan" kedi demek, yani goofy.
- `WALK_SPEED = 1.5` stud/sn sabit. Gerçek hız ±%15 bandında kalsın (test).
- Hedefi **mesafeyle** sınırla: tek yürüyüş ≤ 8 sn, yani ≤ 12 stud. Daha uzak POI'ye 2–3 ardışık
  `walk` segmentiyle (ara duraklarla) gidilsin; aradaki duraklar 0 sn olabilir (kesintisiz).
- Adım frekansını animatör hıza göre ayarlar; modül sadece süre ve mesafeyi verir.

**D2 — Kedi listesi değişince (soru 1'in cevabı).** Blok bekleme (10 dk) çok geç, tüm çizelgenin
zıplaması da kabul edilmez. Çözüm: bloklar zaten çapadan başladığı için sadece değişim anından
SONRASI yeniden hesaplanır.
- Girdi: `cafe.history = { { t = number, catIds = { string } } }` (zaman sıralı; sadece mevcut ve
  önceki blok içindeki değişiklikler gerekir). Blok, `tChange`'e kadar eski listeyle simüle edilir,
  sonra kedilerin o anki durumlarından yeni listeyle devam eder.
- **Yeni kedi** `cafe.entrance` noktasından kapıdan girer (ilk segment: girişten boş noktaya `walk`).
  **Çıkan kedi** için `state = "leave"`: kapıya yürür. Satılan/birleşen kedide istemci bunun yerine
  solma + parıltı gösterebilir; modül yine de `leave` segmentini üretir.
- Test: `tChange` öncesindeki segmentler, değişiklik yokmuş gibi hesaplanan segmentlerle birebir aynı.
  `tChange` sonrasında süreklilik (ışınlanma yok) korunur.

**D3 — Engeller.** Kafede masa, tezgâh ve kedi ağacı var; düz çizgi yürüyüş bunların içinden
geçmemeli.
- `cafe.obstacles = { { minX, maxX, minZ, maxZ } }` ekle. Hedef noktalar engel dışında olsun,
  yürüyüş doğrusu (kedi yarıçapı 0.8 stud payıyla) engelle kesişmesin. Kesişirse başka hedef dene
  (≤ 4 deneme), bulunamazsa `sit`.
- POI'lerin yaklaşma noktası engel dışında olmalı: `Poi.approachX/approachZ` (isteğe bağlı,
  yoksa x/z). Test: 1 saatlik simülasyonda hiçbir yürüyüş engel kesmiyor.

**D4 — POI türleri genişletilebilir.** Dekor yükseltmeleri yeni POI getirecek (araştırma: kedi
ağacı, pencere minderi, tırmalama direği, kalorifer önü…).
- `PoiKind` modülde bir listeden doğrulansın:
  `cushion, bowl, window, yarn, box, scratcher, tree, heater`.
- İsteğe bağlı `y` (yükseklik; pencere pervazı, ağaç katı) eklensin. Modül y'yi segmentte döndürür;
  zıplama/tırmanma animasyonunu Mac yapar.
- `tree` kapasitesi kat sayısı kadar olabilir.

**D5 — Çapa çakışması.** İki kedinin hash çapası aynı noktaya düşebilir. Çapa, sıralamada önceki
bir kedinin çapasına < 2 stud ise sıradaki hash'i (k = 1, 2, …) dene. Böylece sadece çakışan
kediler etkilenir. Çapalar engel ve POI alanı dışında olsun.

**D6 — Tohum.** Kafe tohumu **plot numarasından bağımsız** olsun: sadece sahibin UserId'sinden.
Aynı oyuncunun kafesi her sunucuda aynı davransın.

**D7 — Performans raporu.** Bir istemci 8 kafe × 24 kedi hesaplar. Lune'da 24 kedilik bir bloğun
hesap süresini ölçüp commit mesajına yaz (hedef < 20 ms/blok). `at()` her karede çağrılmayacak;
animatör segmentleri önbelleğe alır. `segments()` bunun için yeterli.

**D8 — Soru 3'ün cevabı.** Ayrı `idle` gerekmez; tavan beklemesi `sit` kalsın. Animatör `sit`
sırasında zaten etrafa bakınma oynatıyor.

Uygulama bitince aynı dala it; commit mesajında test çıktısı ve D7 süresi olsun.

## S1.1 CatBehavior uygulaması — denetim notu (2026-09-25)

**ONAY.** D1–D8 karşılanmış: saf modül (Roblox API'si ya da `os`/`math.random` yok), trigonometri
kullanılmamış, önbellek sınırlı (16 bağlam, blok başına ±2). Zincirleme hesap yalnızca liste
değişikliği varsa yapılıyor. Studio sonuçları: `[UK:BirimTest] 118 test, 118 geçti, 0 hata`,
`[UK:Perf] 24 kedi: blok başına 10.3 ms`. Dağılım çıktısı Lune'dakiyle aynı.

**SORULAR.md cevapları**
1. **Küçük kafede tavan:** N ≤ 3 için `max(1, …)`, N ≥ 4 için `max(2, floor(0.30 × N))`. Küçük
   kafede 2 kedinin aynı anda yürümesi görsel olarak sorun değil; %30 kuralı kalabalık kafe için.
   Test: tüm N = 1…30 için zorunlu aşım **0**.
2. **Çapa segmentinin bütçeyi aşması:** en fazla +10 sn kabul. Testte bu tavanı açıkça doğrula.
3. **`drift` bayrağı:** gerekmez, API küçük kalsın.

**S1.1b (takip, küçük):** 1. maddedeki tavan kuralı + testi. Ayrı dalda (`selam/cat-behavior-cap`).

## S1.2 CafeCustomers tasarım notu — denetim (2026-09-25)

Genel: çok iyi. Koltuk başına bağımsız çizelge, varışta sabitlenen ziyaret süresi ve oyuncu
eyleminin sadece memnuniyet/bahşişi etkilemesi, determinizmi ve sunucu doğrulamasını basit tutuyor.
**Şu değişikliklerle uygula:**

**E1 — VIP tekliği O(1) olsun.** "Oturumda en fazla 1 VIP" kontrolü koltukların oturum başından
beri taranmasını gerektirmesin. VIP'nin gelip gelmeyeceği ve geleceği zaman/koltuk oturum başında
`hash(tohum, sessionStart)` ile belirlensin (ör. 8★+ iken olasılık p; zaman oturum başından
itibaren üstel dağılımlı bir gecikme; koltuk hash ile). O ziyaret normal çizelgede o koltuğun
bloğuna "ayrılmış" olarak girsin. Yıldız 8'in altına düşerse iptal. Test: 1000 oturumda VIP ≤ 1.

**E2 — Menü yıldızla açılsın (soru 4).** 1★ `latte, cocoa`; 3★ `matcha`; 5★ `berry_tea`;
7★ `honey_milk`; 9★ `caramel`. `cafe.menu` yoksa yıldızdan türet. Müdavimin favori içeceği
kapalıysa açık içeceklerden birini ister ve favori bonusu almaz. Bu, yıldız yükseltmek için bir
hedef daha demek.

**E3 — Müdavim çakışması sınırlı kalsın.** "Düşük sıralı koltuk kazanır" kontrolü sadece zamanca
çakışan ziyaretleri (±83 sn) ve aynı müdavimi kontrol etsin; özyineleme derinliği testte
sınırlansın.

**Soru cevapları**
1. **AFK:** önerin kabul. Pencere sonunda kafe servisi, memnuniyet 0.4, düşük ama sıfır olmayan
   bahşiş. AFK payı raporlansın (beklenen ~%8–10).
2. **Tek gelir fonksiyonu:** bu dalda değil. **S1.4 Income** ayrı görev olsun ve S1.2'den hemen
   sonra gelsin. İçeriği: taban × boy × mutasyon × birleştirme × (1 + ek bonuslar) ve toplam çarpan
   tavanı; bahşiş, sevme, dekor ve dostluk bu fonksiyondan geçsin; 1 ve 10 saatlik simülasyon;
   ilerleme hedefleri tablosu (DENETIM şart 3–4). S1.2'de bahşiş şimdilik `passiveIncome`
   girdisiyle kalsın.
3. **Masaya gelen kedi:** S1.1c olarak kabul, S1.2'den sonra yapılsın. Modüller birbirini require
   etmesin: çağıran taraf CafeCustomers'tan zaman pencereli `lap` POI'lerini üretip
   `CatBehavior`'a `cafe.timedPois = { { poi, t0, t1 } }` olarak versin. `lap` POI_KINDS'in sonuna
   eklensin (altın liste).
4. Menü: E2.
5. **Yıldız ağırlıkları** (50/35/15) ve **açılma tablosu** kabul. Dekor puanı ölçeği dekor modülü
   yazılınca kalibre edilecek; şimdilik 0–35 girdi olarak kalsın.

Sıra: S1.2 uygulaması → S1.4 Income → S1.1c → S1.3 Quests.

## S1.2 CafeCustomers uygulaması — denetim (2026-09-25)

**ONAY.** Saf modül. Varış aralıkları hedefte (20.85 / 16.17 / 10.20 sn). Bahşiş payı tipik
%16.7–18.3, en iyi ≤ %23.3, AFK %7.4–8.1: DENETIM şart 3 hedefinde. Performans 1.62 ms (Studio).

**E3 yeni kuralı ("önce gelen kazanır", eşitlikte düşük koltuk): ONAY.** Gerekçe doğru:
"değişiklik öncesi birebir aynı" şartıyla uyumlu olan tek kural bu ve özyineleme gerektirmiyor.

**S1.2b (takip, birleştirmeden sonra hemen): VIP yeniden deneme açığı.** VIP şansı oturum başına
%50 olduğu için oyuncu çıkıp girerek (yeni `sessionStart`) VIP'yi yeniden deneyebilir. Bu hem
sömürülebilir hem de "çok nadir ünlü" hissini bozar (1000 oturumun 468'inde geliyor).
- VIP gerçek zamana bağlansın, oturuma değil. Zaman `VIP_WINDOW = 10800` sn'lik (3 sa) pencerelere
  bölünsün; pencere sınırları tohumla kaydırılsın. Her pencerede `hash(tohum, pencere)` ile
  p = 0.30 olasılıkla, pencere içinde uniform bir anda tek VIP varışı olsun.
- VIP yalnızca o anda sahip çevrimiçiyse (oturum açık, `t ≥ sessionStart`) ve yıldız ≥ 8 ise gelir;
  aksi halde o pencerede kaçmış olur. Koltuk ve yer ayırma mantığı aynen kalır (O(1)).
- Beklenen: 8★+ ve sürekli çevrimiçi bir oyuncu için ~10 saatte bir VIP.
- Testler: farklı `sessionStart` değerleri VIP zamanını değiştirmez (yeniden deneme yok); 1000
  pencerede oran 0.30 ± 0.05; pencerede en fazla 1 VIP.

## S1.4 Income tasarım notu — denetim (2026-09-25)

Formül araştırmayla uyumlu: taban × Fuse × mutasyon × boy × (1 + B), B ≤ 3.0; genel tavan
taban × 10 000 ve sevme dahil en son uygulanıyor. **Şu değişikliklerle uygula:**

**G1 — "Dostluk" (soru 1).** Kastedilen **kedi dostluğu**: Windows araştırması A4'teki bakım
balonları ve sevmeyle artan, **kedi başına** dostluk seviyesi.
- Seviye 0–10, seviye başına +%2 ve yalnızca o kediye uygulanır. `CatIncomeInput.friendship`
  alanı olsun; `B_kedi = B_ortak + dostluk`, tavan yine 3.0.
- Roblox arkadaş bonusu da **ayrıca** kalsın: `friends` alanı, arkadaş başına +%10, en fazla +%30,
  ortak B içinde. Sosyal teşvik çalma olmadan sağlanmış olur.

**G2 — Kutular ayrı görev (soru 2): S1.5 Boxes.** Kutu türleri (Basic ×1, Cozy ×1.5, Fancy ×2.5,
Royal ×4, Cosmic ×7), fiyatlar (Basic ≈ 20 sn gelir, her üst kutu ×8), effectiveLuck formülü ve
×25 tavanı, pity (Epic soft 110 / hard 150, Legendary 1100 / 1500), Star Treat puanı, "her 10. kutu
Lucky", mutasyon zarı (1/20, 1/200, 1/2000; kaynaklar en fazla ×3), Unique küresel talep kancası
(Unique luck'tan etkilenmez, 1/5G). Kimlikler altın listede. **Oyuncu modeli simülasyonu, 1 ve
10 saatlik rapor ve ilerleme hedefleri tablosu S1.5'te** (Income + Boxes birlikte). S1.4 yalnızca
formül, payout, offline ve bunların testleri.

**G3 — Fuse (soru 3).** `3.5^(L−1)`, en fazla L5 (×150): kabul.

Sıra: S1.2b → S1.4 → S1.5 Boxes → S1.1c → S1.3 Quests.

## S1.2b ve S1.4 — denetim (2026-09-25)

**S1.2b ONAY.** VIP artık 3 saatlik gerçek zaman penceresine bağlı: çıkıp girmek VIP'yi yeniden
denemiyor. Koltuk bloklarının gerçek zamana hizalanması doğru bir karar. Oturumun ilk müşterisi
blok sınırını aşınca sonraki blok o müşterinin çıkışından başlıyor; çakışma testi geçiyor.
En iyi senaryoda bahşiş payı %24.0 (≤ %25), kabul.

**S1.4 ONAY.** Formül tasarımla birebir aynı. Tavanlar doğru sırada uygulanıyor: kategori
tavanları, B ≤ 3.0 ve en son taban × 10 000. `payout` kesir taşıyarak ödüyor, yani uzun sürede
kayıp yok. Bozuk kayıttan gelen NaN veya negatif girdi 0'a düşüyor.

## S1.5 Boxes tasarım notu — denetim (2026-09-25)

Genel: iyi. Gösterilen olasılık = pity dahil gerçek olasılık (şart 2), `open` yan etkisiz, Unique
talebi sunucuda. **Şu değişikliklerle uygula:**

**H1 — Unique oranı (soru 1): 1/5 000 000 000.** ARASTIRMA ve önceki karar bu yönde; katalogdaki
1e9 eski kalmış. `CatCatalog.TIERS`'teki Unique `oneIn = 5e9` olsun, bu dalda düzelt ve ilgili
testleri güncelle. Kedi kimliklerine dokunma (altın liste aynı kalır). Unique luck'tan etkilenmez.

**H2 — Basic fiyatı (soru 2): 10 dakika hedefi öncelikli.** Önerin kabul.
- Sıfırıncı dakikada Basic ≤ 5 sn'lik başlangıç geliri olsun. İlk dakikalarda asıl sınırlayıcı
  cezbetme süresi (4 sn) olsun.
- Onboarding için ücretsiz başlangıç kutusu (garantili Uncommon) kalsın.
- `BASIC_PRICE` değerini simülasyon kalibre etsin ve raporlasın. Para yutağı üst kutular, dekor ve
  yükseltmeler.

**H3 — Star Treat ve Wish Box (soru 3).** ×25 tavanı yüzünden "×10 luck"lı bir Wish Box ileri
oyunda hiçbir şey kazandırmıyor; özel an olmaktan çıkıyor.
- **Wish Box:** o tek açılışta etkin luck ×2 ve bu açılış için tavan ×50. Her aşamada anlamlı olur.
- Puanlar 1/2/4/8/16 kalsın ve yalnızca satın alınan kutulardan gelsin (Wish Box puan vermez).
- Eşik simülasyonla şu hedeflere göre kalibre edilsin:
  - Tipik oyuncu ilk Wish'i **1. gün** içinde (~3 saat) alsın.
  - Tavan hızda (Cosmic, 2 kutu/sn) Wish en sık **5 dakikada bir** gelsin.
  - Varsayılan eşik 5000; raporda 10 dk / 1 sa / 10 sa için Wish sıklığı olsun.

Simülasyon kontrollerine ekle: luck hiçbir açılışta ×25'i (Wish'te ×50'yi) aşmıyor; Unique zarı
luck'tan bağımsız (sabit zar dizisiyle test).

Sıra: S1.5 → S1.1c → S1.3 Quests.

## S1.5 Boxes uygulaması — denetim (2026-09-25)

**ONAY.** `chances` (pity + Unique dahil) ile `open` aynı mantığı kullanıyor: gösterilen oran gerçek
orana eşit (şart 2). Unique luck'tan bağımsız ve `needsClaim` ile sunucuya bırakılıyor; talep
başarısız olursa Unique hariç yeniden çekiliyor. Luck kategori tavanları, Lucky ×2, ×25 ve Wish'te
×2/×50 doğru. `open` yan etkisiz. Simülasyon: 10 dk'da 150 kutu, 8.2 Rare, Epic %100; 1. gün
Legendary 16.2 / ilk Mythic %83; 1. hafta Secret 3.24; 1. ay Divine 3.24 / Celestial %28. Hepsi
±%25 içinde.
Mac tarafı: Studio test aracı (`tools/sync_to_studio.py`) `tests/sim` alt klasörünü desteklemiyordu;
düzeltildi.

**SORULAR cevapları**

1. **Fiyat adımı: (d) tek adım yerine kutu başına fiyat tablosu.** ×8 ile kutu merdiveni bir saatte
   bitiyor; ×1000 ile 10. saatte hâlâ Cozy'de kalınıyor. İkisi de kötü.
   `Boxes.PRICE_STEP` yerine `Boxes.PRICES = { basic = 12, cozy = ?, fancy = ?, royal = ?, cosmic = ? }`
   olsun ve değerleri simülasyon şu kilometre taşlarına göre kalibre etsin (tipik oyuncu):
   - İlk Cozy alımı: **10–20. dakika**
   - İlk Fancy: **1–2. saat**
   - İlk Royal: **3–6. saat** (1. gün)
   - Cosmic: rebirth ≥ 1 kapısı aynen kalır
   - Ve mevcut hedef: **1. saatte ~1 Legendary (±%25)**

   Taban gelirler (CatCatalog) araştırmadan geliyor, değişmesin. Hepsi aynı anda tutmazsa hangi
   taş çatıştı, raporla; karar birlikte verilir. Rapora "ilk alım zamanı" satırı ekle
   (kutu türüne göre).
2. **Wish: eşik 5000 + iki Wish arası ≥ 5 dk kabul.** Ek şart: puan kasası sınırsız büyümesin.
   Tavan hızda 5 dakikada 9600 puan birikip 5000 harcanıyor. Kasa en fazla **10 000** puan
   (en fazla 2 bekleyen Wish) olsun, fazlası yanar. Test ekle.

**S1.5b (küçük takip):** 1. ve 2. maddeler. Dal: `selam/boxes-prices`.

Sıra: S1.5b → S1.1c (kedilerin müşteri masasına gelmesi) → S1.3 Quests.

## S1.5b ve S1.1c — denetim (2026-09-25)

**S1.5b ONAY.** Fiyatlar: basic 12, cozy 1100, fancy 5000, royal 30 000, cosmic 200 000.
Kilometre taşları hedef aralıkta. Star Treat kasası 10 000.
- **SORULAR 1 (1. saat Legendary çatışması): (a).** 1. saat hedefi **~2 Legendary (1.5–2.5)**
  olarak güncellendi. Gerekçe: kullanıcı yeni oyuncuya yüksek dopamin istiyor ve ilk saatte
  belirleyici olan kutu sayısı. 1. gün, hafta ve ay hedefleri değişmedi (±%25). Testteki üst sınır
  2.5 olsun.
- **SORULAR 2 (Cosmic fiyatı):** 200 000 geçici olarak kabul. Rebirth modellenince (S1.7)
  simülasyonla kalibre edilecek.

**S1.1c ONAY.** `timedPois` çağıran taraftan geliyor, modüller birbirini require etmiyor. "lap"
altın listenin sonunda. Engel içindeki zamanlı POI hata vermeden atlanıyor. Önbellek, zamanlı POI
imzasıyla doğru ayrışıyor.

## S1.3 Quests tasarım notu — denetim (2026-09-25)

İyi: ödül hiçbir zaman Cash değil, deterministik seçim, profil anlık görüntüsüyle uygunluk, yan
etkisiz ilerleme. **Şu değişikliklerle uygula:**

**Q1 — 7 günlük giriş zinciri eksik** (ARASTIRMA §3 ve dopamin kuralı 9).
- `Quests.loginReward(streakDay)` ve `Quests.nextStreak(lastDay, today, streak)` eklensin.
- Ödüller artarak gitsin; 7. gün büyük ödül: star_treats_1000 + decor_piece.
- **Cozy kural:** bir gün kaçırılırsa zincir sıfırlanmaz, kaldığı günden devam eder.
- 2. gün ödülü ilk oturumda önizleme olarak gösterilebilsin: `Quests.loginPreview(streakDay)`.

**Q2 — Soru cevapları:**
1. Gün sıfırlaması **UTC** gece yarısı. Hafta Pazartesi (UTC) başlar.
2. Ödül büyüklükleri **kabul** (mama +0.5 / 10 dk, +1.0 / 15 dk; food tavanı +2.0; süre en fazla
   60 dk).
3. **Başlangıç görevleri burada (Quests'te)** yaşasın: `Quests.generateStarter()`. İlk oturum
   için 5 adımlık **sıralı** zincir: ilk kutu → ilk servis → ilk Fuse → ilk yükseltme → bir kediyi
   sev. Her adımda küçük ve anında ödül. S1.6 bu zinciri kullanır, tamamlanan her adım kayda değer
   olaydır.

**Q3 — Rozetler:** başarım listesi uygun. Roblox rozeti oluşturmanın maliyeti olabileceği için
(günlük ücretsiz kota) oyunda hepsi başarım olarak kalsın. Hangilerinin gerçek Roblox rozeti
olacağına Mac karar verir. Modülde `badge` alanı isteğe bağlı olsun.

## S1.6 Onboarding tasarım notu — denetim (2026-09-25)

İyi: garantiler açık gösteriliyor, `minTier` ile Boxes'a pity gibi bağlanıyor ve gösterilen oran =
gerçek oran korunuyor. **Soru cevapları:**
1. **İlk Fuse:** önerin kabul. 2. ve 3. kutu, 1. kutudaki kediyle **aynı kimlik** olsun.
   3. kutuda ilk Fuse gerçekleşsin. 2. ve 3. kutu "yeni tür" sayılmaz, Fuse kayda değer olaydır.
2. **Başlangıç şansı yalnızca Rare–Legendary** basamaklarının N'sini bölsün; Mythic ve üstü
   normal luck ile kalsın. Böylece erken Mythic nadirliği ve rekabet korunur, ilk 30 dakikanın
   heyecanı Rare/Epic/Legendary'den gelir. 1. saat Legendary hedefi ~2 (1.5–2.5), yukarıdaki S1.5b
   kararıyla aynı.
3. **Seviye:** şimdilik basit bir eğri modelle. XP: kutu 1, Fuse 5, servis 2, yeni tür 3. n.
   seviye için toplam XP `10 × n^1.5`. Gerçek seviye, yetenek ve rebirth modülü S1.7 olacak ve bu
   eğrinin yerini alacak.

Sıra: S1.3 → S1.6 → S1.7 (Seviye + yetenek ağacı + rebirth, tasarım notuyla başla).

## S1.3 ve S1.6 uygulamaları — denetim (2026-09-25)

**ONAY (ikisi).** Saf modüller. Studio'da 174/174 test. Başlangıç garantileri `minTier` ve
`exactTier` ile Boxes'a bağlı; `chances`, `open` ve `reroll` aynı yoldan geçiyor (gösterilen oran
gerçek oran). Başlangıç şansı yalnızca Rare–Legendary'yi etkiliyor. İlk oturum yoğun ve ödüllü:
ilk ödül 3 sn'de, olay aralığı medyanı 3.3 sn, en uzun boşluk 66 sn. Kullanıcının "yeni oyuncuya
yüksek dopamin" isteğini karşılıyor. Uzun vade hedefleri (gün, hafta, ay) bozulmadı.

## S1.7 Progression tasarım notu — denetim (2026-09-25)

Genel: kapsam doğru. Bütün bonuslar mevcut tavan zincirinden geçiyor. **Şu değişikliklerle
uygula:**

**P1 — Seviye eğrisi 15–20 saati tutamaz.** 10 × n^1.5 eğrisinde 40. seviye 2 530 XP eder.
Saatte ~1000 kutu olduğu için bu yaklaşık 2–3 saatte dolar. Çözüm:
- İlk 10 seviye S1.6 eğrisiyle aynı kalsın (ilk oturumun ritmi doğrulandı).
- Sonrasında eğri dikleşsin (ör. seviye başına ×1.12). Simülasyon kalibre etsin.
- Hedef (soru 1): ilk kapstone ~8–10 sa, tüm ağaç (40 puan) **~25 sa** (±%25), yani 2. hafta.
  Rapora seviye 10 / 20 / 30 / 40 zamanlarını ekle.
- 40'tan sonraki seviyeler her seviyede 250 Star Treat versin (uzun vadeli sürekli ödül).

**P2 — Kutu yeri kaynakları tavanı aşıyor.** Taban 1 + yükseltme 2 + extra_box_spot + zoomies + R3
toplamı 5 ediyor. Tavan 3 (ARASTIRMA: en iyi durumda 3 yer). Tek düzen şu olsun:
- Taban 1.
- `box_spots` yükseltmesi 0–1 (+1).
- `extra_box_spot` düğümü (+1).
- Toplam 3.
- **zoomies** kapstone'u yer vermesin, en hızlı cezbetmeyi **2.0 sn'den 1.5 sn'ye** indirsin:
  yükseltme + hız dalı en fazla 2.0 sn'ye kadar gitsin, 1.5 sn yalnızca zoomies ile. Böylece
  tavan ~2 kutu/sn korunur.
- **R3** açılımı kutu yeri olmasın; yerine Kutu Arabası'nda özel stok.

**P3 — Yuva ve performans tavanı.** Kafe başına en fazla 24 kedi (CatBehavior ve performans
bütçesi). `cat_slots` 8 → 20 (ikişer) + chonky_love +4 = en fazla 24. Depo 50 → 150 aynen.

**P4 — Yükseltme tablosu sadeleşsin.** 25 / 50 / 100 kilometre taşı kuralı 0–10 seviyeli
yükseltmelerde anlamsız; kaldır. Maliyetler taban × 1.15^seviye. İlk 3 yükseltme ≤ 30 sn'lik gelir
(dopamin kuralı 5).

**Soru cevapları**
1. P1: tüm ağaç ~25 sa, ilk kapstone ~8–10 sa.
2. **İlk rebirth ~6–8 sa (2. gün): kabul.** Simülasyonda 1. saatte gelir ~5 200/s, yani 1M Cash
   birkaç dakikada birikir. Rebirth bedeli sabit 1M olamaz; ilk bedel ve ardışık çarpan
   (varsayılan ×3) simülasyonla kalibre edilsin: R1 6–8 sa, R2 R1'den +3–5 sa. Cosmic fiyatı,
   R1'den sonra ~30 dk içinde ilk Cosmic alınacak şekilde kalibre edilsin.
3. Etkiler **kabul**, P2 ve P3 düzeltmeleriyle: luck skill toplamı +1.0 (tavan), gelir skill
   toplamı +1.0 (B ≤ 3.0 içinde). lucky_tenth (8. kutu) kabul. fuse_master'ın "bir seviye fazla"
   şansı L5 tavanını aşmasın.
4. Öncelik Servet → Şans → Hız → Bakım **kabul**. Rapor ikinci bir öncelikle de verilsin
   (Şans → Servet → Hız → Bakım) ve iki sonucun farkı gösterilsin.

## S1.7 Progression uygulaması — denetim (2026-09-25)

**ONAY (kod).** Saf modül, 28 düğüm, tavanlar doğru: kutu yeri ≤ 3, yuva ≤ 24, zoomies 1.5 sn,
fuse ≤ L5. Uzun vade zamanları hedefte: R1 7.0 sa, R2 +3.9 sa, ilk kapstone 9.0 sa, seviye 40
24.1 sa. İki öncelik arasındaki fark küçük (+0.4 sa). Sorunlar ayarla ilgili; **S1.7b**'de
çözülecek:

**SORULAR cevapları**
1. **1. saat Legendary 4.46 → hedef ~2 (1.5–2.5) korunuyor. (b) ve (c) birlikte uygulansın:**
   - (b) Şans dalına seviye kapıları: lucky_paws_1 L15, lucky_paws_2 L20, lucky_paws_3 L25,
     mutation_nose_1 L18, mutation_nose_2 L28, lucky_tenth L30. Kapstone kuralı aynen. İlk saatte
     luck skill olmasın.
   - (c) lure_speed maliyet çarpanı 1.15'ten daha dik (başlangıç 1.4, simülasyon kalibre etsin).
     İlk saatte ~1000 kutu (±%15) olsun; ilk iki yükseltme yine ≤ 30 sn'lik gelir (dopamin
     kuralı 5).
   - Gerekçe: ilk saatin heyecanı Rare/Epic ve 1–2 Legendary'den gelmeli. 4–5 Legendary bu
     basamağı ilk saatte sıradanlaştırır. Başlangıç şansı (Rare–Legendary) ve garantiler kalıyor.
2. **Seviye eğrisi yumuşasın, sıçrama olmasın.** 10 → 11 adımı ×17 artıyor, ayrıca 10. seviye
   1.8 dakikada geliyor (çok sıkışık). Yeni kural:
   - Ardışık iki seviye adımı arasındaki oran ≤ 1.6.
   - Zaman hedefleri (±%25): L5 ~3 dk, L10 ~12 dk, L15 ~1 sa, L20 ~4–5 sa, L30 ~10–11 sa,
     L40 ~24 sa.
   - S1.6 ilk oturum ölçütleri korunsun: medyan ≤ 30 sn, en uzun boşluk ≤ 90 sn. Seviye olayları
     dağılır, görevler ve rozetler ritmi taşır.
3. **Uzun simülasyonlar ayrı koşuya taşınsın: evet.** `lune run tests/run` < 30 sn olsun (hızlı
   birim testleri + kısa simülasyon). `lune run tests/run long` tüm uzun simülasyonları çalıştırsın.
   **Ekonomiyi etkileyen her dalda** commit mesajına iki koşunun çıktısı da yazılsın.
   (Mac: Studio test aracına `--long` bayrağı eklenecek.)
4. **cozy_corner (sevme +%5): kabul.** Sevme çarpanı 1.2 → 1.25 olarak Income'daki tavan
   zincirinin içinde kalsın, test edilsin.

**S1.7b:** 1–4. maddeler. Dal: `selam/progression-tuning`.

## S1.7b Progression ayarı — denetim (2026-09-25)

**ONAY (birleştirildi).** Studio'da normal koşu 179/179 (~10 sn), uzun koşu 184/184 (~3 dk 15 sn).
- 1. saat: 1131 kutu, 2.26 Legendary (1.5–2.5).
- Seviye zamanları: L5 3.2 dk, L10 13.2 dk, L15 1.1 sa, L20 4.2 sa, L30 9.9 sa, L40 23.4 sa.
- En büyük seviye adımı oranı 1.29.
- R1 7.9 sa, R2 R1'den +4.8 sa.
- İlk oturum ölçütleri korunuyor (en uzun boşluk 67 sn).

**SORULAR cevapları**
1. **Hız dalı seviye kapıları (quick_lure L16/L19/L22, extra_box_spot L24): KABUL.** İlk saatte
   puanlar Servet ve Bakım'a gidiyor; oyuncunun anlamlı seçimi yine var.
2. **lure_speed ×30: RED.** Maliyet 30 × 30^seviye olduğu için 5–10. seviyeler pratikte hiç
   alınamıyor: 10. seviye ≈ 5.9e14 Cash, yani 26. saatteki gelirle (6.6e6/s) yaklaşık 3 yıl. Buna
   karşın `Boxes.lureTime`'da zoomies'in 1.5 sn etkisi `upgradeLevel ≥ LURE_LEVELS (10)` şartına
   bağlı. Kapstone **ulaşılamaz** oluyor. Ayrıca rebirth Cash yükseltmelerini sıfırladığı için
   her rebirth'ten sonra aynı duvara çarpılıyor.

**S1.7c (öncelikli, yeni özellikten önce):**
- `lure_speed` geometrik çarpan yerine **seviye başına maliyet tablosu** kullansın ve **en yüksek
  seviyesi ulaşılabilir** olsun (öneri: max 6). Simülasyon kalibre etsin:
  - Seviye 1–2 alındıkları anda ≤ 30 sn'lik gelir (dopamin kuralı 5).
  - Seviye 3 ~1.5–2 sa, seviye 4 ~4 sa, seviye 5 ~R1 öncesi, seviye 6 R1'den sonraki ilk birkaç saat.
  - 1. saatte kutu sayısı ~1000–1150 kalsın.
- `LURE_UPGRADE_STEPS` en yüksek seviyede 2.0 sn'ye varacak şekilde yeniden dağıtılsın; zoomies
  şartı "yükseltme en üstte + 3 quick_lure düğümü" olsun.
- **Ulaşılabilirlik testi (uzun koşu, genel kural):** tipik oyuncu 40 saatlik simülasyonda **her
  yetenek düğümünü ve her yükseltmenin en üst seviyesini** en az bir kez alabilsin.
  Alınamayanları raporla; test kırılsın. Bu, benzer "ölü içerik" hatalarını ileride de yakalar.

## S1.7c — denetim (2026-09-26)

**ONAY.** lure_speed artık 6 seviyeli bir tablo: 30 / 150 / 400k / 1.6M / 3M / 20M; en üst seviye
2.0 sn, zoomies ile 1.5 sn. Uzun koşudaki ulaşılabilirlik testi 40 saatte her düğümün ve her
yükseltmenin alındığını doğruluyor ("alınamayanlar: yok"); kalıcı bir koruma oldu.
- 1. saat: 1141 kutu, 2.21 Legendary.
- R1 ortancası (4 oyuncu): 5.7 sa. Hedef 6–8 sa, ±%25 bandın içinde.
- Tek tek oyuncularda R1 3.7–7.9 sa arasında değişiyor. Bu, RNG'nin doğal şans farkı.

**Not (bloklamaz, ileride):** uzun koşu raporunda R1 ve 26. saat geliri için ortancanın yanında
p10–p90 aralığı da gösterilsin (8 oyuncu). Şans farkının genişliği görünür olur.

**Mac tarafı:** Studio test aracı artık testleri Studio içinde arka planda çalıştırıyor. Uzun koşu
(~8.5 dk) Studio MCP'nin ~5 dk istek sınırına takılmıyor. `--long` sonrası `_G.KEDI_LONG`'un
kalıcı kalması düzeltildi.

## p10–p90 raporu — denetim (2026-09-26)

**ONAY.** Şans farkı görünür oldu:
- Şanslı oyuncu (erken Legendary veya Mythic) R1'e ~3.7 saatte, ortanca oyuncu ~7.9 saatte ulaşıyor.
- 26. saatte gelirin üst ucu (p90) ortancanın ~4.5 katı.

RNG oyunu için kabul. Ancak Cash/s panosu şanslılara kayacak. Bu yüzden rekabet panolarında
**emeği de ödüllendiren** kategoriler olacak (haftalık Kafe Puanı: servis, memnuniyet, müdavim
kalbi). Bu, S3 aşamasında tasarlanacak.

**Not (süreç):** commit mesajındaki "Normal koşu / Uzun koşu" satırları boş kalmış. Çıktılar
yapıştırılsın (SELAM kural 4).

## S2.1 CafeSave tasarım notu — denetim (2026-09-26)

Şema, reconcile adımları, askı listesi ve kimlik sabitliği yaklaşımı çok iyi. **Şu değişikliklerle
uygula:**

**Soru cevapları**
1. **Depo tavanı oyuncuya göre değişsin.** `Rules.storageCapacity(progression) → number` olsun
   (yükseltme + cozy_storage düğümleri). Mutlak tavan **200**. Taşan kediler askıya gider, asla
   silinmez. Ek olarak saf bir yardımcı: `CafeSave.fitsStorage(data, capacity) → boolean`. Sunucu
   (Mac) bununla, depo kapasitesini mevcut kedi sayısının altına düşürecek bir yetenek sıfırlamasını
   reddedecek.
2. **Askıdaki kediler gösterilsin:** gri ve dokunulmaz, kısa bir açıklamayla. Metin `Strings`'te,
   ör. "2 cats are napping at the Cat Spa". Katalog dönünce ya da yer açılınca kendiliğinden
   geri gelsinler.
3. **Eski store okunmayacak, göç yok: doğru.** Eski oyun hiç yayına çıkmadı, sadece test verisi var.

**B1 — Büyük sayı politikası (zorunlu, bu dalda).** Şema Cash'i `MAX_INT` (2^53 ≈ 9e15) ile
kırpıyor. `Economy.MAX_MONEY` da 2^53 ve `Economy.add` sonucu sessizce oraya kesiyor. Ama ekonomi
bunu aşıyor:
- Rebirth bedeli 4e8 × 15^(n−1). R10 ≈ 1.5e19, yani tavanın üstünde.
- Gelir 26. saatte ~2e7/s ve artmaya devam ediyor.

Bu haliyle ileri oyunda para sessizce kırpılır ve rebirth'lere ulaşılamaz. Karar:
- `Economy.MAX_MONEY = 1e300`, sonlu double. Miktar geçerliliği: pozitif ve sonlu. Tam sayı şartı
  yalnızca 2^53'ün altında (`floor`); üstünde double kabul, idle oyunlarda olağan.
- `Economy.format`: son ekler en az 1e63'e kadar uzasın
  (K M B T Qa Qi Sx Sp Oc No Dc Ud Dd Td Qad Qid Sxd Spd Ocd Nod Vg), ötesi bilimsel gösterim
  ("1.23e66").
- `Income.payout`: `rate × dt ≥ 2^53` ise tam sayıya yuvarlama ve kesir taşıma yapılmasın
  (kesir anlamsız), doğrudan ödensin.
- `CafeSave.reconcile`: cash 0..MAX_MONEY (MAX_INT değil). Tam sayı alanlar (sayaçlar, uid) MAX_INT
  ile kalsın.
- **Testler:**
  - add ve spend 1e20 ile 1e100'de doğru çalışıyor.
  - R10 ve R20 bedelleri temsil edilebiliyor ve ödenebiliyor.
  - format çıktıları doğru.
  - Uzun koşuya 100 saatlik bir simülasyon (2 oyuncu) eklensin: Cash ve gelirin büyüklüğü ile
    ulaşılan en yüksek rebirth raporlansın.


## S2.1 CafeSave uygulaması + B1 — denetim (2026-09-26): **ONAY**, birleştirildi

- Birim testlerin hepsi geçti (202). Uzun koşu yerelde tekrarlandı. B1 ve `payout` doğru.
- Kutu açılışında kafe ve depo doluysa `newCat` kediyi askıya atıyor. Askı listesinin tavanı yok,
  bu yüzden sunucu (Mac) bu durumda kutu açılışını "Storage full" ile reddedecek. Saf tarafta
  değişiklik gerekmiyor.
- **Rebirth sorusu:** `REBIRTH_GROWTH = 15` kalsın. 100 saatte R5, R10 ise uzun vadeli hedef
  (elde tutma). Sık gelen kilometre taşını artık S2.5 kafe basamakları veriyor.

## S2.2 Decor tasarım notu — denetim (2026-09-26): **ONAY**, sorulara cevaplar

1. Kaldırılan ya da geçersiz parçalar `cafe.stored`'a gider. Satış yok.
2. `cafe.stored` ve `cafe.counterLevel` CafeSave'in sonuna eklensin (şema v1 içinde, varsayılanlı).
3. Dekor rebirth'te korunur.
4. 48 × 40 stud ızgara, kapı ön ortada, tezgâh arka solda: uygun. Kedi ağacı katındaki kafeleri
   bu ölçüye göre kuruyorum.
- **Değişiklik:** kilitlerdeki `★n`, S2.5 kafe basamağı `n` olur (`canBuy(..., tier, ...)`).
  Kullanıcı kafe yükseltmesini satın alınan basamaklar olarak onayladı. Yıldız artık sadece puan.

## Mac notu: harita v2 ve iç mekân ölçüleri (2026-09-26) — Selam için
- Kafe iç mekânı artık **128 × 96 stud** (Adopt Me gibi ayrı oda). Decor ızgarası: hücre 2 × 2 →
  **64 × 48 hücre**. Kapı ön ortada x 58..70 (hücre x 29–34, z 0–1 ayrılmış), tezgâh arka solda
  x 0..12, z 88..96. `Decor.GRID` ve CatBehavior `bounds` buna göre.
- Sunucu **8 kişi**, 8 kafe (`CafeCustomers`/`Decor` kafe başına; sayı etkilemez).

## S2.6 + S3 + S4.1–S4.9 toplu denetim (2026-09-27): **ONAY**, main'e birleştirildi
- 289/289 birim test. Güvenlik: kutu bekleme süresi sunucu zamanıyla, oturum listesi sınırlı, reddedilen
  eylem veriyi değiştirmez; ürün/grup ödülü yalnızca sunucudan (Validate). Starter Paws 48 sa firstJoin'den.
- Selam kararları kabul: sellCat, rebirth taşması askıya, Group Kitty yerine şimdilik 3 Fancy hediye kutusu,
  fiyat ayarları (Royal 120K, T6 5e8, T8 1.2e12, T9 1.2e13).
- **Mac ayarı (12f2416):** simülasyon ödüller açık (gerçek oyun); bedava ödül mamaları `mini_snack` +0.1 /
  `lucky_sip` +0.2 (paralı ürünler güçlü kalır); ilk rebirth 5.5e8 (R1 ~6.5 sa).
- **Açık (Selam'da):** ödüller açıkken 1 sa Legendary 2.97 (hedef 1.5–2.5). Wish eşiği ve başlangıç luck'ı
  denendi, yetmedi; kaynak araştırılıyor. Uzun koşu ve S4.10 pass raporu yerelde (Mac) koşuyor.
- Kardeş modüller `require("./X")` ile: Studio'da doğrulanacak (entegrasyonda).

## selam/econ-legendary (2026-09-27): **ONAY**, main'e birleştirildi
- 289/289 birim, uzun koşu 297/297 (Mac yerelde). 1 sa Legendary 2.23, T7 19.1 sa, T8 38.2 sa (2e12 doğrulandı).
- Kabul: Cozy 6000, Legendary 1/1250, `box_spots` seviye 18 kapısı (`buyUpgrade` → "locked"), T7/T8 bedelleri.
- **Kullanıcı kararı (Mac ayarı):** 2× Cash **gerçek ×2**, en son çarpan (toplamsal hâlde 1. gün ×1.09,
  1. hafta ×1.23 veriyordu; adı yanıltıcı olurdu). Starter +0.10 gelir ve pass luck'ı toplamsal kalır.
  `Passes.MAX_INCOME_MULT` = `IncomeTick.MAX_PASS_MULT` = 2, `MAX_INCOME_BONUS` = `Income.MAX_PASS_BONUS` = 0.1.
- İlk saat "hepsi açık" farkı (×4.99) kullanıcı kararıyla olduğu gibi kalır. "Hepsi açık" 1 gün/1 hafta oranı
  2× Cash ile yükselir; PassReport yeniden koşulmadı (93 dk), kabul edildi.

## Mac değişikliği: Decor ızgarası 28 × 22 (2026-09-27) — Selam için
- Kullanıcı kafe içini küçülttü: iç mekân 56 × 44 stud, hücre 2 → **28 × 22**. Kapı hücre x 12–15 (z 0–1),
  tezgâh x 0–5 / z 17–21, rahat köşe x 21–27 / z 16–21, bar masası x 0–1 / z 4–12 (üçü engel).
- `DEFAULT_LAYOUT`: 2 × table_2 + cushion (puan 3, ekonomi aynı; 4 koltuk = basamak 1). DecorSpec ve CatSceneSpec
  koordinatları buna göre güncellendi; 289/289.
- CafeData onarımı artık `validateLayout = Decor.validate` kullanır (ızgara dışı parçalar depoya).

## Mac değişikliği: oyuncu dekoru, toplu/otomatik satış (2026-09-27) — Selam için
- Kullanıcı: "kafenin içindeki her şeyi oyuncular satın alıp yerleştirsin", "bazı nadirlikleri otomatik sil,
  birden fazla kediyi seçip sat". 292/292 birim test.
- `Decor`: RESERVED yalnızca kapı + tezgâh (rahat köşe ve bar masası kalktı). Altın listeye **sona** 14 süs eklendi
  (puan 0, gelir 0 → ekonomi aynı; simülasyon yalnızca puanlı parçaları alır). Yeni alan `flat` (halı): ayrı
  katman, engel değil, üstüne parça konur.
- `GameActions`: `sellCats` (en fazla 100, son kedi korunur), `setAutoSell`, `moveDecor`; `openBox` otomatik satış
  (Index'teki, mutasyonsuz, seçili nadirlik; Mythic+ asla). `CafeSave.settings.autoSell` + `AUTO_SELL_TIERS`.
  `Validate.listOf` (metatable'sız dizi, üst sınır; temiz eylemde kopyalanır).

## Mac değişikliği: dekor v2 ve Equip Best (2026-09-27) — Selam için
- Kullanıcı: "her şey birkaç karo kaplayabilir, gerçekçi; masalar büyük, müşteriler tam otursun; daha fazla dekor;
  Adopt Me gibi camlar". 294/294.
- `Decor`: ayak izleri büyüdü (table_2 3×2, table_4 4×4, sofa 3×2, armchair 2×2, piano 3×2, fish_tank/fireplace 3×1,
  rug_round 3×3, rug_long 4×3, jukebox 2×1, cat_tree_tall 3×3); yeni alanlar `hang` (duvar yuvası katmanı) ve `tall`;
  `WALL_RESERVED`; 34 yeni süs (puansız). Kayıttaki eski yerleşimler `validate` ile depoya düşebilir (kayıp yok).
- `GameActions.equipBest` (Roster.fit, autoPlace zorunlu). Testler: DecorSpec (duvar katmanı), CatSceneSpec masa yerleri.

## selam/elmas (S5, 2026-09-27, son commit 79b0c21): **ONAY**, main'e birleştirildi
- 303/303 birim. Elmas (tür/Index taşı/seviye/rebirth/eski ağaç iadesi), Pati Ağacı (177 düğüm, komşuluk, tek düğüm
  iadesi kopukluk ve depo kontrolüyle), aksesuarlar (yalnız elmas, giyen kedinin geliri ×(1+Σ≤1.0)), petler, ilk saatler
  ritmi (her 12. kutu Rare+, Şanslı Pati anları), günlük ödül büyüdü, bağlılık paketi. Güvenlik: visitCafe sunucu-yalnız,
  claimServerGift sunucu sayacıyla ve saat başı bir kez, tüm yeni eylemler Validate şemalı.
- Kullanıcı kararı: luck kombosu kalır, yalnızca Cash'in altında küçük `comboText` (büyük efekt yok). Takas sonraki
  güncelleme. Uzun koşu sonucu ayrıca (1 sa Legendary ön ölçüm 4.57; hedef 2.25–3.75, izlenecek).
- Selam'ın soruları: 1) Rare ve altı 0 elmas uygun. 2) Aksesuar tavanı ×2 kalsın. 3) Ritim kutusu arayüzde gösterilir.

## selam/oynama (S5.6, 2026-09-27, son commit ea96a24): **ONAY**, main'e birleştirildi
- 304/304 birim, uzun koşu 313/313. Oturum içi oynama hediyeleri (1–30. dk), 30. dakikada AUTO kalıcı
  (`claims: auto_unlock`), Starter Paws'a özel Scarf Kitten (pass alınınca verilir ve takılır), elmas dengesi (hafta ~400),
  T5 2.5 sa / T6 7 sa, rebirth çarpanı 30. Güvenlik: süre sunucu belleğinden (`joinedAt`), `claimPlaytime` şemalı.
- Mac tarafı: hediye sayacı (HUD sol üst), AUTO kutlaması, pet kartı "Starter Paws exclusive". Görünen ad değişikliği
  (kullanıcı): Pawsocks → Paw, en nadir pet "Phoenix" (kimlikler aynı; CatCatalogSpec adı güncellendi).

## Mac değişikliği: yayın denetimi + brainrot temposu (2026-09-28) — Selam için
- Yayın öncesi sunucu denetimi (roblox-reviewer) bulguları düzeltildi:
  - `GameService` gelir/AUTO döngüsü oyuncu başına pcall; AUTO kutu açılışı ayrı iş parçacığında.
  - Makbuz: `data.receipts` (son 100, `CafeSave.MAX_RECEIPTS`); teslim tekrar çağrılabilir, çift teslim yok.
  - `CafeSave.isUnreadable`: sürümü geçersiz / yükseltmesi eksik kayıt yüklenmez, üstüne yazılmaz (CafeData kick).
  - Oynama süresi: günün alınan basamakları `data.playtime` (yeniden girişle elmas çiftliği yok); AUTO sonrası
    30. dakika büyük hediyesi oturumluk kalır. Kutular dolgunlaştı (3. dk cozy 2, 10. dk cozy 3, 20. dk fancy 2 +
    3 elmas, 30. dk fancy 2).
  - `Passes.offsale`: cafe_themes ve customer_call satılmaz (etkisi yoktu). Uygulanınca bayrak kalkar.
- Kullanıcı: "ekonomiye ayar çek ama hâlâ brainrot oyunu olsun". Orta oyun hızlandı, geç oyun aynı:
  - R1 ayrı fiyat `REBIRTH_FIRST_COST` 1.5e8 (~3.2 sa, önce ~6 sa); R2+ eski eğri `REBIRTH_BASE` 5.5e8 × 30^n.
  - T5 3e7 → 2e7 (~1.7 sa), T6 5e8 → 3e8 (~4.2 sa); T7–T10 değişmedi.
  - EconomySimSpec hedefleri: T5 2, T6 5 sa, R1 3–4 sa, R1'de elmas ~80 (R1 öne geldi).
  - Hızlı ölçüm: `lune run tests/sim/Tempo [oyuncu] [saat]` (4 oyuncu 12 sa ~25 sn).

## Mac değişikliği: nadirlik merdiveni + Café Themes (2026-09-29) — Selam için
- Görünüm merdiveni: Common düz → Uncommon süs → Rare şapka → Epic hayvan kostümü → Legendary temalı dönüşüm →
  Mythic+ 41 kendine özgü yaratık (Blender; `catlooks.py`, `creatures.py`; `AccessoryModels.attachLook`,
  `CatRig.buildCreature`). Katalogdaki `accessory`/`special` alanları ilk kez çiziliyor; kimlikler ve ekonomi aynı.
- Café Themes pass'i satışa döndü: `settings.cafeTheme` (0–10, `CafeSave.THEME_COUNT`), `setCafeTheme` eylemi
  (yalnız pass'le; Validate şemalı), `GameService.displayTier`; yalnızca görsel. GameActions.ACTIONS sonuna eklendi.
- Kafe tabelası Blender levhasında da sahibin adını yazar (`CafeWorld.setSign`). 306/306.
