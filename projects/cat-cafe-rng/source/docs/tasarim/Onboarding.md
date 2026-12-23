# S1.6 Tasarım notu — `src/shared/Onboarding.luau` (yeni oyuncu dopamin döngüsü)

Durum: **ONAY bekliyor** (Selam, 2026-09-25). Dal: `selam/onboarding`.
Kaynak: docs/SELAM.md S1.6, ARASTIRMA "Yeni Oyuncu Dopamin Döngüsü" (kurallar 1–10).

## 1. Amaç

Yeni oyuncunun ilk oturumunu ölçülebilir kurallarla (erken ödül, sık "kayda değer olay", açık
garantiler) güçlendiren saf fonksiyonlar ve bunları doğrulayan simülasyon. Saf modül: Roblox API'si
ve require yok. Kayıt alanları (bayraklar, sayaçlar) Mac'te PlayerDataSchema'ya eklenecek.

## 2. Başlangıç garantileri (oyuncu başına bir kez, açık gösterim)

Kimlikler altın listede:

| Kimlik | Kutu | Kural | Doğal çıkışla tüketilir mi? |
|---|---|---|---|
| first_uncommon | 1 (ücretsiz başlangıç kutusu) | Tam olarak Uncommon | — |
| third_same_cat | 3 | 1. kutudaki kediyle **aynı kedi** (aynı kimlik) | Hayır (soru 1) |
| fifth_rare | 5 | En az Rare | Evet: 1–4. kutuda Rare+ çıktıysa tüketilir |
| epic_by_40 | ≤ 40 | En az Epic (40. kutuda zorunlu) | Evet: daha önce Epic+ çıktıysa tüketilir |

**Boxes ile birleşme:** Garanti, Boxes.open'a isteğe bağlı bir **alt sınır** olarak girer
(`options.minTier`). Pity gibi uygulanır: normal zar daha yüksekse o kalır. Pity sayaçları nihai
basamağa göre güncellenir; Epic garantisi Epic pity'sini de sıfırlar. Gösterilen oran = gerçek
oran kuralı için `Boxes.chances` da aynı alt sınırı alır.

```lua
Onboarding.GUARANTEES                              -- altın liste
Onboarding.newState(): OnboardingState             -- { boxes, consumed = {}, firstCatId = nil, ... }
Onboarding.nextGuarantee(state): { id, box, minTier?, sameCatId? }?  -- arayüz: "Next box: guaranteed Rare!"
Onboarding.boxOptions(state): { minTier: string?, forceCatId: string? } -- bir sonraki açılış için
Onboarding.afterOpen(state, tier, catId): OnboardingState   -- sayaç, tüketim, firstCatId
```

## 3. Yeni Kedi Sever (başlangıç şansı)

`Onboarding.beginnerLuck(playSeconds) = 1 + max(0, 1 − playSeconds / 1800)` (×2 → ×1, doğrusal).
Boxes'a yeni bir çarpan olarak girer (`LuckInput.beginner`) ve **×25 tavanının içinde** kalır.
Wish'te ×50. Kalan süre arayüzde sayaçla gösterilir; bu sayı `Onboarding.beginnerRemaining` ile
alınır.

## 4. Kayda değer olaylar

Olay kimlikleri altın listede:
- `new_species`: Index +1
- `rarity_record`: şimdiye kadarki en yüksek basamak
- `first_fuse`
- `level_up`
- `quest_complete`
- `tip`: yalnızca ilk 3 bahşiş
- `first_upgrade`
- `badge`

`Onboarding.isNotable(eventId, counters): boolean`. `counters`, oyuncunun o olaydan kaç kez
aldığını tutar; ör. `tip` 4. seferde artık kayda değer değil.

## 5. Simülasyon (EconomySimSpec'e ek, PlayerModel genişletilir)

Oyuncu modeli garantileri ve başlangıç şansını kullanır. Olay akışı şunlardan oluşur:
- Kutular: yeni tür ve rekor.
- Birleştirmeler.
- CafeCustomers'tan ilk müşteri (20. sn) ve ilk 3 bahşiş (ödeme anında).
- İlk 3 yükseltme: her biri ≤ 30 sn'lik gelir, parası yetince (kural 5).
- Görev tamamlama: S1.3 geldiğinde. Şimdilik kutu ve servis olaylarından tahmin.

Rapor ve kontroller (1000 oyuncu):

