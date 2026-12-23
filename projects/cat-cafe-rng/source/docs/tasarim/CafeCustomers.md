# S1.2 Tasarım notu — `src/shared/CafeCustomers.luau`

Durum: **ŞARTLI ONAY (E1–E3) → uygulandı** (Selam, 2026-09-25). Dal: `selam/cafe-customers`.
Özgün not korunuyor. Uygulamada değişenler §8'de.
Kaynak: `docs/SELAM.md` S1.2, Mac'in mesajı (seed + oturum başlangıcı + t, `waitingAt`,
bahşiş %15–25, kalp 1–5, altın liste), `DENETIM.md` şart 3 (tek gelir fonksiyonu) ve şart 6
(servis/bahşiş doğrulaması sunucuda).

## 1. Amaç

Kafeye gelen insan olmayan müşterilerin **kim, hangi koltuğa, ne zaman** geldiğini deterministik
olarak hesaplamak. Ayrıca servis doğrulama, memnuniyet, bahşiş, Kafe Yıldızı ve müdavim kalbi için
saf fonksiyonlar sağlamak. Roblox API'si yok. Yürüme ve animasyon Mac'te.

## 2. Temel fikir: koltuk başına bağımsız, sabit uzunluklu ziyaretler

- **Her koltuğun kendi zaman çizelgesi var** (boşluk → ziyaret → boşluk …). Koltuklar birbirini
  beklemez, bu yüzden simülasyon zinciri yok.
- **Ziyaret süresi varışta belli olur ve oyuncunun servisinden bağımsızdır:**
  `giriş 5 + sipariş penceresi 30 + yeme E(20–40) + ödeme 3 + çıkış 5` = **63–83 sn**.
  - Oyuncu erken servis ederse müşteri erken yemeye başlar. Kalan süreyi **oyalanarak**
    (kedilerle vakit geçirerek) doldurur, çıkış zamanı değişmez.
  - Pencere içinde servis olmazsa pencere sonunda **kafe servisi** devreye girer
    (düşük memnuniyet, öfke yok; bkz. soru 1).
  - Böylece koltuk dolulukları, varışlar ve türler **yalnızca tohum + oturum başlangıcı + t**
    ile belirlenir. Oyuncunun eylemi sadece memnuniyeti, bahşişi ve o anki fazı etkiler.
- **Koltuk blokları:** Koltuk zaman çizelgesi 300 sn'lik bloklara bölünür. Bir ziyaret blok
  sınırını aşmaz: sığmıyorsa koltuk blok sonuna kadar boş kalır. Blok başlangıcı her koltuk için
  `hash(tohum, koltuk)` kadar kaydırılır, böylece koltuklar aynı anda boşalmaz. Bir andaki durum
  için sadece o koltuğun o bloğu hesaplanır (en fazla yaklaşık 5 ziyaret).

## 3. Arayüz

