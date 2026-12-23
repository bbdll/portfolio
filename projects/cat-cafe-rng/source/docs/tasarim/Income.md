# S1.4 Tasarım notu — `src/shared/Income.luau` (tek gelir fonksiyonu)

Durum: **ŞARTLI ONAY (G1–G3) → uygulandı** (Selam, 2026-09-25). Dal: `selam/income`.
Özgün not korunuyor. Uygulamada değişenler §7'de.
Kaynak: DENETIM şart 3–4 ve S1.2 cevabı 2, ARASTIRMA Bölüm 2 (Ekonomi, RNG, hedef ilerleme).

## 1. Amaç

Oyundaki **bütün** Cash/s hesaplarının geçtiği tek yer. Sevme, dekor, dostluk, rebirth, Index ve
yetenek bonusları burada birleşip **tek bir tavana** tabi olur. Bahşiş, pasif gelirin yüzdesi olan
ayrı bir akış olarak kalır (CafeCustomers). Saf modül: sayı girer, sayı çıkar; katalog ya da boy
modülünü require etmez, değerleri çağıran verir.

## 2. Formül

```
kediGeliri = taban × birleştirme(seviye) × mutasyon × boy × (1 + B) × sevme
B = min(Index + yetenek + rebirth + dekor + dostluk, 3.0)       -- ek bonuslar, tavan +%300
sevme = 1.2 (son 30 sn içinde sevildiyse), yoksa 1
pasif = Σ kediGeliri                                            -- Cash/s
tavan: kediGeliri ≤ taban × 10 000  (ARASTIRMA; aşağıdaki değerlerle zaten ≤ 9 600)
```

