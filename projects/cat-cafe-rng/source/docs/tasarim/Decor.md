# S2.2 Tasarım notu — `src/shared/Decor.luau` (kafe dekoru = yükseltme)

Durum: **ONAY bekliyor** (Selam, 2026-09-26). Dal: `selam/decor`.
Kaynak: docs/SELAM.md S2.2. Dekor, kafeye yerleştirilen ve Cash ile satın alınan parçalardır. Dört
şeyi besler: CatBehavior POI'leri ve engelleri, CafeCustomers koltukları, Kafe Yıldızı dekor puanı
(0–35) ve gelir dekor bonusu (Income, ≤ +%60).

## 1. İlkeler

- **Saf modül**, require yok. Çıktılar diğer modüllerin girdi biçiminde düz tablolar; çağıran aktarır.
- **Kimlikler sabit** (altın liste). Bilinmeyen parça kimliği yerleşimde tutulur ama etkisizdir
  (CafeSave ile aynı ilke).
- **Deterministik:** trigonometri yok. Yön 0–3 (90° adım), ızgara tam sayı.
- **Yerleşim kaydı** CafeSave'deki biçim: `cafe.layout = { { item, x, z, rot } }`.

## 2. Izgara

- Kafe zemini `bounds = 48 × 40` stud (CatBehaviorSpec ile aynı), hücre 2 × 2 stud → **24 × 20
  hücre**. Hücre (cx, cz) merkezi = (2cx + 1, 2cz + 1).
- **Kapı hücresi** (12, 0), girişe denk (24, 0.5). Kapı önündeki 3 × 2 hücre (x 11–13, z 0–1)
  **ayrılmış**, parça konamaz.
- **Tezgâh** sabittir (x 0–5, z 16–19, ayrılmış). `counter_upgrade` yerleştirilmez, tezgâhın
  seviyesidir (bkz. §3).
- Parça ayak izi `w × d` hücre. rot 1 ve 3'te w ile d yer değiştirir. Konum = sol-alt hücre.
- **Önü (yaklaşma hücresi):** rot 0 → −z yönü, 1 → +x, 2 → +z, 3 → −x. Koltuk ve POI için ayak
  izinin ön kenarının ortasındaki komşu hücre. Boş ve kapıdan ulaşılabilir olmalı.

## 3. Katalog (altın liste, 15 parça)

| id | ayak izi | POI (tür × kapasite, y) | koltuk | puan | gelir | fiyat | kilit | en çok |
|---|---|---|---|---|---|---|---|---|
| cushion | 1×1 | cushion ×1, y 0 | – | 1 | +%1 | 60 | – | 6 |
| food_bowl | 1×1 | bowl ×1 | – | 1 | +%1 | 150 | – | 4 |
| table_2 | 2×1 | – | 2 | 1 | +%1 | 400 | – | 4 |
| cardboard_box | 1×1 | box ×1 | – | 1 | +%1 | 1.2K | – | 4 |
| yarn_basket | 1×1 | yarn ×2 | – | 2 | +%2 | 5K | ★2 | 3 |
| scratch_post | 1×1 | scratcher ×1 | – | 2 | +%2 | 20K | ★2 | 3 |
| table_4 | 2×2 | – | 4 | 2 | +%2 | 60K | ★3 | 4 |
| cat_bed | 2×1 | cushion ×2, y 0.3 | – | 2 | +%2 | 150K | ★3 | 3 |
| water_fountain | 1×1 | bowl ×2 | – | 2 | +%2 | 400K | ★4 | 2 |
| window_perch | 2×1 | window ×2, y 3 (duvar dibi) | – | 3 | +%3 | 1.2M | ★5 | 2 |
| cat_tree_small | 2×2 | tree ×2 (y 2, 4) | – | 3 | +%3 | 4M | ★5 | 2 |
| heater | 1×1 | heater ×2 | – | 3 | +%3 | 12M | ★6 | 2 |
| jukebox | 1×1 | – | – | 4 | +%4 | 40M | R1 | 1 |
| cat_tree_tall | 2×2 | tree ×4 (y 2, 4, 6, 8) | – | 5 | +%5 | 150M | ★7 | 2 |
| counter_upgrade | (tezgâh) | – | – | 3 / seviye | +%3 / seviye | 2M / 30M / 400M | ★4 / ★6 / R1 | 3 seviye |

- **Toplam puan:** en çok adetlerle 6·1 + 4·1 + 4·1 + 4·1 + 3·2 + 3·2 + 4·2 + 3·2 + 2·2 + 2·3 +
  2·3 + 2·3 + 4 + 2·5 + 9 = 91. Gerçek dekor puanı `min(35, Σ)`. Gelir bonusu `min(0.60, Σ)`,
  toplam %91. **Tavanlar:** oyuncunun her şeyi alması gerekmez. Puan tavanına ~35 puanla, gelir
  tavanına ~60 puanla varılır; oyuncunun seçim alanı olur.
- **Koltuk tavanı:** table_2 × 4 + table_4 × 4 = 24 koltuk. Ama CafeCustomers.maxSeats(★) ≤ 12;
  fazla koltuk yıldız artınca kullanılır (etkisiz ama zararsız).
- **Açılan kedi davranışı:** POI türü CatBehavior.POI_KINDS'tan. window, tree ve heater yalnızca
  dekorla açılır; varsayılan kafede bu davranışlar olmaz.

## 4. API

