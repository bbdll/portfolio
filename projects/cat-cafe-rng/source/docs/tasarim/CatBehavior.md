# S1.1 Tasarım notu — `src/shared/CatBehavior.luau`

Durum: **ŞARTLI ONAY (D1–D8) → uygulandı** (Selam, 2026-09-25). Dal: `selam/cat-behavior`.
Aşağıdaki özgün not korunuyor. Uygulamada D1–D8 ile değişenler §8'de. Açık sorular: `SORULAR.md`.
Kaynak: `docs/SELAM.md` S1.1 bütçesi ve `docs/DENETIM.md` şart 9 ("goofy değil"). `ARASTIRMA.md`'de
davranış süreleri için ayrı bölüm yok; sayılar SELAM.md'deki bütçeden.

## 1. Amaç

Kafedeki her kedinin `t` anında ne yaptığını **deterministik** hesaplayan saf fonksiyon.
Sunucu ve tüm istemciler aynı girdiyle aynı sonucu bulur; ağ trafiği yok. Roblox API'si yok.

## 2. Arayüz

```lua
export type PoiKind = "cushion" | "bowl" | "window" | "yarn" | "box"
export type State = "sleep" | "loaf" | "sit" | "walk" | "groomFace" | "groomFlank" | "stretch" | "poi"

export type Poi = { id: string, kind: PoiKind, x: number, z: number, capacity: number }
export type Bounds = { minX: number, maxX: number, minZ: number, maxZ: number }
export type Cafe = {
	seed: number,          -- kafe tohumu (tam sayı; ör. plot no + sahip UserId hash'i)
	catIds: { string },    -- kafedeki kedi örnek kimlikleri (sıra önemsiz, içeride sıralanır)
	pois: { Poi },
	bounds: Bounds,        -- kedilerin dolaşabileceği dikdörtgen (duvar payı çağıran tarafta)
}
export type Segment = {
	state: State,
	poiId: string?, poiKind: PoiKind?,   -- sadece state == "poi" iken
	fromX: number, fromZ: number,        -- durağan durumlarda from == to
	toX: number, toZ: number,
	t0: number, t1: number,              -- segmentin başlangıç/bitişi (sn, mutlak sunucu saati)
}

CatBehavior.at(cafe: Cafe, t: number): { [string]: Segment }            -- kedi kimliği → o anki segment
CatBehavior.segments(cafe: Cafe, tFrom: number, tTo: number): { [string]: { Segment } }
                                                                        -- aralıktaki tüm segmentler (animatör ön-okuma + testler)
CatBehavior.position(segment: Segment, t: number): (number, number)    -- x, z (walk'ta doğrusal ara değer)

-- Ayarlanabilir sabitler (veri, kod değil):
CatBehavior.BLOCK_SECONDS = 600
CatBehavior.MAX_WALK_FRACTION = 0.30
CatBehavior.WALK_SPEED = 4          -- stud/sn, nominal; gerçek hız = mesafe / (t1 - t0)
CatBehavior.BUDGET = { ... }        -- §3 tablosu
```

POI türü → davranış: `cushion` uyuma, `bowl` yeme, `window` dışarı bakma, `yarn` oynama, `box` kutuya
girme. `poiKind` segmentte döner; animasyonu Mac seçer.

## 3. Zaman bütçesi ve seçim ağırlıkları

| Durum | Hedef pay | Süre (sn) | Ort. | Not |
|---|---|---|---|---|
| sleep | %22 | 40–120 | 80 | uyanınca %70 olasılıkla `stretch` |
| loaf | %22 | 15–45 | 30 | |
| sit | %18 | 8–20 | 14 | "oturma + bakınma" |
| walk | %14 | 3–8 | 5.5 | her yürüyüş bir hedefe (POI, boş nokta veya blok çapası) varır |
| groomFace / groomFlank | %10 | 6–12 | 9 | 50/50 |
| poi | %10 | 10–20 | 15 | önce POI'ye yürüme; bitince zorunlu uzaklaşma yürüyüşü |
| stretch | %4 | 2–4 | 3 | uyku sonrası + tek başına |

