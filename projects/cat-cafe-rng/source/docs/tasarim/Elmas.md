# S5 Elmas, Pati Ağacı, aksesuarlar, ilk saatler (Selam)

Dal `selam/elmas`. Modüller: `Diamonds.luau`, `PawTree.luau`, `Accessories.luau`; bağlantılar GameActions,
CafeSave, Income/Roster, IncomeTick, Validate, HudModel, Strings, Onboarding. Testler: `tests/ElmasSpec.luau`,
uzun koşuda `EconomySimSpec` "S5 elmas zaman çizelgesi + S5.4 ilk 3 saat ritmi".

## S5.1 Elmas
- `data.diamonds` (tam sayı ≥ 0, FIELDS sonuna eklendi, reconcile). Cash/Robux ile satılmaz.
- Kaynaklar (kalibre edildi, öneriden sapma gerekçeli):
  - Yeni tür: Legendary 1, Mythic 5, Secret 10, Divine 20, Celestial 30, Unique 50; **Rare ve altı 0**.
    Simülasyonda ilk saatte ~185 tür açılıyor; öneri (Common 1 …) ilk saati ~315 elmasa çıkarıyordu (hedef 25–40).
  - Index kilometre taşı: her 25 türde +2. Seviye atlaması: seviye başına +1 (S5.4 hediyesi).
  - Rebirth: 10 + 2 × rebirth sayısı. Eski ağaç düğümleri: puan başına 1 (login'de, kaynak `legacy`).
- Olay `diamonds_changed { diamonds, delta, source }` (kaynaklar `Diamonds.SOURCES`); HudModel `diamonds`, `diamondsText`.
- Ölçülen (ön koşu): ilk elmas 15–19 sn, 1. saat p50 30 (p10 28, p90 39), R1 ~116–141. Hafta: uzun koşu.

## S5.2 Pati Ağacı
- 177 düğüm: `start` + 8 küme × 21 (16 small, 4 notable, 1 keystone) + 8 köprü. Kümeler (altın liste):
  luck, wealth, speed, care, customers, fusion, mutation, index. `x, y` ±1000 düzlemde, `links` iki yönlü.
  Kimlik `<küme>_<parça>` (s1–s4 omurga, a/b/c kollar, o dış yol, n1–n4 notable, k1 keystone), köprü `bridge_<küme>`.
- Bedel: small 1, notable 3, keystone 6, köprü 1 (tam ağaç 280 elmas). Keystone'larda artı + eksi (ör. Catnip
  Frenzy luck +0.5 / gelir −0.2); toplamlar 0'ın altına inmez.
- Kural: alınmış komşu şart; eski ağacın seviye kapıları korunur (şans kümesi L15, cezbetme L16/19/22,
  ek kutu yeri L24, mutasyon L18/28). Tek düğüm iadesi ağaç kopmuyorsa, bedel gelirin 60 sn'si × düğüm bedeli.
  Toplu sıfırlama `resetTree` (eski `respec` de bu): ilki bedava, sonra 10 dk gelir; elmaslar geri gelir.
  Depo taşacaksa iade/sıfırlama reddedilir (`storage_full`).
- Etkiler `Progression.Effects` alanlarına; yeni alan `tipBonus` (müşteri kümesi, tavan +1.0).
  `fuseBonusChance` tavan 0.3. Diğer tavanlar tüketen modüllerde aynı.
- Kayıt: ağaç düğümleri `progression.nodes` listesinde (yeni alan yok). Eski `Progression.SKILLS` silinmedi,
  `buyNode` artık `cannot_learn`.
- Güç dengesi: gelir kümesi eski ağacın servet dalından biraz güçlü (tam küme +1.64) çünkü elmas R1'de ağacın
  ~%45'ini alıyor (eski ağaç R1'de ~%70). Uzun koşu R1 ve 1. gün hedeflerini ölçer.

