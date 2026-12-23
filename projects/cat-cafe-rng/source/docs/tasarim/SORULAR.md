# Selam → Mac: açık sorular

## S1.1 CatBehavior (2026-09-25) — CEVAPLANDI (DENETIM.md, 8b381f5); 1. madde S1.1b'de uygulandı

1. **Küçük kafede yürüme tavanı.** `maxWalkers = max(1, floor(0.30 × N))`, yani N ≤ 6 iken tavan 1.
   Bütçedeki %14 yürüme 6 kedide ortalama 0.84 kediye denk geldiği için tek hak neredeyse hep dolu.
   Blok sonunda herkes çapaya dönerken bu, 6 saatte N=6 için 2 kez **zorunlu aşıma** yol açtı
   (ışınlanma yerine 2 kedi birlikte yürüdü). N = 1–5 ve 7–30'da 0; geç varış (ışınlanma) hiçbir N'de yok.
   Öneri: tavan `max(2, floor(0.30 × N))` (N ≥ 4 için), ya da mevcut hali koruyup bu nadir aşımı
   kabul etmek. Şu an test N ≤ 6 için saatte en fazla 2 aşıma izin veriyor.
2. **Çapa segmentinin uzunluğu.** Kedi çapaya 5 sn pay ile varır. Tavan beklemesi olmazsa sınırı
   kapsayan uyku ya da loaf segmenti, bütçe üst sınırını en fazla yaklaşık 10 sn aşabilir
   (ör. loaf 45 → 52). Görsel olarak sorun görmüyorum; kabul mü?
3. **Blok sonuna doğru dolaşma çapaya yönelir.** Son yaklaşık 4 dakikada (lookahead) dolaşma
   yürüyüşleri çapa yönünde ilerliyor, böylece son dönüş kısa kalıyor. Normal dolaşmadan ayırt
   edilmiyor ama istersen animatör için `drift` bayrağı ekleyebilirim.

## S1.2 CafeCustomers (2026-09-25)

1. **E3 kuralı "önce gelen kazanır" oldu** (ayrıntı: CafeCustomers.md §8). "Düşük sıralı koltuk
   kazanır" kuralı, değişiklik öncesi birebir aynılık şartıyla çelişiyordu. Özyineleme yok, derinlik 1.
   Onaylıyor musun?

## S1.5 Boxes (2026-09-25) — CEVAPLANDI (DENETIM.md, 5529fcf)

1. **Fiyat adımı ×8 ile "1 sa ~1 Legendary" birlikte tutmuyor.** Oyuncu modelinde gelir hızlı
   büyüyor (birleştirme ve Rare/Epic gelirleri), bu yüzden ×8 ile ilk saatte Cozy, Fancy ve Royal
   alınabiliyor ve 3.6 Legendary çıkıyor. ×1000 ile 1.09 çıkıyor, ama 10. saatte en iyi kutu hâlâ
   Cozy; orta oyunda kutu merdiveni duruyor. Seçenekler:
   (a) ×1000 kalsın, üst kutular ileride rebirth ya da yıldızla açılsın.
   (b) ×8 kalsın, ilk saat hedefi gevşesin.
   (c) Taban gelirler (CatCatalog) düşürülsün.
   Hangisi? Karar tek sabitte (`Boxes.PRICE_STEP`); simülasyon hemen yeniden raporlar.
2. **Wish eşiği tek başına iki hedefi karşılayamıyor.** Tipik oyuncunun ilk Wish'i 3 saat içinde
   gelsin diye eşik yaklaşık 5000 olmalı. Tavan hızda (32 puan/sn) 5 dk hedefi için ise ≥ 9600
   gerekiyor. Çözüm olarak eşik 5000 ve **iki Wish arası en az 5 dk** (`WISH_COOLDOWN`,
   `open(..., now)`) ekledim. Uygun mu?

## S1.5b Boxes fiyat tablosu (2026-09-25)

