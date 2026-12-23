# S4.10 Pass adalet raporu (Mac yerel koşu, 2026-09-27, main 12f2416)

Hedef: bütün pass'ler açıkken gelir medyanı pass'siz medyanın en fazla ~2.5 katı.

```
[UK:Ekonomi] S4.10 pass'siz 1 sa (20 oyuncu): gelir p10 3.73e+03 / p50 6.54e+03 / p90 1.74e+04/s; rebirth p50 R0; Legendary p50 3
[UK:Ekonomi] S4.10 pass'siz 1 gün (4 oyuncu): gelir p10 1.34e+07 / p50 1.46e+07 / p90 2.53e+07/s; rebirth p50 R3; Legendary p50 1919
[UK:Ekonomi] S4.10 pass'siz 1 hafta (2 oyuncu): gelir p10 3.01e+08 / p50 3.01e+08 / p90 3.19e+08/s; rebirth p50 R5; Legendary p50 20537
[UK:Ekonomi] S4.10 Starter Paws 1 sa (20 oyuncu): gelir p10 5.18e+03 / p50 7.55e+03 / p90 1.03e+04/s; rebirth p50 R0; Legendary p50 3
[UK:Ekonomi] S4.10 Starter Paws 1 gün (4 oyuncu): gelir p10 1.8e+07 / p50 2.02e+07 / p90 3.22e+07/s; rebirth p50 R3; Legendary p50 2146
[UK:Ekonomi] S4.10 Starter Paws 1 hafta (2 oyuncu): gelir p10 4.42e+08 / p50 4.42e+08 / p90 4.86e+08/s; rebirth p50 R5; Legendary p50 24815
[UK:Ekonomi] S4.10 2× Cash 1 sa (20 oyuncu): gelir p10 8.1e+03 / p50 1.28e+04 / p90 3.65e+04/s; rebirth p50 R0; Legendary p50 3
[UK:Ekonomi] S4.10 2× Cash 1 gün (4 oyuncu): gelir p10 3.02e+07 / p50 3.04e+07 / p90 6.53e+07/s; rebirth p50 R3; Legendary p50 1905
[UK:Ekonomi] S4.10 2× Cash 1 hafta (2 oyuncu): gelir p10 5.04e+08 / p50 5.04e+08 / p90 7.58e+08/s; rebirth p50 R5; Legendary p50 20749
[UK:Ekonomi] S4.10 hepsi 1 sa (20 oyuncu): gelir p10 2.7e+04 / p50 4.85e+04 / p90 1.49e+05/s; rebirth p50 R0; Legendary p50 8
[UK:Ekonomi] S4.10 hepsi 1 gün (4 oyuncu): gelir p10 7.48e+07 / p50 8.07e+07 / p90 9.9e+07/s; rebirth p50 R3; Legendary p50 3454
[UK:Ekonomi] S4.10 hepsi 1 hafta (2 oyuncu): gelir p10 9.13e+08 / p50 9.13e+08 / p90 1.25e+09/s; rebirth p50 R5; Legendary p50 29533
[UK:Ekonomi] S4.10 oran 1 sa pass'siz: gelir medyanı ×1.00 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 sa Starter Paws: gelir medyanı ×1.15 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 sa 2× Cash: gelir medyanı ×1.95 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 sa hepsi: gelir medyanı ×7.41 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 gün pass'siz: gelir medyanı ×1.00 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 gün Starter Paws: gelir medyanı ×1.38 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 gün 2× Cash: gelir medyanı ×2.08 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 gün hepsi: gelir medyanı ×5.52 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 hafta pass'siz: gelir medyanı ×1.00 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 hafta Starter Paws: gelir medyanı ×1.47 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 hafta 2× Cash: gelir medyanı ×1.67 (hedef hepsi ≤ ~2.5)
[UK:Ekonomi] S4.10 oran 1 hafta hepsi: gelir medyanı ×3.03 (hedef hepsi ≤ ~2.5)
```

**Sonuç:** tek tek pass'ler adil (Starter ×1.15–1.47, 2× Cash ×1.7–2.1). **Hepsi açık: 1 sa ×7.4, 1 gün ×5.5, 1 hafta ×3.0, hedefin üstünde.** Rebirth hızı aynı (R3/gün, R5/hafta); fark gelirde. Düzeltme Selam'da: birleşik gelir çarpanına tavan.

## Güncelleme (Selam, selam/econ-legendary): pass'ler tabana eklenir

**KULLANICI KARARI (sabit, değiştirilemez):** pass'ler nerflenmez; etkileri TABANA eklenir, ayrı çarpan olmaz. Gelir: `taban × (1 + B + pass)` (pass ≤ +1.1: 2× Cash +1.0, Starter +0.10); luck: `1 + yetenek + pass` (pass ≤ +0.75). Bu tasarım kullanıcının fikridir. Ekonomi ayarı gerekirse pass değerlerine ve bu kurala dokunulmaz; başka kaldıraçlar kullanılır. Yukarıdaki "birleşik gelir çarpanına tavan" önerisi bu kuralla değiştirildi.

Yeni PassReport (toplamsal model, 93 dk):

```
[UK:Ekonomi] S4.10 oran 1 sa Starter Paws: gelir medyanı ×1.27
[UK:Ekonomi] S4.10 oran 1 sa 2× Cash: gelir medyanı ×1.69
[UK:Ekonomi] S4.10 oran 1 sa hepsi: gelir medyanı ×4.99
[UK:Ekonomi] S4.10 oran 1 gün Starter Paws: gelir medyanı ×1.01
[UK:Ekonomi] S4.10 oran 1 gün 2× Cash: gelir medyanı ×1.09
[UK:Ekonomi] S4.10 oran 1 gün hepsi: gelir medyanı ×1.86
[UK:Ekonomi] S4.10 oran 1 hafta Starter Paws: gelir medyanı ×1.17
[UK:Ekonomi] S4.10 oran 1 hafta 2× Cash: gelir medyanı ×1.23
[UK:Ekonomi] S4.10 oran 1 hafta hepsi: gelir medyanı ×1.79
```

**Sonuç:** 1 gün (×1.86) ve 1 hafta (×1.79) hedefte (önce ×5.5 / ×3.0). Rebirth hızı aynı (R3/gün, R5/hafta). **Açık: 1 sa hepsi ×4.99** (önce ×7.4; 20 oyuncu, gürültülü). Pass'lere dokunmadan düzeltmek için kullanıcı onayı bekleniyor.

Uzun koşu (296/297): 1 sa kutu 1111, Legendary 2.23; Cozy 16 dk, Fancy 1.5 sa, Royal 4.7 sa; R1 8.4 sa. Tek hata T8 28 sa (hedef 30–50) → T8 bedeli 2e12.

## Mac notu (2026-09-27): 2× Cash gerçek ×2

Kullanıcı kararı: 2× Cash adı neyse o, geliri her zaman tam ×2 yapar (en son çarpan). Toplamsal modelde 1. gün
×1.09 ve 1. hafta ×1.23 veriyordu. Starter +0.10 gelir ve pass luck'ı toplamsal kalır. İlk saat "hepsi" ×4.99
kullanıcı kararıyla kabul. "Hepsi açık" 1 gün ve 1 hafta oranları bu değişiklikle yükselir; PassReport yeniden koşulmadı.