```lua
export type SpeciesId = "bunny" | "hedgehog" | "duckling" | "frog" | "bearcub" | "penguin"
	| "cloudspirit" | "mushroomfairy" | "moonowl" | "duchess_velvet"
export type Phase = "enter" | "waiting" | "eating" | "linger" | "pay" | "exit"
export type Seat = { id: string, x: number, z: number }
export type Cafe = {
	seed: number,                 -- CatBehavior.seedFromUserId(ownerUserId)
	sessionStart: number,         -- sahibin kafesinin bu oturumda açıldığı sunucu saati
	seats: { Seat },              -- dekorla yerleştirilen koltuklar (sıra = açılma sırası)
	history: { { t: number, star: number, seatCount: number? } },
	                              -- yıldız/koltuk değişimleri (zaman sıralı, en az oturum başından beri)
	menu: { string }?,            -- açık içecekler (yoksa hepsi)
	catBreeds: { string }?,       -- kafedeki kedi ırkları (favori ırk bonusu için)
}
export type Visit = {
	id: string,                   -- "seatId:blok:n", sunucu servis kaydının anahtarı
	seatId: string,
	species: SpeciesId,
	regularId: string?,           -- isimli müdavimse
	drink: string,                -- sipariş
	arrive: number,               -- giriş başlangıcı
	windowStart: number, windowEnd: number,  -- arrive + 5 … arrive + 35
	eat: number,                  -- yeme süresi E
	payAt: number, leaveAt: number, -- windowEnd + E, payAt + 3; bitiş leaveAt + 5
	interaction: { kind: string, offset: number, duration: number }, -- yeme+oyalanma içinde
}

CafeCustomers.visitAt(cafe, seatId, t): Visit?                  -- koltukta t anında kim var
CafeCustomers.visitsBetween(cafe, tFrom, tTo): { Visit }        -- varışı aralıkta olanlar (sunucu ödeme döngüsü, istemci ön-okuma)
CafeCustomers.waitingAt(cafe, seatId, t): Visit?                -- t sipariş penceresindeyse ziyaret; değilse nil (sunucu servis doğrulaması)
CafeCustomers.phaseAt(visit, t, servedAt: number?): Phase       -- servedAt nil ve pencere geçmişse kafe servisi sayılır
CafeCustomers.interactionAt(visit, t, servedAt: number?): { kind: string, t0: number, t1: number }?
CafeCustomers.satisfaction(visit, servedAt: number?, cafe): number   -- 0.4 … 1.2
CafeCustomers.tip(visit, servedAt: number?, cafe, passiveIncome: number, hearts: number, star: number): number
CafeCustomers.star(input: { satisfactionAvg: number, decorScore: number, collectionCount: number }): number -- 1–10
CafeCustomers.arrivalInterval(star): number     -- 20 → 10 sn
CafeCustomers.maxSeats(star): number            -- 4 → 12
CafeCustomers.heartsFor(points: number): number -- 1–5
CafeCustomers.heartPoints(visit, servedAt, interactionBreed: string?): number -- bu ziyaretin kazandırdığı puan
```

Kimlik listeleri (altın liste testi): `SPECIES`, `REGULARS` (kimlik → tür, `nameKey`,
`favoriteBreed`, `favoriteDrink`), `DRINKS`, `INTERACTIONS`. Görünen adlar yalnızca
`Strings.luau`'da, `customer_<tür>` ve `regular_<kimlik>` anahtarlarıyla. Mevcut `species_*`
anahtarları eski oyundan kaldığı için çakışmasın diye ayrı önek kullanıyorum.

## 4. Kurallar ve sayılar

**Varış hızı.** Nominal aralık `I(yıldız) = 20 − (yıldız − 1) × 10/9` sn (1★ 20, 10★ 10).
Aktif koltuk sayısı `S = min(maxSeats(yıldız), yerleştirilmiş koltuk)`, ortalama ziyaret süresi
`V ≈ 73` sn. Her koltuğun ortalama boşluğu `g = max(5, S × I − V)`; boşluk bu ortalamanın
0.5–1.5 katı arasında rastgele. Koltuk az olduğunda (S × I < V + 5) kafe doyar ve gerçek aralık
I'dan uzun olur. Koltuk yükseltmesi böylece anlam kazanır. Yıldız ve koltuk sayısı `history`'den,
boşluğun **başladığı** andaki değerle okunur; değişiklik yalnız sonrasını etkiler (test).

**İlk müşteri:** Oturumun ilk koltuğunda varış `sessionStart + 20 sn`'de garantili (onboarding).

**Türler ve açılma (öneri):**

| Yıldız | Açılan | Bahşiş çarpanı |
|---|---|---|
| 1★ | bunny, hedgehog | 1.0 / 1.0 |
| 2★ | duckling | 0.9 |
| 3★ | frog | 1.1 |
| 4★ | bearcub | 1.2 |
| 5★ | penguin | 1.3 |
| 6★+ | nadir: cloudspirit, mushroomfairy, moonowl (her varışta toplam %2, 10★'da %8'e çıkar) | 2.0 / 2.0 / 2.5 |
| 8★+ | VIP `duchess_velvet` (tavşan): varış başına %0.5, oturumda en fazla 1 kez | 5.0 |