Karar noktasında bir sonraki etkinlik ağırlıklı seçilir. Ağırlık = hedef pay ÷ ortalama süre, ardından
otomatik gelen kısımlar (uyku sonrası stretch, POI sonrası yürüyüş, blok sonu yürüyüşü) düşülür.
Ağırlıklar modül yüklenirken `BUDGET` tablosundan **hesaplanır**; ayar yalnızca tabloyla yapılır.
Yaklaşık değerler: sleep 0.044, loaf 0.117, sit 0.206, groom 0.178, stretch 0.182, poiVisit 0.107,
wander 0.167. Dağılım testi (±%3) bu ağırlıkları doğrular.

## 4. Algoritma

**Bloklar.** Zaman `BLOCK_SECONDS` = 600 sn'lik bloklara bölünür (`b = floor(t / 600)`). Her blok
tek başına simüle edilir; t ≈ 1.8e9 için bile hiçbir zaman başa dönülmez. Maliyet: 24 kedide blok
başına yaklaşık 1000 olay. Son 2 blok önbellekte tutulur (anahtar: tohum + kedi listesi + POI'ler).

**Blok sınırı çapası (süreklilik).** Her kedi ve her blok sınırı `B` için yalnızca
`hash(seed, catId, B)`'den türeyen bir **çapa** vardır: boş bir zemin noktası, durağan bir durum
(sleep/loaf/sit, bütçe oranında) ve sınırı kapsayan süre (`B` öncesi ≥ 20 sn, `B` sonrası süre).
- Blok `b` her kediyi kendi başlangıç çapasında başlatır. Kedinin ilk serbest anı `B + sonrası`dır.
- Blok `b`'nin sonunda kedi, çapa durumunun nominal başlangıcına kadar `B+1` çapasına yürür.
  Sığmayan etkinlik kısaltılır (en az 2 sn); o da sığmıyorsa doğrudan çapaya yürünür.
- Çapa yalnızca hash'ten geldiği için iki blok birbirini beklemeden aynı noktada buluşur. Sınırda
  konum ve durum kesintisizdir. Sınırı kapsayan segmentin `t0` değeri önceki bloğun simülasyonundan
  gelir, bu yüzden `at()` gerekirse önceki bloğu da hesaplar (önbellekli).

**Olay sırası.** Kediler kimliğe göre sıralanır. Olaylar (zaman, kedi sırası) önceliğiyle işlenir,
böylece çakışma çözümü deterministik olur.

**Yürüme tavanı.** `maxWalkers = max(1, floor(0.30 × N))`. Yürüyüşe başlamak isteyen kedi, o an
yürüyen sayısı tavandaysa yerinde `sit` yapar (en erken biten yürüyüşe kadar, en az 1 sn) ve
yeniden dener. Blok sonu yürüyüşü de tavana tabidir. Çapa 20 sn önceden planlandığından bekleme
payı var. Pay yine de yetmezse (küçük N'de nadir) yürüyüş tavanı aşarak başlar ve iç sayaca
yazılır; testler bu sayacın 0 kaldığını kontrol eder.

**POI kapasitesi.** Bir kedi POI'yi yürüyüşe başladığı anda, etkinliğin bitişine kadar rezerve eder.
Rezervasyon sayısı `capacity` değerine ulaşmışsa o POI seçilmez; başka POI denenir, o da yoksa
`wander` yapılır. POI bitince kedi hemen uzaklaşır, iki kedi aynı minderde üst üste binmez.
Çapalar POI olmayan zemin noktaları olduğu için rezervasyon blok sınırını aşmaz.

**Hedef nokta.** `wander` için önce süre `d ∈ [3, 8]` seçilir, sonra yaklaşık `WALK_SPEED × d`
uzaklıkta, sınırlar içinde bir nokta aranır. En fazla 4 deneme yapılır ve diğer kedilerin
durak/hedef noktalarına ≥ 2 stud uzaklık tercih edilir. Yürüyüş süresi
`clamp(mesafe / WALK_SPEED, 3, 8)` olur.

**Platformlar arası determinizm.** Trigonometri yok: yön, iki uniform değerden normalize edilen
vektörle bulunur (yalnızca `sqrt`, IEEE'de kesin). Rastgelelik `bit32` tabanlı 32-bit hash ve
xorshift ile üretilir (CatLook.hash ile aynı FNV-1a). Süreler 0.05 sn'ye yuvarlanır.

## 5. Kapsam dışı (Mac tarafı)

Animasyon, yürüyüş hızına göre adım ayarı ("patiler kaymaz"), 0.4–0.8 sn poz geçişleri,
yürürken başın sabit kalması. Modül yalnızca "ne, nerede, ne zaman" bilgisini verir.

## 6. Test planı (`tests/CatBehaviorSpec.luau`)

1. **Determinizm:** aynı girdiyle iki çağrı alan alan aynı sonucu verir. `catIds` sırası karıştırılsa da sonuç değişmez. Önbellek temizlenip yeniden hesaplanınca da aynıdır.
2. **Dağılım:** 24 kedi, 5 POI, 6 saatlik simülasyonda her durumun zaman payı hedefe **±%3** (mutlak) yakın. groomFace+groomFlank birlikte ölçülür, poi tüm türlerin toplamı.
3. **Süre aralıkları:** her segment kendi süre aralığında. Yalnız blok sonu kısaltmaları ≥ 2 sn olarak ayrıca doğrulanır.
4. **Uyku sonrası stretch:** uyku bitişlerinin %70 ± %5'i doğrudan stretch ile devam eder.
5. **POI kapasitesi:** 1 saatlik simülasyonda (24 kedi, kapasite 1 ve 2 olan POI'ler) hiçbir anda POI'de kapasiteden fazla kedi yok. Kontrol her segment sınırında yapılır.
6. **Yürüme tavanı:** 24 kedide 1 saat boyunca, her segment sınırında yürüyen sayısı ≤ 7. Tavan aşma sayacı 0. N = 1…30 için 1'er saatlik simülasyonda da sayaç 0.
7. **Süreklilik:** her kedinin ardışık segmentleri boşluksuz (`t1 == sonraki t0`) ve konumu kesintisiz (`to == sonraki from`). Blok sınırları dahil.
8. **Büyük t:** `t = 1.8e9` civarında süreklilik ve determinizm korunur, NaN ya da sonsuz değer çıkmaz. Hesap süresi blok başına makul kalır (simülasyon başa dönmez).
9. **Sınırlar:** tüm konumlar `bounds` içinde.
10. **Kenar durumları:** 0 kedi → boş tablo. POI yok → poi payı diğer durumlara dağılır ve hata olmaz. Kapasitesi 0 olan POI hiç seçilmez.

## 7. Denetçiye sorular

1. **Kedi listesi değişince** (kedi alma, satma, birleştirme) bütün çizelge değişir ve kediler
   "zıplar". Önerim: sunucu listeyi değiştirdiği anda istemci 0.5 sn solma ya da blend ile geçer.
   Alternatif: blok başında liste değişikliğini uygulamak (en fazla 10 dk gecikme) ya da yeni kediyi
   kapıdan yürüterek sokmak. Hangisi?
2. **Anlık hız:** yürüyüş süresi 3–8 sn arasında sınırlı olduğu için uzak POI'lerde hız
   8 stud/sn'ye çıkabilir. Uygun mu, yoksa hedef seçimi mesafeyle mi sınırlansın (en fazla 8 × 4 = 32 stud)?
3. `sit` tavan beklemesi için de kullanılıyor. Ayrı bir `idle` durumu gerekir mi?

## 8. Denetim (D1–D8) sonrası uygulamada değişenler

- **D1:** `WALK_SPEED = 1.5` sabit (test: hız ±%15). Yol ≤ 12 studluk bacaklara bölünür, bacak ≤ 8 sn.
  Uzak hedefe ardışık walk segmentleri, aralarında 0 sn.
- **D2:** Girdi `cafe.history = { { t, catIds } }` (yoksa `catIds` baştan beri geçerli sayılır).
  Önceki blokta değişiklik yoksa blok çapalardan başlar; varsa önceki bloğun gerçek bitişinden devam eder.
  Art arda değişikliklerde zincir, değişikliksiz son bloğa kadar gider. `history` en az o bloğun
  başından beri geçerli olan son girdiyi içermeli. Yeni kedi `cafe.entrance`'tan `walk` ile girer.
  Çıkan kedi süren segmenti kesilip `leave` ile kapıya yürür ve kaybolur. Değişiklik anından önce
  biten segmentler birebir aynı kalır (test).
- **D3:** `cafe.obstacles` (0.8 payla). Hedefler engel dışında. Engele takılan yollar, engel
  köşelerinden kurulan görünürlük grafiğinde Dijkstra ile çözülür. `Poi.approachX/Z` destekleniyor;
  yaklaşma noktası engel içindeyse hata verilir.
- **D4:** `POI_KINDS` listesi doğrulanır (bilinmeyen türde hata). POI segmentinde `y` döner.
- **D5:** Çapa, sıradaki kedilerin çapalarına, POI'lere ve yaklaşma noktalarına ≥ 2 stud uzakta ve
  engel dışında (k = 0, 1, … hash denemesi).
- **D6:** `CatBehavior.seedFromUserId(userId)`.
- **D7:** 24 kedi, bağlam hazırken blok başına Lune'da yaklaşık 8–16 ms.
- **D8:** Ayrı `idle` yok, bekleme `sit` (`cut = true`).
- **Ek:** Zaman bütçesi seçim ağırlıkları ve simülasyon genelinde bir geri beslemeyle tutturulur.
  Blok sonuna doğru dolaşma çapaya yönelir. Çapaya dönmeyi bekleyen kedinin yürüme hakkında
  önceliği var. Üst üste iki stretch yok.

## 9. S1.1c — zaman pencereli POI'ler (müşteri masası, "lap")

Denetim (S1.2 cevabı 3) doğrultusunda:
- `cafe.timedPois = { { poi, t0, t1 } }`, `POI_KINDS`'in sonuna `lap` eklendi (altın liste).
- Zaman pencereli POI, kedinin varışı `[t0, t1]` içindeyse ve en az 10 sn sığıyorsa aday olur.
  POI süresi `t1`'i aşmaz, yani müşteri kalkmadan biter. Seçilme ağırlığı ×3
  (`TIMED_POI_WEIGHT`).
- Zaman pencereli POI'ler bağlam anahtarına girmez. Her blok, **kendisiyle çakışan** listenin
  imzasıyla önbelleğe alınır. Bu yüzden fazladan (uzak zamanlı) POI veren istemciler aynı sonucu
  bulur (test). Çağıran en az [t − 1 sa, t + 10 dk] aralığını vermeli, çünkü liste değişikliği
  zincirleri önceki blokları yeniden hesaplayabilir.
- Yaklaşma noktası engel içinde ya da alan dışında olan zaman pencereli POI hata vermez, atlanır
  (`CatBehavior.skippedTimedPois`). Statik POI'lerde hata vermeye devam ediyor.
- `CafeCustomers.lapPois(cafe, tFrom, tTo)`: müşterinin oturduğu süre (pencere başı → ödeme)
  boyunca koltukta kapasitesi 1 olan lap POI'si. `Seat.catX/catZ` kedinin yaklaşma noktası
  (yoksa koltuk x/z).
- Test (12 kedi, 8 koltuk, 8★, 1 sa): 292 müşteri penceresinin %47'sine kedi geldi (155 ziyaret).
  Pencere ve kapasite hiç aşılmadı, engel kesilmedi.
