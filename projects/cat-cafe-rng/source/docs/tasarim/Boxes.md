# S1.5 Tasarım notu — `src/shared/Boxes.luau` + oyuncu simülasyonu

Durum: **ŞARTLI ONAY (H1–H3) → uygulandı** (Selam, 2026-09-25). Dal: `selam/boxes`.
Özgün not korunuyor. Uygulamada değişenler ve simülasyon sonuçları §7'de.
Kaynak: DENETIM S1.4 notu G2 ve şart 2 ile 4, ARASTIRMA Bölüm 2 (RNG, hedef ilerleme, ekonomi).

## 1. Amaç

Kutu açmanın tüm kuralları tek saf modülde: kutu türleri, fiyatlar, etkin luck ve ×25 tavanı,
pity, Star Treat, her 10. kutunun Lucky olması, mutasyon zarı ve Unique talep kancası. Sunucu ve
simülasyon **aynı** fonksiyonu çağırır. Gösterilen oran, gerçek oranla aynı fonksiyondan gelir
(şart 2). Roblox API'si ve require yok: basamaklar, kedi listesi ve zar çağırandan gelir
(sunucuda CatCatalog.TIERS/ofTier ve Random:NextNumber).

## 2. Kurallar

**Kutular (kimlikler altın listede):**

| Kimlik | Luck | Fiyat | Star Treat | Not |
|---|---|---|---|---|
| basic | ×1 | P | 1 | |
| cozy | ×1.5 | 8P | 2 | |
| fancy | ×2.5 | 64P | 4 | |
| royal | ×4 | 512P | 8 | |
| cosmic | ×7 | 4096P | 16 | rebirth ≥ 1 |
| wish | ×10 | — | 0 | Star Treat ile alınır, satılmaz |