| Ölçüt | Hedef |
|---|---|
| İlk ödül | ≤ 15 sn |
| 0–10. dk kayda değer olay aralığı | medyan ≤ 30 sn, en uzun boşluk ≤ 90 sn |
| İlk Rare | ≤ 2 dk |
| İlk Epic | ≤ 8 dk (%90) |
| 1. gün / hafta / ay hedefleri | ±%25 içinde (başlangıç şansı ilk 30 dk'yı etkiler) |
| Luck | hiçbir açılışta ×25'i aşmaz (Wish'te ×50'yi) |

## 6. Test planı (`tests/OnboardingSpec.luau` + EconomySimSpec eki)

1. Altın listeler (garantiler, olaylar).
2. Garantiler: 1. kutu tam olarak Uncommon. 3. kutu aynı kedi. 5. kutu ≥ Rare. 40. kutuda ≥ Epic.
   Doğal Rare/Epic garantiyi tüketir. Her garanti yalnızca bir kez uygulanır.
   `nextGuarantee` doğru metni ve kutuyu gösterir.
3. Boxes birleşmesi: `minTier` ile `chances` toplamı 1, gözlenen oran ile gösterilen oran ±%5.
   Pity sayaçları nihai basamağa göre güncellenir.
4. Başlangıç şansı: 0 → 2, 900 → 1.5, 1800+ → 1. ×25 tavanı korunur.
5. `isNotable`: ilk 3 bahşiş kayda değer, 4. değil. Rekor yalnızca yükselince.
6. Simülasyon tablosu (§5).

## 7. Denetçiye sorular

1. **"3. kutu aynı ırk (Fuse öğretir)" Fuse için yetmiyor.** Birleştirme 3 aynı kedi (aynı kimlik ve
   seviye) istiyor. 1. ve 3. kutu yalnızca 2 kopya eder. Ayrıca "aynı ırk" farklı tüy rengi olabilir
   ve bu durumda birleşmez. Önerim: 2. ve 3. kutu, 1. kutudaki kediyle **aynı kimlik** olsun.
   3. kutuda ilk Fuse gerçekleşir; bu, ilk 15 sn'deki "vay" anına da katkı yapar. Alternatif:
   ilk birleştirme 2 → 1. Hangisi?
2. **1. saat Legendary çatışması büyüyor.** S1.5b'de ~1.8 idi. İlk 30 dk'daki ×2 başlangıç şansı
   bunu yaklaşık +0.3 artırır. Ya 1. saat hedefi ~2 olarak güncellensin, ya başlangıç şansı yalnızca
   Rare/Epic'e uygulansın (Legendary+ hariç). Hangisi?
3. **Seviye ve yetenek puanı** ("Kedi Sevgisi" seviyesi) henüz hiçbir modülde yok. Simülasyonda
   `level_up` olayı şimdilik atlansın mı, yoksa basit bir seviye eğrisi (ör. her 20 kutuda 1)
   modellensin mi?

## 8. Denetim sonrası uygulama ve sonuçlar

- **Cevap 1:** 2. ve 3. kutu, 1. kutudaki kediyle aynı kimlik (`second_same_cat`,
  `third_same_cat`). İlk Fuse 3. kutuda gerçekleşir. 2. ve 3. kutu yeni tür sayılmaz.
- **Cevap 2:** Başlangıç şansı yalnızca Rare, Epic ve Legendary'nin N'sini böler
  (`Boxes.BEGINNER_TIERS`). Mythic+ olasılıkları değişmez (test ediliyor). ×25 tavanı içinde.
- **Cevap 3:** Seviye eğrisi `10 × n^1.5`. XP: kutu 1, Fuse 5, servis 2, yeni tür 3.
- Boxes'a `options` eklendi (`minTier`, `exactTier`). `open`, `rerollWithoutUnique` ve `chances`
  aynı options'ı alır, yani gösterilen oran gerçek oranla aynı. Pity sayaçları nihai basamakla
  güncellenir.
- Oyuncu modeli şunları içeriyor: garantiler, başlangıç şansı, S1.3 başlangıç görev zinciri,
  CafeCustomers'tan ilk servis ve bahşişler, ilk 3 yükseltme. **Yükseltmeler varsayım:** 40, 80
  ve 160 Cash; etkileri cezbetme 3.6 ve 3.3 sn, 3.'sü dekor. Gerçek yükseltme modülü S1.7'de.
- **Kutu fiyatları yeniden kalibre edildi:** Yükseltmeler ve başlangıç şansı erken ekonomiyi
  hızlandırdığı için cozy 1100 → 2200, fancy 5000 → 6000, royal 30 000 → 25 000.

| Ölçüt | Sonuç | Hedef |
|---|---|---|
| İlk ödül | en geç 3 sn | ≤ 15 sn |
| 0–10. dk olay aralığı | medyan en kötü 3.3 sn, en uzun boşluk en kötü 66 sn | ≤ 30 / ≤ 90 sn |
| İlk Rare | en geç 26 sn | ≤ 2 dk |
| İlk Epic ≤ 8 dk | %100 | ≥ %90 |
| 1. saat Legendary | 2.21 | 1.5–2.5 |
| İlk alım | Cozy 12.9 dk, Fancy 1.29 sa, Royal 4.34 sa | 10–20 dk, 1–2 sa, 3–6 sa |
| Gün / hafta / ay | 16.2 Leg, Mythic %83 / 3.24 Secret / 3.24 Divine, Celestial %28 | ±%25 |

Not: Bu dal S1.3'ü (selam/quests) içeriyor, çünkü oyuncu modeli başlangıç görev zincirini
kullanıyor. Önce S1.3 birleştirilmeli.