## S5.3 Aksesuarlar
- 32 aksesuar (4 yuva × 8), nadirlik → bonus/bedel: Common +5 %/8, Uncommon +10 %/20, Rare +15 %/40,
  Epic +25 %/80, Legendary +40 %/150. Bazılarında kafede giyilirken luck (toplam ≤ 0.25, yetenek kategorisine)
  ya da bahşiş (≤ 0.25). `style` + `color` Mac'in modeli için.
- Gelir: `kedi geliri × (1 + min(Σ bonus, 1.0))`, ayrı katman, Income.MAX_MULTIPLIER tavanı aynı.
- `data.accessories = { owned = { [id]: n }, worn = { [uid]: { [slot]: id } } }`; reconcile olmayan kediyi,
  geçersiz yuvayı ve sahip olunandan fazla giyimi düşürür. Kedi satılınca/birleşince giyim kaydı düşer, aksesuar
  envanterde kalır. Giydirme, hepsi giyiliyse başka kediden taşır.

## S5.4 İlk saatler (kullanıcı: "ilk 3–6 saatte daha çok kazansınlar, şanslı hissetsinler, oradan ivmelensin;
algoritmaya oyna, ekonomi değil oynatma önemli")
- Ritim: ilk 6 saat oynamada her 12. kutu ≥ Rare, her 60. kutu ≥ Epic (Wish dahil; `Onboarding.rhythmTier`).
- Şanslı Pati anları: oynama 2, 4 ve 6. saate ulaşınca ilk kutu ≥ Legendary (`lucky_2h/4h/6h`, onboarding.consumed).
- Erken Legendary: başlangıç garantilerine `legendary_by_10` (10. kutu, ~30. sn; kullanıcı kararı).
  1 sa Legendary hedefi ~2 → ~3 (2.25–3.75) güncellendi.
- Petler kutudan çıkar (`Pets.luau`, kayıt `data.pets`), sırayla; her Wish dışı kutuda (tür fark etmez) 1/oneIn:
  | Pet | Nadirlik | Gelir / luck | Şans |
  |---|---|---|---|
  | Mochi | Epic | +%15 / +0.15 | 20. kutuda garanti |
  | Clover Bunny | Epic | +%10 / +0.25 | 1/600 |
  | Golden Koi | Legendary | +%25 / +0.15 | 1/900 |
  | Star Fox | Legendary | +%25 / +0.25 | 1/1200 |
  | Moon Owl | Mythic | +%35 / +0.30 | 1/1500 |
  | Sun Dragon | Mythic | +%50 / +0.40 | 1/1800 |
  | Aurora Lynx | Divine | +%75 / +0.50 | 1/15.000 (her oyuncu, ~1–2 gün) |
  | Celestial Whale | Celestial | +%100 / +0.60 | 1/250.000 (bağımlılar) |
  | Pawsocks Phoenix | Unique | +%150 / +0.75 | 1/2.000.000 (bağımlılar) |
  Otomatik takılmaz, oyuncu `equipPet` ile takar. Olay `pet_found { id, rarity, hype = 3 }`. Envanter:
  `HudModel.pets(data)` → `oddsText` ("1 in 600 per box" + "Drops after …"; üzerine gelince gösterilir).
- Kutlama düzeyi: `box_opened.hype` 0–3 (3: Legendary+ ya da Şanslı Pati, 2: rekor/Epic, 1: yeni tür/Rare).
- Günlük giriş ödülü büyütüldü: her gün elmas (3, 5, 5, 8, 8, 10, 20 = haftada 59), kutular yaklaşık iki katı,
  mama; 7. gün 1000 Star Treat + luck iksiri + 3 Fancy + 2 Royal + taç.
- Seviye başına elmas ve Index taşları da ritme katkı.
- Ölçüm (20 oyuncu): ödül olay aralığı medyanı ~6.6 sn, 6 saatte en uzun boşluk en kötü 39.6 sn (hedef ≤ 45).
  Ödül olayı: yeni tür, rekor, seviye, görev, birleşme, yükseltme, basamak, düğüm, aksesuar, bahşiş, elmas,
  dekor, ödül, pet ve Rare+ kutu (`PlayerModel.REWARD_EVENTS`).