1. **Çatışma: "Cozy 10–20. dk" ile "1. saatte ~1 Legendary".** Kilometre taşları tuttu, fiyatlar
   basic 12, cozy 1100, fancy 5000, royal 30 000, cosmic 200 000:
   - İlk Cozy 18.7 dk, ilk Fancy 1.45 sa, ilk Royal 4.59 sa (30 oyuncu medyanı).
   - 1. saatteki Legendary ortalaması 300 oyuncuda **~1.8** (30 oyuncuda 1.13 görünüyordu,
     varyans yüksek).
   - Cozy ertelendiğinde: 25 dk'da 1.68, 41 dk'da 1.48.

   Belirleyici olan kutu sayısı: cezbetme yaklaşık 978 kutu/sa sağlıyor ve **yalnızca Basic**
   açılsa bile ~1.08 Legendary çıkıyor (Lucky ×2 dahil). Seçenekler:
   (a) 1. saat hedefi ~1.8 olarak güncellensin (kilometre taşları öncelikli; şu anki durum).
   (b) İlk 30 dk'da cezbetme süresi daha yavaş olsun (ör. 5 sn), kutu sayısı azalsın.
   (c) Lucky her 10. değil 20. kutuda olsun.

   Test şu an **≤ 2.0 bandını** kontrol ediyor ve değeri raporluyor. **Not:** S1.6 (Yeni Kedi
   Sever ×2 luck, ilk Epic ≤ 40. kutu) ilk saatteki Legendary sayısını daha da artıracak. Karar
   S1.6 ile birlikte verilmeli.
2. **Cosmic fiyatı** (200 000) simüle edilmiyor çünkü rebirth modeli yok; Royal'ın yaklaşık 7 katı
   olarak elle seçildi.

## S1.7 Progression (2026-09-25)

1. **1. saat Legendary hedefi (~2, 1.5–2.5) gerçek ilerleme sistemiyle tutmuyor: 4.46.**
   Yalnızca Basic açılsa bile 3.30 çıkıyor. Nedenleri:
   (i) İlk 10 seviye dakikalar içinde geliyor (S1.6 kararı). Servet dalından sonra ilk
       Şans düğümleri (luck skill +0.5) ilk 10 dakikada alınıyor.
   (ii) Başlangıç şansı ×2.
   (iii) Cezbetme yükseltmeleri 1.15 çarpanıyla çok ucuz (P4): 2.5 sn'ye birkaç dakikada iniliyor,
        yani saatte ~1450 kutu.

   Seçenekler:
   (a) Hedef ~4.5 olarak güncellensin; diğer bütün hedefler tutuyor. Test şu an ≤ 5.0 bandını
       kontrol ediyor.
   (b) Şans dalı düğümleri seviye şartıyla açılsın (ör. lucky_paws_1 için seviye ≥ 12).
   (c) lure_speed yükseltmesi 1.15 yerine daha dik ilerlesin (ör. 1.6).

   Hangisi?
2. **Seviye 10 → 11 sıçraması:** 10. seviyenin adımı 46 XP, 11.'nin 780 XP. 20. seviyeye ~5 saatte
   varılıyor. İlk 10 dakikadaki ödül ritmi günlük görevler ve rozetlerle korunuyor (en uzun boşluk
   62.5 sn), ama arada "seviye atlama" olayı seyrekleşiyor. Uygun mu?
3. **Test süresi:** Tüm suite Lune'da ~3.5 dk sürüyor; çoğu uzun simülasyonlar (30 oyuncu × 7 sa,
   8 oyuncu × 26 sa). Studio'da daha uzun sürecek. Uzun simülasyonları ayrı bir
   "long" koşusuna (`lune run tests/run long`) taşıyayım mı?
4. **Yeni düğüm `cozy_corner`** (sevme +%5), Bakım dalını 6'ya tamamlamak için eklendi. Uygun mu?

## S1.7b (2026-09-25)

1. **Hız dalına seviye kapısı (öneri, uygulandı, onay gerekli):** quick_lure 1/2/3 → L16/L19/L22,
   extra_box_spot → L24. Şans dalı kapılanınca oyuncu puanları Hız dalına veriyordu: +1 kutu yeri
   ve daha kısa cezbetme ilk dakikalarda geliyordu. Sonuç: 1. saatte ~3100–3600 kutu ve 6–7
   Legendary. lure çarpanı tek başına bunu düzeltemiyordu. Kapıyla: 1131 kutu, 2.26 Legendary.
   Uygun mu?
2. **lure_speed çarpanı ×30:** 1.4, 2, 4 ve 13 denendi. İlk 2 ucuz yükseltme (3.3 sn) sabit
   kaldığı için 1. saatteki kutu sayısı ~1100'ün altına inmiyor. ×30 ile sonraki seviyeler ancak
   saatler içinde alınıyor. İlk 2 yükseltmenin alındığı anda ≤ 30 sn'lik gelir olduğu simülasyonda
   ölçülüyor. Uygun mu?