| Çarpan | Değerler (öneri) | Kaynak |
|---|---|---|
| Birleştirme (3 → 1) | seviye L için `3.5^(L−1)`, L = 1…5 (en fazla ×150) | Öneri: 3 kedi verip ×3 almaktan iyi olsun |
| Mutasyon | none ×1, golden ×2, rainbow ×5, galaxy ×10 | ARASTIRMA |
| Boy | CatSize.incomeMultiplier: 0.8–1.6 | Mevcut |
| Index | Index tamamlama oranı × 0.5 (en fazla +%50) | Öneri |
| Yetenek (Servet dalı) | Purr Profits I–III +%10/+%15/+%25, Golden Bowl +%50 | Öneri (ARASTIRMA'da düğüm adları var) |
| Rebirth | rebirth başına +%10 | ARASTIRMA |
| Dekor | dekor modülünden gelen toplam, en fazla +%60 | Araştırma raporum |
| Dostluk | sunucudaki Roblox arkadaşı başına +%10, en fazla +%30 | **Öneri, soru 1** |
| Sevme | ×1.2, 30 sn; başkası sevdiyse de sahibine | Kullanıcı kararı |

En kötü durum: 150 × 10 × 1.6 × 4 × 1.2 = 11 520 > 10 000. Bu yüzden 10 000 tavanı, sevme dahil
en son uygulanır.

## 3. Arayüz

```lua
export type CatIncomeInput = { base: number, fuseLevel: number, mutation: string, size: number }
export type Bonuses = { index: number, skill: number, rebirth: number, decor: number, friends: number }

Income.MUTATIONS = { "none", "golden", "rainbow", "galaxy" }   -- altın liste
Income.fuseMultiplier(level): number
Income.bonusSum(b: Bonuses): number                           -- tavanlı B
Income.catIncome(cat, b, petted: boolean): number             -- Cash/s (kesirli)
Income.passive(cats: { CatIncomeInput & { petted: boolean? } }, b): number
Income.payout(rate, dt, carry): (amount: number, carry: number) -- tam sayı ödeme + kesir taşıması (Economy.add ile)
Income.offline(rate, seconds, hoursCap: number): number       -- %50, en fazla 2 sa (yetenekle 4)
Income.friendBonus(friendCount), Income.indexBonus(owned, total), Income.rebirthBonus(n)
```

CafeCustomers.tip, `passiveIncome` girdisi olarak `Income.passive(...)` alır; formülü değişmez.

## 4. Simülasyon ve ilerleme hedefleri

DENETIM şart 3 (1 ve 10 saat) ve şart 4 (10 dk Epic / 1. gün Mythic / 1. hafta Secret / 1. ay
Divine, ±%25). Test içinde bir **oyuncu modeli** çalışır:
- Kutu alır: parası yettiğinde en iyi kutu, Basic fiyatı ≈ başlangıç gelirinin 20 sn'si,
  her üst kutu 8× pahalı.
- Cezbetme 4 sn, bir kutu yeri. Ceza ve pity kuralları ARASTIRMA'daki gibi.
- Kediyi yuvaya koyar (8 yuva). Yuva doluysa en düşük gelirli kediyi satar. Üç aynı kedi
  birleştirilir.

Rapor tablosu (test çıktısı `[UK:Ekonomi]`): 10 dk / 1 sa / 10 sa için Cash/s, kutu sayısı,
basamak sayıları, bahşiş payı. Kontroller:
- Tavan hiçbir anda aşılmaz. B hiçbir zaman 3.0'ı geçmez.
- 1 ve 10 saatte bahşiş payı %15–25 (tipik servis).
- 10 dakikada Epic görme oranı, 1000 simülasyonda ≥ %75 (±%25 bandında).
- Gün, hafta ve ay hedefleri için ARASTIRMA'daki kutu sayıları ve luck (×3, ×6, ×12) ile analitik
  beklenti hesabı yapılır; hedefe ±%25 içinde. Bunlar uzun simülasyon yerine
  `Odds.tierChances` ile hesaplanır.

## 5. Test planı (`tests/IncomeSpec.luau`)

1. Altın liste (mutasyonlar).
2. Formül: her çarpan tek başına doğru, B tavanı, sevme ×1.2, genel 10 000 tavanı.
3. NaN, negatif ya da bilinmeyen mutasyonda 0 ya da hata (Economy.isValidAmount ile uyumlu).
4. `payout`: 1 saatte ödenen toplam, `rate × 3600`'dan ±1 farklı (kesir kaybı yok).
5. `offline`: %50, 2 ve 4 saat tavanı.
6. Simülasyon: 1 ve 10 saatlik rapor ve §4'teki kontroller.
7. İlerleme hedefleri tablosu (analitik).

## 6. Denetçiye sorular

1. **"Dostluk" nedir?** Önerim sunucudaki Roblox arkadaşı başına +%10 (en fazla +%30). Kastedilen
   kediyle dostluk seviyesi ise (ör. çok sevilen kedi) söyle, ona göre değiştiririm.
2. **Kutu, luck ve pity modülü yok.** İlerleme simülasyonu bunlara bağlı. Önerim: bu dalda küçük
   bir `Boxes.luau` (kutu türleri, fiyat, luck, pity, "her 10. kutu Lucky"; kimlikler altın
   listede). Simülasyon ve sunucu aynı kodu kullanır. Ayrı görev (S1.5) mi olsun, yoksa S1.4'e mi
   katılsın?
3. **Birleştirme çarpanı** `3.5^(L−1)` ve en fazla 5 seviye uygun mu?

## 7. Denetim (G1–G3) sonrası uygulamada değişenler

- **G1:** `CatIncomeInput.friendship` (0–10 seviye, seviye başına +%2, yalnızca o kediye).
  `B_kedi = min(ortak B + dostluk, 3.0)`. Roblox arkadaş bonusu ayrı: `Bonuses.friends`,
  `Income.friendBonus(n)` = arkadaş başına +%10, en fazla +%30.
- **G2:** Kutular, oyuncu simülasyonu ve ilerleme hedefleri **S1.5 Boxes**'a taşındı. Bu dalda
  yalnızca formül, `payout`, `offline` ve testleri var.
- **G3:** `3.5^(L−1)`, L = 1…5.
- `Bonuses` alanları kesir olarak veriliyor. Yardımcılar: `indexBonus` (en fazla +%50),
  `rebirthBonus` (+%10/rebirth), `friendBonus`, `friendshipBonus`. Dekor en fazla +%60.
  Bozuk değerler (NaN, sonsuz, negatif, yanlış tür) 0 sayılır.
- Sevme bilgisi kedi girdisinde (`petted`). 10 000 tavanı sevme dahil en son uygulanır.