Tür, açık türler arasından eşit olasılıkla seçilir; nadir ve VIP zarları önce atılır.

**Müdavimler.** Her türde 2–3 isimli müdavim var (6 yaygın tür × 3, nadir türler × 2 = 24). Bir
ziyaretin müdavim olma olasılığı %30; müdavim o türün müdavimleri arasından hash ile seçilir.
Aynı müdavim aynı anda iki koltukta olamaz: çakışırsa düşük sıralı koltuk kazanır, diğer ziyaret
anonim olur (deterministik; koltuk sırası ≤ 12 olduğu için özyineleme sınırlı). Müdavim,
favori içeceği menüdeyse %70 olasılıkla onu sipariş eder.

**Memnuniyet.** Taban `1.0 − 0.5 × (servis gecikmesi / 30)` → 0.5–1.0. Kafe servisinde
(pencerede servis yoksa) **0.4**. Favori içecek siparişi +0.1, favori ırk kafedeyse +0.1.
Tavan 1.2.

**Bahşiş (DENETIM şart 3 + %15–25 hedefi).**
`bahşiş = pasifGelir × tabanSn(yıldız) × türÇarpanı × memnuniyet × (1 + kalp × 0.10)`.
`tabanSn(yıldız) = hedefPay(yıldız) × I(yıldız) / E_ref` ve `hedefPay` 1★'da %18, 10★'da %22
(doğrusal). `E_ref` = "tipik oyun"daki beklenen `türÇarpanı × memnuniyet × kalp` çarpımı
(sabit, kodda hesaplanıp testte doğrulanır). Sonuç 2 ondalığa değil tam sayıya yuvarlanır,
en az 1. Tek gelir fonksiyonu henüz yok (soru 2).

