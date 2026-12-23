# Selam (bulut) için çalışma rehberi

Kullanıcının kararı (2026-09-25): **Selam kodlar, Mac oturumu araştırır ve denetler (ONAY/RED)**.
Roblox Studio bu depoya bağlı Mac'te çalışır; Studio'ya ancak Mac erişebilir. Bu yüzden Selam
**saf Luau modülleri** yazar (Roblox API'si yok) ve bunları birim testleriyle kanıtlar. Mac,
onaylanan kodu Studio'ya alır, sunucu/istemci bağlantısını ve görsel kısmı yapar.

## Kurallar

1. **Dal:** her iş `selam/<konu>` dalında, `main`'e doğrudan itme yok. Bitince dalı it (push);
   Mac inceleyip ONAY verirse birleştirir. RED gelirse gerekçe `docs/DENETIM.md`'ye yazılır.
2. **Saf modül:** `src/shared/` altında; `game`, `workspace`, `Instance`, `Vector3`, `CFrame`,
   `task`, `os.clock` yok. Konum gibi veriler düz tablo (`{ x = 0, z = 0 }`). Zaman parametre
   olarak gelir (deterministik; aynı girdi → aynı çıktı).
3. **Stil:** `--!strict`, Türkçe yorumlar, mevcut dosyaların yoğunluğunda. Metinler oyunda İngilizce
   ve **sadece** `src/shared/Strings.luau` içinde (anahtar + `Strings.get`).
4. **Test:** her modülün `tests/<Ad>Spec.luau` dosyası olur ve `tests/run.luau` listesine eklenir.
   Çalıştırma: `lune run tests/run` (Lune: https://github.com/lune-org/lune/releases). Tüm testler
   geçmeden dal itilmez; çıktının son satırını (`[UK:BirimTest] N test, N geçti, 0 hata`) commit
   mesajına ekle.
5. **Kimlik sabitliği:** kedi, müşteri türü, görev, dekor kimlikleri silinmez ve yeniden
   adlandırılmaz; yeni kimlik listeleri için altın liste testi (`tests/*Golden.luau`) ekle.
6. **Ekonomi:** gelir tek fonksiyondan geçer; yeni bonuslar (bahşiş, sevme, dekor, dostluk) toplam
   çarpan tavanına tabidir. Bahşiş toplamı pasif gelirin %15–25'i civarında kalmalı (simülasyon testi).
7. **Yasaklar:** çalma/kilit mekaniği yok; Cash Robux'la satılmaz; hazır model yok.
8. Commit mesajı sonuna: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`

## Token tasarrufu (kullanıcı kararı, 2026-09-26)
- **Toplu itme:** Birkaç işi biriktir (ör. tasarım notu + önceki işin kodu) ve tek seferde it.
  Kullanıcıya tek bir kısa özet ver ("şu dallar hazır"). Mac hepsini tek seferde denetler.
- **Kısa notlar:** Tasarım notları kısa olsun. Sorular numaralı, en fazla 3–4 madde.
- **Uzun koşu** (`lune run tests/long`) yalnızca ekonomiyi etkileyen dallarda. Commit mesajına
  sadece `[UK:...]` özet satırlarını yaz.
- **Kısa oturum:** her büyük iş bitince yeni oturum aç ya da `/compact` kullan. Bağlam bu dosyada.

## Aşama S5: Elmas, Pati Ağacı (PoE2 tarzı), elmas aksesuarları (kullanıcı 2026-09-27) — ÖNCELİKLİ
Kullanıcı: "Index'ten bir şey açınca ve rebirth başına elmas para birimi; elmaslarla PoE2 tarzı yetenek ağacı;
yalnızca elmasla alınan özel aksesuarlar, ekstra çarpan versinler." Dal: `selam/elmas`. Mac denetler (ONAY/RED),
arayüzü (ağaç paneli, aksesuar görselleri) Mac yapar. Tasarım notu kısa: `docs/tasarim/Elmas.md`.

### S5.1 `Diamonds.luau`: elmas kazanımı
- `data.diamonds` (tam sayı, ≥ 0, `CafeSave` + reconcile). Cash ile ya da Robux'la **satılmaz**.
- Kaynaklar: (a) Index'te **yeni tür** açılınca nadirliğe göre (öneri: Common 1, Uncommon 1, Rare 2, Epic 3,
  Legendary 5, Mythic 8, Secret 12, Divine 20, Celestial 30, Unique 50); (b) her **rebirth** (öneri: 10 + 2 × rebirth
  sayısı). Otomatik satılan kedi türü Index'te yoksa önce Index'e girer (elmas kaybolmaz).
- Olaylar: `diamonds_changed { diamonds, delta, source }`; HudModel'e `diamonds`.
- Hedef zaman çizelgesi (EconomySim): ilk elmas ilk 2 dk, 1. saat ~25–40, R1 civarı ~120, 1. hafta ~400.

### S5.2 `PawTree.luau`: PoE2 tarzı pasif ağaç (eski seviye ağacının yerine)
- **Grafik**, dal değil: 150–220 düğüm, ortada `start`. Düğüm türleri: `small` (küçük sayı), `notable` (adlı,
  güçlü), `keystone` (kural değiştiren, artı + eksi; ör. "Catnip Frenzy: luck +0.6, income −20%"). Kümeler:
  Luck, Wealth, Speed, Care, Customers (bahşiş), Fusion, Mutation, Index. Her düğümde `x, y` (UI için, ±1000
  düzlem), `links` (komşular, iki yönlü tutarlı), `cost` (elmas: small 1, notable 3, keystone 6 öneri).
- Kural: düğüm yalnızca alınmış bir komşusu varsa alınır (start baştan alınmış). **Tek düğüm iadesi** (PoE2 gibi):
  ağaç kopmuyorsa (tüm alınanlar start'a bağlı kalıyorsa) iade; elmas geri gelir, bedeli Cash (gelirle ölçekli).
  Toplu sıfırlama: ücretsiz ilk kez, sonra Cash.
- Etkiler mevcut `Effects` alanlarına eklenir (luckSkill, incomeSkill, mutationSource, lureNodes, storage, slots,
  offlineHours, petBonus, tip, fuseBonusChance…) ve **tavanlara** tabidir (SELAM kural 6). Eski `Progression.SKILLS`
  kaldırılmaz (altın liste) ama artık öğrenilemez; eski kayıttaki düğümler elmas olarak iade (puan başına 1) ve
  seviye atlamaları Star Treat vermeye devam eder. Önerini tasarım notunda yaz (en fazla 3 soru).
- Güç dengesi: eşit ilerlemede yeni ağaç ≈ eski ağaç; EconomySim hedefleri (1. gün Legendary, R1 süresi) korunur
  (uzun koşu).
- Eylemler: `allocateNode { id }`, `refundNode { id }`, `resetTree {}`; Validate şemaları; altın liste testi
  (düğüm kimlikleri), bağlılık testi (her düğüm start'a ulaşır), iade kopukluk testi.

### S5.3 `Accessories.luau`: yalnızca elmasla alınan aksesuarlar
- 24–40 aksesuar (kimlik altın liste): yuva `head | face | neck | back`, nadirlik (Common…Legendary), elmas bedeli
  (öneri 5–150), çarpan: **giyen kedinin geliri** × (1 + bonus) (öneri +5 %…+60 %), bazılarında ek olarak luck ya da
  bahşiş. Kedi başına her yuvaya bir aksesuar; aksesuar kediden kediye taşınır, satılmaz; kedi satılınca
  aksesuar envantere döner. Aksesuar çarpanı ayrı bir katman ama gelir tavanına tabi.
- Mac için görsel tarif: her aksesuarda `style` (ör. "strawberry_beret", "star_glasses", "bell_collar",
  "angel_wings") ve renk; modeli Mac yapar (CatRig.attach).
- Eylemler: `buyAccessory { id }`, `equipAccessory { id, uid, slot }`, `unequipAccessory { uid, slot }`;
  kayıt: `data.accessories = { owned = { [id]: sayı }, worn = { [uid]: { [slot]: id } } }` + reconcile.
- Strings: düğüm ve aksesuar adları İngilizce, `Strings.luau`'da.

### S5.4 İlk saatler daha ödüllendirici (kullanıcı 2026-09-27)
- İlk 3 saatte "her 30–60 sn bir şey olur" ritmi (Onboarding/Tutorial/Quests/IndexRewards): ilk 10 dk'da en az
  3 yeni tür + 1 Rare garanti, ilk saatte Epic, 2–3. saatte Legendary şansı yükselen başlangıç luck'ı; seviye
  atlamalarında küçük hediye (Star Treat, hediye kutusu, elmas), ilk 5 görevde bol ödül, Index kilometre
  taşlarında elmas. Rebirth ve 1. hafta hedefleri bozulmasın (uzun koşu); `[UK:...]` satırlarında ilk 3 saat
  olay aralığı medyanı ve en uzun boşluk raporlansın (hedef: en uzun boşluk ≤ 45 sn).

### S5.6 Oynama süresi ödülleri, 30. dakikada AUTO, Starter Paws peti, uzun koşu ayarı (kullanıcı 2026-09-27)
Dal: `selam/oynama`. Kullanıcı: "AUTO oyunda 30 dakika durulunca verilsin, öncesine birkaç ödül yap, o kısmı tasarla;
Paw Starter'ı buffla, mesela yalnızca starter pack'e özel sağlam bir pet versin".
- `PlaytimeRewards.luau`: oturum içi oynama süresi basamakları (öneri 1, 3, 5, 10, 15, 20, 25, 30 dk): hediye kutusu,
  elmas, mama/luck iksiri, Star Treat; **30. dakika: AUTO kalıcı açılır** (`data.claims` "auto_unlock"; ilk kez).
  Sonraki oturumlarda 30. dakika büyük hediye (Royal + elmas). Oturum başlangıcı `ctx.session`; eylem
  `claimPlaytime { step }` (sunucu süreyi doğrular), HudModel `playtime` (sıradaki ödül, kalan sn, hazır mı).
  GameService `autoAllowed`: Starter Paws **ya da** `auto_unlock` **ya da** Rebirth 2.
- Starter Paws: yalnızca bu pakete özel güçlü pet (öneri: "Scarf Kitten" Legendary+ seviyesi, gelir +%40, luck +0.35;
  kutudan düşmez, satın alınca `data.pets.owned`'a girer ve otomatik takılır). `Passes` açıklaması ve Strings.
- Uzun koşu sapmaları (main 2c3f057, S5 sonrası): 1 sa Legendary 4.57 (hedef 2.25–3.75), ilk Cozy 6.1 dk (10–20),
  R2 R1+1.9 sa (+3–5), 1. hafta elmas 617 (~400). Kullanıcı ilk saatlerin cömert olmasını istiyor; hedefleri buna
  göre gerekçeli güncelle ya da ayarla (R2 süresi ve haftalık elmas düzelsin).

## Depo yapısı

| Yol | İçerik |
|---|---|
| `src/shared/` | Saf modüller (katalog, oranlar, boyut, görünüm hash'i, ekonomi…) — **Selam'ın alanı** |
| `src/visual/` | İstemci görselleri (CatRig, CatPoses, CatKit, CatAppearance) — Mac |
| `src/server/`, `src/client/` | Sunucu ve istemci betikleri — Mac (eski "Uzay Kaçakçıları" kodu Aşama A'da değişecek) |
| `tools/catmesh/` | Kedi mesh üretimi (SDF → OBJ → Studio Import) — Mac |
| `tests/` | Birim testleri (Lune) |
| `docs/ARASTIRMA.md` | Araştırma raporları (tasarım kararlarının kaynağı) |
| `docs/DENETIM.md` | Denetim şartları ve ONAY/RED kayıtları |

## İlk görevler (Aşama S1) — öncelik sırasıyla

### S1.1 `src/shared/CatBehavior.luau` — kafe kedisi davranış çizelgesi
Kedilerin kafede ne yaptığı sunucu saatine ve kimliğe bağlı **deterministik** bir fonksiyondur;
tüm oyuncular aynı şeyi görür, ağ trafiği yoktur.
- Girdi: kafe tohumu, kafedeki kedi kimlikleri, ilgi noktaları (POI: `{ id, kind, x, z, capacity }`),
  kafe sınırları, zaman `t` (sn).
- Çıktı (kedi başına): `{ state, poiId?, fromX, fromZ, toX, toZ, t0, t1 }`.
  `state` ∈ `sleep | loaf | sit | walk | groomFace | groomFlank | stretch | poi` (POI türüne göre:
  yastık/uyku, mama kabı/yeme, pencere/bakma, yumak/oynama, kutu/girme).
- Zaman bütçesi (araştırma): uyku %22 (40–120 sn; uyanınca %70 stretch), loaf %22 (15–45 sn),
  oturma+bakınma %18 (8–20 sn), yürüme %14 (3–8 sn, bir POI'ye varış), tımar %10 (6–12 sn),
  POI etkinliği %10, stretch %4.
- **Aynı anda en fazla %30 kedi yürür** (24 kedilik kafede 1 saatlik simülasyonda kontrol eden test).
- POI kapasitesi aşılmaz (iki kedi aynı mindere girmez); çakışma çözümü deterministik.
- Uzun `t` için (sunucu saati ~1.8e9) başa dönüp yinelemek yok: sabit uzunluklu bloklar
  (ör. 10 dk), blok sınırında kesintisiz konum.
- Testler: determinizm, dağılım (±%3), kapasite, eşzamanlı yürüyen oranı, blok sınırı sürekliliği.

### S1.2 `src/shared/CafeCustomers.luau` — insan olmayan müşteriler
- Türler (kimlik): `bunny, hedgehog, duckling, frog, bearcub, penguin`; nadir: `cloudspirit,
  mushroomfairy, moonowl`; ünlü VIP: `duchess_velvet` (tavşan). Kedi silüetine benzeyen tür yok.
- **Kafe Yıldızı 1–10**: memnuniyet ortalaması + dekor puanı + koleksiyon puanı → yıldız. Yıldız;
  gelme aralığını (20 sn → 10 sn), koltuk sayısını (4 → 12, dekorla) ve nadir tür şansını belirler.
- Akış (sn): varış 5 → sipariş ve servis penceresi 30 (sabır azalır, öfke yok, sadece bahşiş düşer)
  → yeme 20–40 (bu sırada 10–15 sn kedi ziyareti) → ödeme → çıkış 5. Toplam 60–90.
- Deterministik çizelge (kafe tohumu + oturum başlangıcı + `t`); sunucu servis isteğini
  `waitingAt(seat, t)` ile doğrular.
- **Müdavimler**: her türde 2–3 isimli müdavim (favori kedi ırkı + favori içecek), 1–5 kalp;
  kalp servis, favori eşleşmesi ve sevmeyle artar; 5 kalpte hediye.
- Bahşiş = taban × tür çarpanı × memnuniyet × (1 + kalp × 0.10); taban pasif gelirden türetilir,
  toplam bahşiş pasif gelirin %15–25'i (1 saatlik simülasyon testi).
- Etkileşimler (animasyon Mac'te): kucakta uyuma, sevme, bacağa sürtünme, oyuncak çubuğu,
  fotoğraf, atıştırmalık. Modül yalnızca hangi etkileşimin ne zaman olduğunu söyler.

### S1.3 `src/shared/Quests.luau` — günlük/haftalık görevler + başarımlar
- Günlük 3 görev (kullanıcı kimliği + gün numarasıyla deterministik), haftalık 3, başarım listesi.
- Olay tabanlı ilerleme (`quest:onEvent("box_opened", n)` gibi saf fonksiyonlar), ödüller
  (Cash değil: luck iksiri, mama, dekor parçası, rozet).
- Altın kimlik listesi testi.

Her biri için önce kısa bir tasarım notu (arayüz + test planı) yazıp commit'le; Mac ONAY verdikten
sonra uygulamaya geç.


### S1.6 `src/shared/Onboarding.luau`: yeni oyuncu dopamin döngüsü (S1.3'ten sonra)
Kaynak ve kurallar: `docs/ARASTIRMA.md` → "Yeni Oyuncu Dopamin Döngüsü" (kurallar 1–10).
- **Başlangıç garantileri:** kutu sayısına göre bir kerelik garanti tablosu. 1. kutu Uncommon,
  3. kutu aynı ırk, 5. kutu ≥ Rare, ilk Epic en geç 40. kutuda (hard). Doğal çıkış garantiyi
  tüketir. Boxes.open ile birleşme noktası: `Onboarding.forcedTier(state) → tier?` ve kullanılan
  bayraklar kayda (PlayerDataSchema'ya eklenecek alanlar Mac'te). Gösterim için
  `Onboarding.nextGuarantee(state)`.
- **Yeni Kedi Sever:** `Onboarding.beginnerLuck(playSeconds)`: 0 → ×2, 1800 sn → ×1, doğrusal.
  Boxes.effectiveLuck'a ayrı bir çarpan olarak girer ve ×25 tavanı içinde kalır.
- **Kayda değer olay sınıflaması:** `Onboarding.isNotable(event, history)`. Olaylar: yeni tür,
  nadirlik rekoru, ilk Fuse, seviye, görev, ilk 3 bahşiş, ilk yükseltme, rozet.
- **Simülasyon (EconomySimSpec'e ek):** oyuncu modeli bu garantileri ve başlangıç şansını
  kullansın. Rapor ve kontroller:
  - İlk ödül ≤ 15 sn.
  - 0–10. dk kayda değer olay aralığı: medyan ≤ 30 sn, en uzun boşluk ≤ 90 sn.
  - İlk Rare ≤ 2 dk.
  - İlk Epic ≤ 8 dk (%90).
  - 1. gün, 1. hafta ve 1. ay hedefleri hâlâ ±%25 içinde.
- Altın liste: garanti ve olay kimlikleri.


## Aşama S4: gece paketi (kullanıcı kararı, 2026-09-26; sabah toplu denetim)
S3'ten sonra sırayla. Hepsi saf, `--!strict`, Lune testli. Her iş kendi `selam/<konu>` dalında; sabah
hepsini birlikte denetleyeceğim. Takıldığın yerde karar ver, gerekçeyi commit mesajına yaz, devam et.

**Skill'ler (oturumunda varsa yükle; yoksa ilkelerine uy):**
- `roblox-dev:luau-strict-typing`: her modülde `--!strict`, açık tipler, `export type`.
- `roblox-dev:roblox-testing`: saf mantık tasarımı, deterministik testler, tohumlu rastgelelik.
- `roblox-dev:roblox-security`: istemciden gelen her argüman şüpheli (GameActions, Validate).
- `roblox-dev:roblox-datastores`: CafeSave şema sürümü ve göç kancaları (S4.8).
- `roblox-dev:roblox-performance`: kare başı çalışan kodda (S4.1) tablo üretimi yok, önbellek.
- `roblox-game`: tür (simulator/idle) en iyi uygulamaları, dopamin döngüsü.

### S4.1 `CatScene.luau`: kafe sahnesi (istemci animasyonu için saf çekirdek)
CatBehavior + CafeCustomers + Decor çıktısını birleştirir: `CatScene.frame(cafe, t) → { cats = { uid, x, z,
yaw, pose, blend }, customers = { … }, interactions = { … } }`. Mac bunu CatRig'e basar. Kare başı ayırma
yok (sonuç tablosu yeniden kullanılır), LOD için `CatScene.visibleSet(camPos, budget)`. Test: 24 kedi +
12 müşteri, 60 sn, kare başı < 0.2 ms (Lune), sonuç deterministik.

### S4.2 `Validate.luau`: uzak olay argüman doğrulayıcıları
Tip, aralık, NaN/inf, uzunluk, bilinen kimlik (kutu, yükseltme, dekor, pass). GameActions eylem şemaları
için tek kaynak: `Validate.action(raw) → action?, reason?`. Test: bozuk ve kötü niyetli girdiler.

### S4.3 `DailyReward.luau`: 7 günlük giriş takvimi
Sunucu UTC gününe göre seri; kaçırınca sıfırlanır ama 1 gün tolerans ("Grace Paw"). Ödüller: kutular,
Star Treat, 7. gün özel kedi süsü (kimlik). Saat hilesine karşı yalnızca sunucu zamanı. CafeSave'e alan
eklemesi sona.

### S4.4 `Achievements.luau`: rozetler ve başarımlar
Olaylardan (GameActions events) tetiklenir: ilk kutu, ilk Rare/Epic/…, 10/100/1000 kutu, ilk birleştirme,
Index %25/50/75/100, ilk rebirth, kafe basamağı, 100 müşteri. Kimlikler altın liste; Roblox rozet
ID eşlemesi Mac'te.

### S4.5 `IndexRewards.luau`: koleksiyon kilometre taşları
Basamak başına tamamlama ödülü (ör. tüm Common'lar → +%2 gelir, kalıcı; Income.MAX_INDEX_BONUS içinde)
ve toplam yüzde ödülleri. HudModel.index ile uyumlu.

### S4.6 `Leaderboard.luau`: haftalık Café Points (emek temelli)
RNG şansını dengeleyen puan: servis, sevme, görev, bahşiş, kutu değil. Hafta anahtarı UTC, sıfırlama,
hile sınırları (saatlik tavan). Denetim notu: gelir p90 medyanın ~4.5 katı, bu tablo bunu dengelemeli.

### S4.7 `Tutorial.luau`: ilk oturum rehberi (dopamin kuralları, ARASTIRMA "Yeni Oyuncu Dopamin Döngüsü")
Adım makinesi: ilk kutu → kediyi kafede gör → müşteriye servis → kediyi sev → ilk yükseltme → Index.
Her adım tek ipucu (arayüz kuralı: tek balon), atlanabilir, olaylarla ilerler. `Tutorial.hint(state)`.

### S4.8 CafeSave v1 sağlamlaştırma
S2/S3/S4 ile eklenen alanların hepsi sona, varsayılanlı; reconcile testleri; en kötü durum kayıt boyutu
yeniden ölçülsün (< 200 KB). `MIGRATIONS` kancası için örnek test (sahte v0 → v1).

### S4.9 `Toasts.luau`: ödül bildirimi kuyruğu
Aynı anda tek bildirim (arayüz kuralı), öncelik (Unique > Mythic > level up > görev > bahşiş), birleştirme
("+3 Rare"), süre. `Toasts.push(q, event)`, `Toasts.next(q, now)`.

### S4.10 Ekonomi raporu: pass'lerle adalet
GameActions + Passes ile uzun koşu: pass'siz, Starter Paws, 2× Cash, hepsi. 1 sa / 1 gün / 1 hafta
p10–p50–p90. Hedef: hepsi açıkken ilerleme hızı pass'siz medyanın en fazla ~2.5 katı. Sonuç
`docs/tasarim/ekonomi-rapor.md`.

## Aşama S3: oyun mantığının tamamı (kullanıcı kararı, 2026-09-26: "kodlamayı Selam bitirsin")
Hedef: sunucu sadece ince bir yapıştırıcı olsun. İstemci niyet bildirir → sunucu oran sınırı →
**saf modül kararı verir** → sunucu kaydeder ve çoğaltır. Bütün kurallar, hesaplar ve olaylar senin
modüllerinde, Lune testli. Mac yalnızca DataStore, RemoteEvent, çoğaltma ve görselleri yazar.

**Öncelik sırası (bütçe güncellemesi, 2026-09-26):** ŞART: S2.6 Roster → S3.1 → S3.2 → S3.3 → S3.4. Sonra S2.2 Decor →
S2.5 CafeTier. Bütçe kalırsa: S2.3, S2.4, S4.2, S4.9, S4.3. Diğer S4 işlerini Mac yapar. Uzun koşu yalnızca S3.1'de.
Her işi tasarım notu olmadan doğrudan yazabilirsin (tasarım bu bölümde). Birkaç işi biriktirip it, toplu
denetlerim.

### S3.1 `src/shared/GameActions.luau`: oyuncu eylemleri (çekirdek)
- `GameActions.apply(data: CafeSave.Data, action, ctx) → (ok: boolean, reason: string?, events: { Event })`.
  `data` yerinde değişir; `ok = false` ise hiç değişmez.
- `ctx`: `now` (sunucu saati), `random: () -> number`, `passes` (S3.3 etkileri), `event` (S2.4 aktif
  etkinlik), `friends` (sunucudaki arkadaş sayısı).
- **Eylemler** (alanlar tablo, `kind` ile):
  - `openBox { box }`:
    - Cezbetme süresi ve kutu yeri sayısı (`Boxes.lureTime`, `Boxes.spots`) sunucu zamanıyla uygulanır.
      Erken istek `"cooldown"`.
    - Fiyat ödenir, sonra `Onboarding.boxOptions` → `Boxes.open` (Unique `needsClaim` yolu dahil) →
      `Roster.add`.
    - Index, XP, görev olayları işlenir. Wish kutusu Star Treat ile açılır.
    - Kafe ve depo doluysa `"storage_full"` döner, askıya atma yok (DENETIM S2.1).
  - `buyUpgrade { id }`, `rebirth {}`, `respec {}`, `buyNode { id }` (Progression).
  - `buyCafeTier {}` (S2.5), `placeDecor { item, x, z, rot }`, `removeDecor { index }`, `buyDecor { item }`
    (S2.2).
  - `moveCat { uid, to = "cafe" | "storage" }` (Roster).
  - `petCat { uid }` (sevme: 30 sn, başkasının kedisi de olur; bu sayaç sunucu belleğinde, `ctx` ile).
  - `serveCustomer { seatId }` ve `claimTip { seatId }` (CafeCustomers; zaman penceresi doğrulaması).
  - `claimQuest { set, index }`, `claimOffline {}`.
- **Olaylar** (arayüz ve dopamin için): `box_opened { result, cat, placed, fused, newSpecies, guarantee }`,
  `cash_changed`, `level_up`, `quest_complete`, `rarity_record`, `upgrade_bought`, `rebirth`, `tier_up` …
  Onboarding.NOTABLE_EVENTS ile uyumlu olsun.
- Test: her eylemin başarılı ve reddedilen yolları, para asla negatif değil, Unique tek, deterministik
  (aynı tohum → aynı sonuç). PlayerModel simülasyonu artık GameActions üzerinden oynasın; hedefler aynı
  kalmalı (uzun koşu gerekir, ekonomiye dokunuyor).

### S3.2 `src/shared/IncomeTick.luau`: gelir adımı ve çevrimdışı kazanç
- `IncomeTick.step(data, dt, ctx) → (paid, events)`: kafe kedilerinden gelir (`Roster.cafeIncomeInputs`,
  Income bonusları: Index, yetenek, rebirth, dekor, arkadaş, sevme, pass'ler) + `Income.payout` kesri
  (`data.carry`).
- `IncomeTick.rate(data, ctx) → number`: HUD'daki "+X/s".
- `IncomeTick.offline(data, now, ctx) → amount` (Income.offline, lastSeen'den; tavan yetenekle).
- Sunucu bunu saniyede bir çağırır.

### S3.3 `src/shared/Passes.luau`: gamepass ve ürün etkileri (kararlar CLAUDE.md "Monetizasyon")
- Kimlikler altın liste: `starter_paws` (29 R$, yalnızca `firstJoin`'den itibaren 48 saat satın alınabilir;
  Scarf Kitten peti +%10 gelir, Auto Box, +0.25 luck), `lucky_paws` (129), `fast_paws` (79),
  `big_storage` (79), `vip` (199), `cafe_themes` (49), `double_cash` (149, pasif gelir ×2), treat ürünleri
  (15–39, geliştirici ürünü, süreli luck).
- Grup ödülü: `group_gift` (Group Kitty + 3 Fancy kutu, bir kez). Like ve favori için ödül YOK.
- API: `Passes.effects(owned: { [string]: boolean }, now, data) → { luck, incomeMult, lureMult, storage,
  autoBox, … }`, `Passes.canBuy(id, data, now)`, `Passes.starterRemaining(data, now)` (gerçek sayaç, sahte
  sıfırlama yok).
- Gerçek Roblox ID'leri Mac tarafında bir eşleme tablosunda olacak; sen sadece kimlik ve etkiyle çalış.
- Test: 48 saat penceresi, çarpanlar gelir ve luck tavanlarını aşmıyor (×2 Cash, B ≤ 3.0 zincirinin dışında
  son çarpan).

### S3.4 `src/shared/HudModel.luau`: arayüz veri modeli (saf)
- `HudModel.build(data, ctx) → { cash, rate, level, xpFrac, boxes = { {id, price, luck, affordable,
  locked} }, nextGuarantee, quests, eventTimer, starterOffer, spaCount }`. Metinler Strings'ten,
  sayılar Economy.format ile.
- Index sayfaları için `HudModel.index(data, page)`, depo listesi için `HudModel.storage(data, sort)`.
- Mac bunu doğrudan arayüze basar; mantık arayüzde olmaz.

## Aşama S2: entegrasyona hazırlık (sıra: S2.6 → S2.2 → S2.5 → S2.3 → S2.4)

Mac, S1 modüllerini Studio'da sunucu, istemci ve harita olarak birleştirecek. Bunun için kalan saf
parçalar aşağıda. Her biri önce tasarım notuyla başlar, tamamen saf olur ve altın listeli testleri
bulunur.

### S2.1 `src/shared/CafeSave.luau`: yeni oyuncu kaydı şeması (Kedi Kafe v1)
Eski `PlayerDataSchema` (Uzay Kaçakçıları v3) kullanılmayacak. Yeni store adı: `KediKafesi_Oyuncu_v1`.
- **Alanlar:** version, cash, carry (Income.payout kesri), firstJoin, playSeconds, lastSeen
  (çevrimdışı kazanç için), cats (örnek: `{ uid, catId, size, mutation, fuseLevel, friendship,
  slot? }`, depo = slot'u nil olanlar), index (görülen catId kümesi), boxState (Boxes),
  onboarding (Onboarding), progression (xp, nodes, upgrades, rebirths, respecs), quests (günlük
  set, haftalık set, starter, streak), achievements, cafe (star puanı girdileri, memnuniyet
  ortalaması, dekor yerleşimi), regulars (müdavim → kalp puanı, hediye bayrağı), buffs (mama vb.,
  bitiş zamanlarıyla), settings (azaltılmış hareket, tüm etiketler).
- **reconcile:**
  - Bozuk ya da eksik alanları onarır.
  - Bilinmeyen catId'leri ayrı bir "askı" listesine alır, silmez (kimlik sabitliği).
  - Tavanları uygular: 24 yuva, 150 depo, fuse ≤ 5.
  - NaN, negatif ve sonsuz değerleri temizler.
  - `isFromFuture` kontrolü yapar.
  - uid'ler benzersiz olur.
- Kural parametreleri dışarıdan gelir (eski şemadaki `Rules` gibi); katalog require edilmez.
- **Boyut testi:** en kötü durumda (150 depo + 24 yuva + 310 Index + tüm alanlar) JSON uzunluğu
  < 200 KB (DataStore sınırı 4 MB, ama küçük kalsın).

### S2.2 `src/shared/Decor.luau`: kafe dekoru = yükseltme (kullanıcı onaylı öneri)
Dekorlar kafeye yerleştirilen ve satın alınan parçalardır. Dört şeyi birden besler:
**CatBehavior POI'leri**, **CafeCustomers koltukları**, **Kafe Yıldızı dekor puanı** ve **gelir dekor
bonusu** (Income, ≤ +%60).
- **Katalog (altın liste), 15 parça:**
  - cushion, cat_bed, food_bowl, water_fountain, yarn_basket, cardboard_box, scratch_post
  - cat_tree_small (2 kat), cat_tree_tall (4 kat), window_perch, heater
  - table_2 (2 koltuk), table_4 (4 koltuk), counter_upgrade, jukebox
- **Her parçanın alanları:** fiyat, kilit (kafe yıldızı veya rebirth), POI türü ve kapasitesi,
  yükseklik (y), koltuk sayısı, dekor puanı, gelir bonusu, açtığı kedi davranışı.
- **Kafe ızgarası:** kafe zemini hücrelere bölünür (ör. 1 hücre = 2 × 2 stud).
  - `Decor.place(layout, itemId, cell, rotation)`: çakışma, sınır ve kapı yolu kontrolü yapar;
    kapıdan her koltuğa ve POI'ye yürünebilir bir yol kalmalı.
  - `Decor.toCafe(layout)` → CatBehavior için `pois` ve `obstacles`, CafeCustomers için `seats`,
    dekor puanı ve gelir bonusu.
- **Fiyat ve etki merdiveni:** simülasyona eklensin (dekor alımı oyuncu modelinde). Dekor puanı
  0–35 (yıldız formülü) ve gelir ≤ +%60 tavanları testle korunsun.
- **Varsayılan başlangıç kafesi:** 2 koltuk + 1 minder + 1 mama kabı (onboarding'de ilk müşteri
  20. sn'de oturabilsin).

### S2.3 `src/shared/CatCare.luau`: kedi bakımı ve dostluk (Windows araştırması A4)
- Kedilerin üstünde ara sıra istek balonu çıkar: mama, fırçalama, oyuncak.
  - Deterministik zamanlama: kedi uid'si + gerçek zaman pencereleri.
  - Kafe başına aynı anda en fazla 3 balon.
- İstek yerine getirilince dostluk XP'si gelir. Dostluk seviyesi 0–10 (Income.friendshipBonus'a
  gider).
- **Zorunlu değil:** yapılmazsa ceza yok, balon sessizce kaybolur (chill).
- Sevme (×1.25, 30 sn) ile bağlantılı; sunucu doğrulaması için `CatCare.requestAt(cat, t)`.

### S2.5 `src/shared/CafeTier.luau`: kafe basamakları (kullanıcı kararı, 2026-09-26)
- 10 basamak, nadirlik adları ve renkleriyle. Kimlikler altın liste: `corner` (Common), `cozy`,
  `garden`, `lavender`, `golden`, `sakura`, `moonlit`, `porcelain`, `aurora`, `pawsocks_dream`
  (Unique). Taslak tablosu: `docs/tasarim/arayuz-harita-v2.html` "Kafe basamakları".
- Cash ile satın alınır, **rebirth'te korunur** (dekor gibi). Her basamak bir sonrakinin ön
  şartıdır. Üst basamaklar (T7+) ayrıca rebirth ve Index şartı ister (taslak v2.2). Bedeller
  simülasyonla kalibre edilir. Tipik oyuncu için hedef süreler: T2 ≤ 5 dk,
  T3 ~20 dk, T4 ~1 sa, T5 ~3 sa, T6 ~10 sa, T7 ~20 sa, T8 ~40 sa, T9 ~80 sa. T10 100 saatin
  ötesinde (uzun koşuda ekstrapolasyonla raporla).
- **Basamak yıldızın yerini alır:** CafeCustomers'ta tür, menü, `maxSeats` (4, 6, 8, 8, 10, 10,
  12, …) ve VIP artık basamağa bağlı. `CafeCustomers.star` (memnuniyet + dekor) yalnızca puan
  olarak kalır ve bahşişi ile geliş aralığını etkiler. Decor kilitleri de basamağa geçer.
- Her basamak sabit bir gelir çarpanı vermez (B ≤ 3.0 tavanı korunur). Etkisi koltuk, müşteri
  türü ve bahşiş üzerinden gelir.
- API: `CafeTier.TIERS`, `CafeTier.cost(tier)`, `CafeTier.canUpgrade(cash, tier)`,
  `CafeTier.species(tier)`. CafeSave'in sonuna `cafe.tier` alanı eklenir (varsayılan 1).
- Test: altın liste; tür ve menü basamakla artar; 100 saatlik simülasyonda hedef süreler ±%25.

### S2.6 `src/shared/Roster.luau`: kedi ekleme, birleştirme ve kafe yerleşimi (ÖNCELİKLİ, 2026-09-26)
Mac oynanabilir sürümü kuruyor. Sunucunun kutu açılışında ihtiyaç duyduğu saf mantık bugün yalnızca
`tests/sim/PlayerModel.luau` içinde (addCat, catFromTier). Bunu CafeSave verisi üstünde çalışan saf bir
modüle taşı; simülasyon da bu modülü kullansın (tek gerçek kaynak).
- `Roster.catFromResult(result, random, sizeBoost?, forceCatId?) → { catId, size, mutation }`
  (CatCatalog.ofTier'den eşit seçim, CatSize.roll).
- `Roster.add(data, newCat, ctx) → (data, events)`. `ctx`: slots, capacity, now, random,
  fuseBonusChance. CafeSave.newCat ile ekler, sonra otomatik birleştirme: aynı `catId` ve
  `fuseLevel`'dan 3 kedi birleşir. Sonuçta en iyi mutasyon, `CatSize.merged` ve
  `Progression.fuseResultLevel` kullanılır; zincirleme birleşme olabilir. Yeni kediye yeni uid verilir,
  birleşenler silinir; yuva, varsa birleşenlerin kafe yuvasından devralınır. `events`: `placed` =
  cafe | storage | quarantine, `fused` = { uid, level }[], `newSpecies` (Index'te yoksa).
- **Otomatik en iyi yerleşim** (varsayılan açık, ayar ile kapanır): kafe doluysa ve yeni kedinin
  değeri kafedeki en düşük kediden yüksekse yer değiştirirler (en düşük depoya iner). Değer =
  `Income.catIncome` (katalog tabanı ile).
- `Roster.toCafe(data, uid, slots) → (data?, reason?)`, `Roster.toStorage(data, uid, capacity)`:
  arayüzdeki "Put in Café" ve "Go to Storage" düğmeleri için doğrulamalı taşıma.
- `Roster.cafeIncomeInputs(data) → { Income.CatIncomeInput }`: gelir hesabı için kafe kedileri.
- Testler: birleşme zinciri, uid benzersizliği, kapasite ve askı, otomatik yerleşim, aynı tohumla
  deterministiklik. Simülasyon hedefleri değişmemeli (normal koşu yeter; ekonomiye dokunmuyorsa uzun
  koşu gerekmez).

### S2.4 `src/shared/Events.luau`: zamanlı etkinlikler (ARASTIRMA §3)
- **Catnip Rain:** 30 dakikada bir, 3 dakika.
- **Cat Party:** her Cumartesi 1 saat, luck ×2 ve özel kutu.
- **Kutu Arabası:** 5 dakikada bir stok yenilenir; oyuncu başına sınırlı özel kutular.
- Hepsi **tüm sunucularda aynı saatte** olur: UTC ve deterministik zaman fonksiyonları.
- Etkinlik luck'ı Boxes'ın `event` kategorisine girer (tavan +2.0).
- API:
  - `Events.activeAt(t)`
  - `Events.nextStart(id, t)`
  - `Events.cartStock(t, seed)`
- Simülasyon: etkinliklerin 1. gün, hafta ve ay hedeflerine etkisi raporlansın; hedefler yine
  ±%25 içinde kalsın.