```lua
Decor.ITEMS, Decor.GRID, Decor.DOOR, Decor.RESERVED
Decor.item(id) → Item?
Decor.canBuy(itemId, layout, star, rebirths, counterLevel) → (boolean, reason?)
    -- reason: "locked_star" | "locked_rebirth" | "max_count" | "unknown"
Decor.place(layout, itemId, cell, rot) → (layout?, reason?)
    -- reason: "bounds" | "overlap" | "reserved" | "blocks_path" | "front_blocked" | "unknown"
Decor.remove(layout, index) → (layout?, reason?)   -- kaldırınca yol kapanmaz; yine de kontrol
Decor.validate(layout) → (layout, fixes)            -- CafeSave Rules.validateLayout
Decor.toCafe(layout, counterLevel) → {
    pois: { CatBehavior.Poi }, obstacles: { CatBehavior.Rect },
    seats: { CafeCustomers.Seat }, decorScore: number, incomeBonus: number,
}
Decor.DEFAULT_LAYOUT   -- başlangıç kafesi
```

- **Yol kontrolü:** kapı hücresinden BFS (4 komşu). Engel = tüm ayak izleri + ayrılmış tezgâh.
  Her koltuğun ve POI'nin ön hücresi ulaşılabilir olmalı. Çapraz sıkışma yok (4 komşu yeterli).
  Maliyet: 480 hücre, O(n) BFS, her yerleştirmede bir kez.
- **validate:** sırayla yerleştirir. Geçersiz (sınır, çakışma, yol) ya da tavan üstü parça atılmaz;
  `stored` listesine alınır ve `fixes`'e yazılır. Oyuncu ona depo panelinden ulaşır (soru 1).
- **toCafe:**
  - POI kimliği `"<index>:<item>:<k>"`, sabit sırayla.
  - Engeller dünya koordinatında Rect. Minder, kutu ve kedi yatağı alçaktır; kediler üstüne çıkar
    ama müşteriler etrafından geçer, bu yüzden hepsi engel.
  - Koltuk `x, z` = masa kenarı, `catX/catZ` = ön hücrenin merkezi.
  - Masa koltuk sırası yerleşim sırasıdır (CafeCustomers ilk koltuk = 1. masanın 1. koltuğu).

## 5. Başlangıç kafesi (bedava)

`table_2` (5, 5, rot 0), `cushion` (15, 8), `food_bowl` (17, 8). 2 koltuk, 2 POI, puan 3, gelir
+%3. İlk müşteri 20. sn'de 1. koltuğa oturur (CafeCustomers.FIRST_ARRIVAL).

## 6. Rebirth ve kayıt

- **Öneri:** dekor rebirth'te **korunur**. Kafe oyuncunun "evi"; her rebirth'te yeniden kurmak
  cezalandırıcı olur. Fiyat merdiveni bu yüzden rebirth'ten bağımsız, tek seferlik bir Cash
  harcaması (gelir tavanı +%60 zaten sınırlı).
- Kayıt: `cafe.layout` (yerleşik) + **yeni alan** `cafe.stored: { string }` (depodaki parçalar)
  + `cafe.counterLevel: number`. CafeSave'e sona ekleme gerekir (soru 2).

## 7. Simülasyon

- PlayerModel dekor alır: `canBuy` olan ve fiyatı ≤ 60 sn'lik gelir olan en ucuz parçayı alır
  (kutu bütçesiyle yarışır). Yerleşimi basit bir sıralı doldurucu yapar.
- Dekor bonusu gelire, dekor puanı yıldıza girer (yıldız → koltuk tavanı ve bahşiş).
- **Hedefler (öneri):** 10. dk'da puan ≥ 5; 1. saatte puan ~15 ve gelir +%15–20; R1 civarında
  puan 35 ve gelir +%45–60. 26. saatte +%60 tavanı.
- **Raporlanacaklar:** zaman içinde dekor puanı, gelir bonusu, yıldız, 1. saat ve R1 zamanına
  etki. Mevcut hedefler (1. saat ~1000–1150 kutu, ~2 Legendary, R1 6–8 sa) ±%25 içinde kalmalı.
  Kaymalar olursa fiyatlar ayarlanır.

## 8. Test planı

1. **Altın liste:** 15 kimlik sırasıyla. Her parçanın POI türü CatBehavior.POI_KINDS'ta (spec
   iki modülü birlikte require eder).
2. **place:** sınır, çakışma, ayrılmış alan, ön hücre dolu, yolu kapatan parça reddedilir. Rot 1
   ve 3'te ayak izi döner.
3. **Yol:** kapıdan her koltuğa ve POI'ye BFS; "duvar ören" yerleşim reddedilir.
4. **validate:** bozuk ya da çakışan yerleşim → `stored`, fixes. Temiz yerleşim idempotent.
5. **toCafe:**
   - Varsayılan kafe: 2 koltuk, 2 POI, puan 3.
   - Çıktı CatBehavior.simulate ve CafeCustomers'a hatasız girer (entegrasyon testi).
   - Puan ≤ 35, gelir ≤ 0.60 tavanları her durumda korunur (rastgele 200 yerleşim).
6. **canBuy:** yıldız ve rebirth kilitleri, en çok adet, counter seviyeleri.
7. **Simülasyon** (normal koşuda kısa, uzun koşuda 26 sa): §7 hedefleri.

## 9. Denetçiye sorular

1. **Kaldırılan ya da geçersiz parçalar** `cafe.stored` deposuna gitsin mi, yoksa kaldırma %50
   iadeyle satış mı olsun? Önerim: depo (silinmez, kimlik ilkesi).
2. CafeSave'e `cafe.stored` ve `cafe.counterLevel` alanları eklensin mi (sona ekleme)?
3. **Dekor rebirth'te korunsun mu?** Önerim: evet.
4. **Izgara boyutu 24 × 20 ve sabit tezgâh/kapı yerleri** haritayla uyumlu mu? Mac'in Studio
   haritasındaki kafe iç ölçülerini bekliyorum; farklıysa `Decor.GRID` tek yerde değişir.