**Kafe Yıldızı.** Puan (0–100):
- `50 × clamp((memnuniyetOrt − 0.4) / 0.8, 0, 1)`
- `+ clamp(dekorPuanı, 0, 35)`
- `+ 15 × clamp(koleksiyon / 150, 0, 1)` (Index'teki farklı kedi sayısı)

Yıldız `= 1 + floor(puan / 11)`, en fazla 10. Memnuniyet ortalamasını (son 50 ziyaret,
başlangıç 0.7) sunucu tutar.

**Kalpler.** Ziyaret başına puan: servis edildi +1 (kafe servisi 0), favori içecek +1, etkileşim
favori ırkla +1. Eşikler: 0 → 1♥, 5 → 2♥, 15 → 3♥, 30 → 4♥, 50 → 5♥. 5♥'e ilk ulaşıldığında
hediye verilir; tek seferlik bayrağı sunucu tutar. Hediye kimliği `REGULARS[id].gift`
(dekor parçası) olur.

**Etkileşimler.** Yeme + oyalanma aralığında 10–15 sn'lik bir etkileşim, deterministik başlangıçla.
Türler: `pet, legRub, lapSleep, toyWand, photo, snack`. Hangi kedinin katılacağını çağıran
belirler: `resolveCat(seat, t) → (catId?, breed?)`, örneğin CatBehavior.at ile 6 stud içindeki en
yakın durağan kedi. Kedi yoksa etkileşim `photo` olur (kafenin fotoğrafı). `legRub` ve `lapSleep`
kedinin masaya gelmesini gerektirir (soru 3).

## 5. Sunucu akışı (Mac için özet)

1. Servis isteği `(seatId)` gelir. `waitingAt(cafe, seatId, now)` bir ziyaret dönerse ve
   `visit.id` daha önce servis edilmemişse `servedAt[visit.id] = now` kaydedilir. Diğer durumlarda
   istek reddedilir. Oran sınırı Net.luau'da.
2. Ödeme döngüsü `visitsBetween` ile `payAt ≤ now` olan ödenmemiş ziyaretleri bulur,
   `tip(...)` hesaplar, kalp puanını ekler, memnuniyet ortalamasını günceller.
3. İstemci `visitAt`, `phaseAt` ve `interactionAt` ile çizer. `servedAt` bilgisi sunucudan
   replikasyonla gelir, bunun dışında ağ trafiği yok.

## 6. Test planı (`tests/CafeCustomersSpec.luau`, `tests/CafeCustomersGolden.luau`)

1. **Altın listeler:** tür, müdavim, içecek ve etkileşim kimlikleri silinmez ve yeniden adlandırılmaz. Her müdavimin `nameKey`'i, her türün ve içeceğin adı `Strings`'te var.
2. **Determinizm:** aynı girdi aynı ziyaretleri verir. `sessionStart` değişince farklı müşteriler gelir. Koltuk listesinin sırası dışındaki alanlar sonucu değiştirmez.
3. **Akış süreleri:** her ziyaret 63–83 sn. Pencere 30 sn, yeme 20–40 sn. Etkileşim 10–15 sn ve yeme + oyalanma içinde. Faz sırası doğru. Erken servis edilince oyalanma = pencere sonu − servis anı.
4. **Koltuk:** aynı koltukta ziyaretler çakışmaz. Ziyaretler koltuk bloğunu aşmaz. Yalnızca aktif koltuklar kullanılır. Koltuk sayısı düşünce süren ziyaret biter, yenisi gelmez.
5. **Varış hızı:** doymamış düzende (ör. 1★ + 4 koltuk, 10★ + 12 koltuk) ortalama aralık `I(yıldız)`'a ±%10 yakın. Doygun düzende daha uzun.
6. **Değişiklik öncesi aynı:** `history`'ye yıldız değişimi eklenince değişiklikten önce başlayan ziyaretler birebir aynı kalır.
7. **Türler:** yıldıza göre yalnızca açık türler gelir. Nadir oranı ±%25 içinde (büyük örnekle). VIP oturumda en fazla 1 kez. Aynı müdavim aynı anda iki koltukta olmaz.
8. **`waitingAt`:** sadece `[windowStart, windowEnd]` içinde ziyaret döner. Önce, sonra ve boş koltukta nil.
9. **Memnuniyet ve bahşiş formülü:** sınır değerleri (anında servis, pencere sonu, kafe servisi, favoriler, tavan 1.2) ve bahşişin en az 1 olması.
10. **Bahşiş payı (simülasyon, 1 saat):** 1★/4 koltuk, 5★/8 koltuk ve 10★/12 koltuk düzenlerinde, "tipik oyun"da (servis gecikmesi 2–15 sn arası uniform, kalp 0–5 karışık) toplam bahşiş pasif gelirin **%15–25**'i. Anında servis + 5♥ senaryosunda da ≤ %25. AFK (hiç servis yok) payı raporlanır (beklenen ~%8–10).
11. **Yıldız ve kalp:** yıldız eşikleri 1–10 arasında monoton. Kalp eşikleri doğru. Kafe servisinde servis puanı yok.
12. **Performans:** 12 koltuk × 1 saat `visitsBetween` < 5 ms.

## 7. Denetçiye sorular

1. **AFK / servis edilmeyen müşteri.** Önerim: pencere sonunda "kafe servisi" devreye girer,
   memnuniyet 0.4 olur ve bahşiş düşük ama sıfır değildir (cozy, ceza yok). AFK'da bahşiş payı
   yaklaşık %8–10 olur. Alternatif: müşteri bahşiş bırakmadan, sessizce ve memnun ayrılır.
   Hangisi?
2. **Tek gelir fonksiyonu.** Kedi oyununda henüz `Income.luau` yok (Inventory.incomeOf eski
   oyundan). Bu modül bahşişi `pasifGelir` girdisinden hesaplıyor. Önerim: S1.2 ile birlikte küçük
   bir `Income.luau` (taban × boy × mutasyon × (1 + bonuslar, tavan +%300)) yazılıp bahşiş ve
   sevme bonusu bunun üzerinden geçsin. Ayrı görev mi, bu dalda mı?
3. **Masaya gelen kedi (legRub, lapSleep).** CatBehavior kedileri bağımsız yürütüyor. Öneri
   (S1.1c): CatBehavior'a zaman pencereli **ziyaretçi POI'leri** (`lap` türü, POI_KINDS'e sona
   ekleme) verilsin. Koltuk dolu olduğu süre (varış + 5 … ödeme) CafeCustomers'tan deterministik
   bilindiği için kedi o pencerede masaya yürüyüp `poi/lap` yapar. O zamana kadar bu iki
   etkileşim sadece "yakındaki kedi" ile oynatılır, yakında kedi yoksa `photo` olur. Uygun mu?
4. **Menü.** İçecekler bir yükseltmeyle mi açılsın (`cafe.menu`), yoksa baştan hepsi mi açık?
   İlk liste: `latte, matcha, cocoa, berry_tea, honey_milk, caramel`.
5. **Yıldız formülündeki ağırlıklar** (memnuniyet 50, dekor 35, koleksiyon 15) ve **açılma
   tablosu** uygun mu?

## 8. Denetim (E1–E3) sonrası uygulamada değişenler

- **E1:** VIP oturum başında `hash(tohum, oturum)` ile planlanır: %50 olasılık, gecikme 5–60 dk
  (uniform, trigonometri ya da log yok), koltuk ilk 4 koltuktan. Yer, o koltuk bloğunun başında
  8★+ ise ayrılır. VIP, geliş anında yıldız 8'in altındaysa gelmez ve koltuk o süre boş kalır.
  Test: 1000 oturumda her oturumda en fazla 1 VIP (468/1000 oturumda geldi). 7★'da hiç gelmiyor.
- **E2:** `CafeCustomers.menu(yıldız)`: 1★ latte + cocoa, 3★ matcha, 5★ berry_tea,
  7★ honey_milk, 9★ caramel. Favori içeceği kapalı olan müdavim açık bir içecek ister ve favori
  bonusunu almaz.
- **E3 (kural değişikliği, onayınıza sunuyorum):** "düşük sıralı koltuk kazanır" yerine **"önce
  gelen kazanır"** (eşitlikte düşük sıralı koltuk). Karşılaştırma zamanca çakışan (±83 sn)
  ziyaretlerin **ham adaylarıyla** yapılır. Sonuç: özyineleme yok (derinlik 1, test ediliyor).
  Ayrıca bir ziyaretin müdavimliği yalnızca kendinden önce gelenlere bağlı kalıyor.
  "Düşük koltuk kazanır" kuralında, değişiklikten hemen önce gelen bir ziyaretin müdavimliği,
  değişiklikten sonra alt koltuğa gelen bir ziyaretle bozulabiliyordu. Bu da "değişiklik öncesi
  birebir aynı" şartını çiğniyordu.
- **Koltuk bloğu 300 → 600 sn.** Blok sonuna sığmayan son ziyaretin yeme süresi kısaltılarak
  (en az 20 sn) sığdırılır. Boş kalan koltuk süresi yaklaşık %12'den yaklaşık %5'e indi.
  `BLOCK_EFFICIENCY = 0.95` ile telafi edildi. Varış aralığı 1★'da 20.85 sn, 5★'da 16.17 sn,
  10★'da 10.20 sn (hedefler 20 / 15.6 / 10, ±%10 içinde).
- **Bahşiş kalibrasyonu:** hedef pay 1★ %17.5 → 10★ %18.5, `TYPICAL_FACTOR = 0.93`.
  1 saatlik simülasyon sonuçları:

  | Düzen | Tipik | En iyi | AFK |
  |---|---|---|---|
  | 1★ / 4 koltuk | %16.7 | %21.0 | %7.4 |
  | 5★ / 8 koltuk | %17.6 | %22.2 | %7.7 |
  | 10★ / 12 koltuk | %18.3 | %23.3 | %8.1 |

- **Kapanan koltuk:** koltuk sayısı düşünce, boşluğu önceden çekilmiş olsa bile o koltuğa yeni
  müşteri gelmez (varışta da kontrol).
- `tip()` artık yıldızı parametre olarak almıyor. Varıştaki yıldız `visit.star`'da tutuluyor.
- Performans: 12 koltuk × 1 saat yaklaşık 3 ms (Lune).