- Sınırlar: beğeni/favori ödülü yok (CLAUDE.md kuralı), Robux'la rastgele sonuç ve elmas satışı yok.

## Mac için
- `src/server/CafeData.luau` `storageCapacity`: `Progression.skillEffects` yerine `PawTree.effects`
  (bakım kümesi depo düğümleri). `GameService.luau:770` ve `Panels.client.luau` eski `buyNode` paneli →
  `allocateNode/refundNode/resetTree`; aksesuar eylemleri `buyAccessory/equipAccessory/unequipAccessory`.
- Strings: `tree_*`, `tree_small_*`, `acc_*`, `acc_slot_*`, `pet_*`, `pet_found`, `hud_diamonds`.
- Arayüz: `pet_found` için "Equip!" düğmeli büyük kutlama; `hype` düzeyine göre efekt; `guarantee = lucky_*` için "LUCKY PAW!".

## Sorular (en fazla 3)
1. Rare ve altı türler 0 elmas (yalnızca 25 türde bir +2 taş). Uygun mu, yoksa tür başına küçük elmas mı?
2. Aksesuar kedi başına tavanı +%100 (×2). Daha yüksek (ör. ×3) istenir mi?
3. Ritim kutusu (her 12. kutu ≥ Rare) arayüzde gösterilsin mi ("3 boxes to a Rare!")? Olayda `guarantee = "rhythm"`.

## S5.5 Bağlılık paketi (kullanıcı: "dopamin için hepsini ekle"; takas sonraki güncelleme)
- Kombo (`Hooks`): art arda kutu (lure + 5 sn içinde) seri; seri başına +0.01 luck, en fazla +0.2 (event kategorisi).
- Sunucu duyurusu: Mythic+ kedi, Legendary+ pet → `announce` olayı.
- Şanslı Saat (`Events` `lucky_hour`): her saat :15–:25 luck +1.0. Etkinliklerin ortalama luck etkisi ×1.06 → ×1.22.
- Sunucu hedefi: saatlik sunucu kutu toplamı 500/2000/5000 → Cozy / Fancy / Royal + 5 elmas (`claimServerGift`).
- Çevrimdışı sürpriz: ≥ 1 sa yokluk → Cozy (%50), Fancy (%30) ya da 3 elmas.
- Kafe ziyareti hediyesi (günde 5 arkadaş, Cozy) ve vitrin (3 kedi); kayıt `data.social`.
- Sezon petleri: 14 günde bir dönen 4 pet (Legendary, +%30 / +0.2), sezonda 1/3000.
- Hedef çubukları `HudModel.goals`, yarın önizlemesi `HudModel.dailyPreview`.
- Mac işleri: `docs/tasarim/MAC-S5.md`.

## S5.6 Oynama süresi, Starter Paws peti, elmas dengesi
- `PlaytimeRewards`: oturum içi 1/3/5/10/15/20/25/30 dk basamakları (Star Treat, Cozy, mama, Fancy, iksir, az
  elmas: toplam 5). 30. dk ilk kez AUTO kalıcı (`data.claims` "auto_unlock"); sonraki oturumlarda 30. dk
  Royal + 5 elmas. Eylem `claimPlaytime { step }` (süre `ctx.session.joinedAt`'tan), `HudModel.playtime`.
- Starter Paws'a özel Scarf Kitten (Legendary, gelir +%40, luck +0.35; `Pets.PASS_PETS`): kutudan düşmez,
  pass sahibine ilk eylemde verilir ve takılır (`pet_found { pass = true }`).
- Elmas 1. hafta 617 → hedef ~400: Mythic 5→3, Secret 10→6, Divine 20→12, Celestial 30→20, Unique 50→40;
  30. seviyeden sonra seviye hediyesi her 3 seviyede bir.