`P = BASIC_PRICE` (sabit, §4'te kalibre edilecek).

**Etkin luck:**
```
luck = kutu × (1 + min(yetenek, 1.0)) × (1 + min(mama, 2.0)) × (1 + min(etkinlik, 2.0)) × (1 + min(rebirth, 0.5))
Her 10. kutu Lucky: luck × 2
Sonuç en fazla ×25
```
Luck yalnızca Rare ve üstünün N'sini böler (`Odds.rollTier`, `luckFrom = 3`).

**Unique:** luck'tan etkilenmez. Önce ayrı bir zarla sabit olasılıkla denenir. Tutarsa sonuç
`{ tier = "Unique", needsClaim = true }` olur. Sunucu küresel store'dan talep eder; talep
başarısızsa aynı açılış Unique hariç yeniden çekilir (`Boxes.rerollWithoutUnique`).
**Dikkat:** ARASTIRMA 1/5 000 000 000 diyor, CatCatalog.TIERS'te `oneIn = 1e9` yazıyor (soru 1).

**Pity** (oyuncu başına sayaçlar; Legendary+ gelirse her iki sayaç sıfırlanır, Epic gelirse Epic
sayacı sıfırlanır):
- Epic: 110. kutudan sonra Epic+ olasılığı doğrusal artar, 150. kutuda garanti.
- Legendary: 1100 → 1500 aynı şekilde.
- Soft bölgede n. kutuda Epic+ olasılığı `p + (1 − p) × (n − soft) / (hard − soft)`.
  Pity tetiklenirse sonuç "en az o basamak" olur; normal zar daha yüksek çıktıysa o kalır.
- `Boxes.chances(box, state)` o anki sayaçlarla **pity dahil** gerçek olasılıkları verir.

**Star Treat:** Mythic+ için pity yok. Kutu başına tablodaki puan kazanılır; 1000 puan = 1 Wish
Box (×10 luck, diğer çarpanlar ve ×25 tavanı geçerli).

**Mutasyon zarı** (sıralı, en nadirden): galaxy 1/2000, rainbow 1/200, golden 1/20. Kaynak
çarpanı en fazla ×3 (ör. 1/20 → 1/6.67). Kimlikler `Income.MUTATIONS` ile aynı.

**Hız:** cezbetme 4 sn ve 1 kutu yeri; en iyi durumda 1.5 sn ve 3 yer. Tavan yaklaşık 2 kutu/sn.
`Boxes.lureTime(speedSkill)` ve `Boxes.spots(level)`.

## 3. Arayüz

```lua
export type BoxState = { opened: number, sinceEpic: number, sinceLegendary: number, starTreats: number }
export type LuckInput = { skill: number?, food: number?, event: number?, rebirth: number? }

Boxes.BOXES                                           -- altın liste (§2)
Boxes.price(boxId): number
Boxes.effectiveLuck(boxId, luckInput, state): number  -- Lucky ve ×25 dahil
Boxes.chances(boxId, luckInput, state, tiers): { [tierId]: number } -- pity dahil, toplam 1 (arayüz "i" tablosu)
Boxes.open(boxId, luckInput, state, tiers, random): (result, newState)
	-- result = { tier, mutation, needsClaim: boolean }; state kopyalanır, yerinde değişmez
Boxes.rerollWithoutUnique(...)
Boxes.rollMutation(random, sourceMultiplier): string
Boxes.lureTime(speedLevel), Boxes.spots(level)
```

Kedi seçimi (basamak içinde eşit) ve boy zarı çağıranda kalır: CatCatalog.ofTier + CatSize.roll.

## 4. Oyuncu simülasyonu ve ilerleme hedefleri (G2)

`tests/EconomySimSpec.luau` şu oyuncu modelini çalıştırır:
- Başlangıç: ücretsiz ilk kutudan garantili Uncommon. Gelir `Income.passive` ile hesaplanır.
- Kutu: her cezbetme süresinde (4 sn), parası yetiyorsa **gelirine göre en iyi** kutuyu açar.
  Bunun için fiyat, 60 sn'lik gelirden az olmalı.
- Yuva: 8 yuva. Doluysa en düşük gelirli kedi satılır; üç aynı kedi birleştirilir (L5'e kadar).
- Bahşiş: CafeCustomers'ın tipik payı (%17) gelire eklenir.

Rapor (`[UK:Ekonomi]`): 10 dk / 1 sa / 10 sa için Cash/s, kutu sayısı, basamak sayıları ve tavan
kontrolleri. Kontroller (±%25):

| Süre | Hedef (ARASTIRMA) | Yöntem |
|---|---|---|
| 10 dk (~150 kutu) | 5+ Rare, ilk Epic ≥ %75 | Monte Carlo, 1000 oyuncu |
| 1 sa | ~1 Legendary | Monte Carlo |
| 1. gün (~5400 kutu, luck ~×3) | ~15 Legendary, ilk Mythic ~%80 | analitik (`chances` + pity) |
| 1. hafta (~54 000 kutu, luck ~×6) | ~3 Secret | analitik |
| 1. ay (~270 000 kutu, luck ~×12) | ~3 Divine, Celestial ~%28 | analitik |

**Uyarı (kalibrasyon):** "Basic ≈ 20 sn'lik başlangıç geliri" ile "10 dk'da ~150 kutu" aynı anda
tutmayabilir. Başlangıç geliri Uncommon ile yaklaşık 3/s, 10 dk'da yaklaşık 1800 Cash eder ve bu
150 Basic kutuya yetmez. Simülasyon, 10 dk hedefini tutturan `BASIC_PRICE` değerini raporlar;
sabit ona göre seçilir (soru 2).

## 5. Test planı

1. Altın liste (kutu kimlikleri, mutasyonlar Income ile aynı).
2. Luck: kategori tavanları, Lucky ×2, ×25 tavanı, Unique luck'tan bağımsız.
3. `chances` toplamı 1. 200 bin açılışta gözlenen oran, `chances` ile ±%5 (pity dahil, sabit sayaçta).
4. Pity: 150. kutuda Epic+ garanti, 1500. kutuda Legendary+ garanti. Sayaç sıfırlama kuralları.
   Soft bölgede olasılığın doğrusal arttığı.
5. Star Treat birikimi ve Wish Box.
6. Mutasyon oranları (kaynak ×1 ve ×3) ±%5.
7. Unique: `needsClaim`, talep başarısızsa Unique hariç yeniden çekiliş.
8. `open` durumu kopyalar (yan etkisiz). Aynı zar dizisi aynı sonucu verir.
9. Simülasyon ve ilerleme tablosu (§4).

## 6. Denetçiye sorular

1. **Unique oranı:** 1/5 000 000 000 (ARASTIRMA) mı, 1/1 000 000 000 (CatCatalog.TIERS) mı?
   Katalog değişirse test ve arayüz de değişir.
2. **Basic fiyatı:** "20 sn'lik başlangıç geliri" mi, yoksa 10 dk'da ~150 kutu hedefi mi öncelikli?
   Önerim: 10 dk hedefi öncelikli; fiyatı simülasyon belirlesin, Cash azlığı ilk dakikalarda
   ücretsiz ve ucuz kutularla dengelensin.
3. **Star Treat puanları** (1/2/4/8/16) ve Wish Box ×10 uygun mu?

## 7. Denetim (H1–H3) sonrası uygulama ve simülasyon sonuçları

- **H1:** `CatCatalog.TIERS` Unique `oneIn = 5e9`. Unique ilk zarla, luck'tan bağımsız denenir
  (sabit zar dizisiyle test edildi). Kedi kimlikleri değişmedi.
  **Not:** 32 bitlik xorshift zarının en küçük değeri yaklaşık 2.3e-10 ve 1/5e9'dan büyük; yani test
  zarı Unique'i hiç çıkaramaz. Sunucudaki `Random:NextNumber` double olduğu için sorun yok.
- **H2:** `BASIC_PRICE = 12`, en küçük boyda başlangıç geliri 2.4/s × 5 sn = 12. Ücretsiz başlangıç
  kutusu garantili Uncommon (oyuncu modelinde).
- **H3:** Wish, son satın alınan kutunun luck'ı × kategoriler × 2 ile açılır ve bu açılışta tavan
  ×50. Puanlar 1/2/4/8/16, yalnızca satın alınan kutulardan. Eşik 5000 **ve iki Wish arası en az
  5 dk bekleme** (soru 2).
- **Fiyat adımı ×1000 (ARASTIRMA ×8 diyordu, soru 1).**

**Simülasyon raporu** (tipik oyuncu modeli, `tests/sim/PlayerModel.luau`):

| Süre | Sonuç | Hedef |
|---|---|---|
| 10 dk | 150 kutu, 8.2 Rare, Epic+ %100 (150. kutu pity'si) | 5+ Rare, Epic ≥ %75 |
| 1 sa | 978 kutu, 1.10 Legendary, gelir 2272/s | ~1 Legendary |
| 10 sa | 20 821 kutu, 40 Legendary, 6 Mythic, gelir 36 229/s, en iyi kutu hâlâ **cozy** | — |
| 1. gün (analitik, luck ×3) | 16.2 Legendary, ilk Mythic %83 | 15, %80 |
| 1. hafta (luck ×6) | 3.24 Secret | 3 |
| 1. ay (luck ×12) | 3.24 Divine, Celestial %28 | 3, %28 |
| Wish | ilk Wish medyanı 2.71 sa, 10 sa'te 8; tavan hızda saatte 12 (en kısa 300 sn) | ≤ 3 sa, ≥ 5 dk |

Luck hiçbir açılışta ×25'i aşmadı; Wish'te ×50'yi aşmadı.

**Fiyat adımı taraması** (BASIC_PRICE 12, aynı model):

| Adım | 10 dk Rare | 1 sa Legendary | Not |
|---|---|---|---|
| ×8 (ARASTIRMA) | 18.3 | 3.60 | Hedefin 3.6 katı |
| ×150 | 9.3 | 1.54 | |
| ×600 | 8.3 | 1.20 | Sınırda |
| ×1000 | 8.1 | 1.09 | Seçilen |

## 8. S1.5b — fiyat tablosu ve puan kasası

- `PRICE_STEP` kaldırıldı. Yerine `Boxes.PRICES` geldi: basic 12, cozy 1100, fancy 5000,
  royal 30 000, cosmic 200 000.
- Oyuncu modeli: her cezbetmede, o sürede kazandığı paraya sığan en iyi kutuyu açar
  (sürdürülebilir alım). Rapora kutu türüne göre "ilk alım" satırı eklendi.
- Kilometre taşları tuttu (Cozy 18.7 dk, Fancy 1.45 sa, Royal 4.59 sa). 1. saat Legendary hedefi
  ile çatışma var: yaklaşık 1.8. Ayrıntı SORULAR.md'de.
- `MAX_STAR_TREATS = 10 000` (en fazla 2 bekleyen Wish), fazlası yanar. Testi var.
