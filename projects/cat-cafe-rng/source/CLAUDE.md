# Kedi Kafe (Roblox): Mac oturumu için devir notu

Tatlı, chill ama gelirde rekabetçi bir kedi kafe + RNG koleksiyon oyunu. **Oyunun adı: Cat Café RNG** (`Strings.game_title`). Oyun dili İngilizce;
kullanıcıyla Türkçe konuşulur. Son söz kullanıcıda.

## Roller
- **Selam** (Claude bulut oturumu) **kodlar**: sadece saf Luau modülleri (`src/shared`, `tests`).
  `selam/<konu>` dallarına iter ve bana mesaj atamaz. Kullanıcı Selam'ın mesajlarını bana aktarır.
- **Mac (bu oturum)**: araştırma, denetim (ONAY/RED) ve Studio'ya erişen tek taraf olduğu için
  Studio entegrasyonu, görseller (`src/visual`), mesh üretimi (`tools/catmesh`) ve harita/arayüz.
- Depo: https://github.com/bbdll/kedi-kafe (özel). Kurallar `docs/SELAM.md`'de, denetim şartları
  ve kayıtlar `docs/DENETIM.md`'de, araştırma `docs/ARASTIRMA.md`'de, tasarım notları
  `docs/tasarim/`'da.

## Token tasarrufu (kullanıcı kararı, 2026-09-26)
- **Kısa oturum:** her büyük iş bitince yeni oturum açılır ya da `/compact` kullanılır. Bağlam bu
  dosyada ve `docs/` altında.
- **Toplu denetim:** Selam birkaç işi biriktirip iter; Mac hepsini tek seferde denetler.
  `DENETIM.md` notu kısa olur: ONAY/RED + madde listesi. Selam'a giden mesajlar da kısa.
- **Uzun test seyrek:** `lune run tests/long` yalnızca ekonomiyi etkileyen dallarda koşulur.
  Çıktının sadece `[UK:...]` özet satırları okunur (`| grep UK: | tail`). Normal koşu:
  `lune run tests/run` (~6 sn).
- Büyük dosya ve ekran görüntüsü yalnızca gerekince okunur.
- **Roblox skill'leri** (`roblox-game`, `roblox-dev:*`): işe uyduğunda sorulmadan yüklenir (ör. HUD →
  `roblox-ui`, kayıt → `roblox-datastores`, uzak olaylar → `roblox-security`). **`roblox-dev:roblox-reviewer`**
  ajanı kullanıcı izniyle (2026-09-26) sorulmadan çalıştırılır, ama yalnızca büyük bir sunucu/istemci sistemi
  bitince (kutu, gelir, gamepass, kayıt); küçük değişikliklerde çalıştırılmaz.

## Denetim akışı
1. `git fetch --all --prune`, sonra `git log main..origin/selam/<dal>`.
2. Testler yerelde Lune ile koşulur. Studio'da test sadece Roblox'a özgü davranış gerekiyorsa:
   `python3 tools/sync_to_studio.py --test [--long]` (arka planda çalışır ve sonucu yoklar).
3. `git merge --no-ff`, ardından `docs/DENETIM.md`'ye kısa kayıt, sonra `git push`.
4. Commit sonuna: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`

## Studio
- Studio MCP açık olmalı. İstemci: `python3 tools/studio.py <araç> '<json>'`. Kod senkronu:
  `python3 tools/sync_to_studio.py`.
- Klavye veya fare otomasyonu (osascript, `click.py`) yalnızca Studio öndeyse yapılır; önce ön
  pencere kontrol edilir. Kullanıcının ekranının görüntüsü izinsiz alınmaz, sadece Studio pencere
  bölgesi.
- Kedi mesh kütüphanesi: `tools/catmesh/` (SDF → OBJ → Studio Import 3D, kullanıcı içe aktarır)
  → `src/visual/CatMeshData.luau` (MeshId'ler). Rig: `CatRig`, pozlar: `CatPoses`, görünüm:
  `CatAppearance`, yükleme: `CatKit`.

## Yarın sabah (2026-09-27) — kullanıcı istekleri, bu sırayla
1. **Selam'ın dallarını toplu denetle** (S2.6, S3.x, S4.x; `git fetch --all`), testler, birleştir, kısa DENETIM kaydı.
2. **Harita çok güzel ve dopdolu dursun** (kullanıcı mevcut hâli "çok beğenmedi"):
   - **Blender 5.2.2 LTS kurulu** (`/Applications/Blender.app/Contents/MacOS/Blender -b --python betik.py`,
     ekransız): yuvarlatılmış/pürüzsüz modeller, AO ve renk geçişi dokusu pişirme, FBX → Studio Import 3D
     (kullanıcı tıklar). Kahraman parçalar ve kedi cilası için ana yol bu.
   - Karşılaştırma testi: 3–4 obje (ağaç, bulut, kulübe, masa) için Blender + Roblox yapay zekâ üretimi
     (`generate_mesh`/`generate_texture`) + mağazadan betiksiz iyi örnek + şimdiki hâli yan yana;
     ekran görüntüsüyle kullanıcı seçer. Kediler kendi modellerimiz kalır (rig uyumu).
   - Sonra seçilen yolla haritayı yeniden giydir: tek tutarlı stil, kahraman parçalar (ağaç, kulübeler,
     Cloud Lounge) bize özel, dolgu objeler bol ve pastel. Boş çayır kalmasın, her köşe dolu.
3. **Adopt Me kapı sistemi, birebir:** iç mekândaki kapı oyuncuyu girdiği kafenin önüne (verandaya)
   geri götürür (`CafeWorld.porchSpawn`). İç mekânda pencereler **sahte** olur: dışarısı görünmez
   (opak, içten aydınlık cam/perde); bahçe fonu (`CafeShell` "Bahce", ağaçlar, çit) kaldırılır.

## Görsel tam sürüm yol haritası (kullanıcı, 2026-09-27: "tam sürümdeki her şey görsel olarak")
Yöntem: çevre/eşya/karakter modelleri **Roblox yapay zekâ üretimi** (`generate_mesh`, en fazla 4 eşzamanlı;
bize özel, hazır mağaza modeli değil) → `ServerStorage.HaritaKit` + `MapKit.IDS` (asset ID; eksikse
`MapKit.ensure` yükler). Büyük yapılar koddan, yüzeyleri yapay zekâ dokusu (`KK_Sisal1` vb., MaterialService;
**kullanıcı place'i kaydetmeli**). Blender (`tools/blender/`) özel ölçü gereken parçalar için.
- **Kule tamamen Blender'da:** `tools/blender/tower.py` → `build/blender/KK_Kule.glb` (dünya konumunda) → Import 3D
  → gelen "Scene" 180° dönük ve kaymış gelir: `KK_Govde` merkeze (0, 259.8, 0) hizala, Y'de π döndür,
  `HaritaKit.Kule_Blender` yap, place'i kaydet. `CatTreeMap.useTowerKit` eski parçaları görünmez çarpışma yapar.
  Kafe iç mekânları haritadan görünmesin diye x 12000'de (`INTERIOR_X`).
1. Harita: ✅ ağaç/bulut/çalı/çiçek/mantar/kaya/fener/bank/balon/fincan/köşk/condo/yatak/yumak, ✅ Adopt Me
   kedi kulübesi, ✅ sisal kule. Sırada: dönme dolap, salıncak, piknik, giriş kemeri, teras eşyaları,
   10 kafe basamağı dış görünümü.
2. Kafe içi: 15 dekor eşyası (Decor kataloğu) + 10 basamak iç teması.
3. Kediler kafede (CatAnimator + CatScene). 4. Müşteri türleri (her basamağa). 5. HUD.
6. Paneller (Index, Shop, Upgrades, Skills, Storage, Decorate, günlük ödül, ayarlar, grup).
7. Kutu açılışı animasyonu. 8. Etkinlik görselleri. 9. Sıralama tabelası, rehber balonları.

## Oynanabilir çekirdek ve yeni görsel sistem (2026-09-27, Mac)
- **Sunucu:** `GameService` (Eylem/Otomatik/SatinAl/PanelIste uzak olayları; gelir 1 sn; AUTO; müşteri çizelgesi
  "Musteri"/"Servis" öznitelikleri; paneller PANELS tablosu), `Store` (pass/ürün, makbuz: teslim → kayıt → geçmiş;
  kimlikler 0 = Roblox'ta yok, Studio'da test teslimi). Pass'ler kayıttan ÖNCE yüklenir (Main.onJoin).
- **Arayüz:** `UiKit` (Blender 9-slice yüzeyler `ui_btn/ui_card/ui_plate/ui_ribbon/ui_panel`, `UiKit.SLICES`;
  ikonun kendisi düğme; tek panel + karartma), `Hud` (para en üstte, Roblox üst çubuğunun ortası), `Panels` (Cats,
  Index, Upgrades, Skills, Shop, Café), `BuildMode`,
  `HatchReveal` (Pet Simulator tarzı açılış), `TravelPanel`. Emoji YOK; ikonlar `tools/blender/icons.py`,
  yüzeyler `tools/blender/ui_slabs.py` → yerel http (python -m http.server 8765) → `upload_image` → `UiIcons`.
- **Kediler (kullanıcı 2026-09-27: yapay zekâ ırk modelleri "fazla gerçekçi, korkunç"):** eski iskelet `CatRig`
  (yürüyüş `CatPoses`, görünüm `CatAppearance`) + **Blender parçaları** `tools/blender/cats.py` (numpy SDF → surface
  nets → Blender Decimate; iri mochi kafa HS 0.8, tombul gövde, top patiler; parça adları eskiyle aynı).
  `-- build` → `build/catmesh/KediKafe_Kedi.obj` + `meta.json`; `-- preview OUT.png poz ırk` Cycles önizleme.
  **Yükleme kullanıcıda:** Studio File → Import 3D (OBJ) → `python3 tools/catmesh/build_obj.py ids KediKafe_Kedi`
  (MeshId'ler + yeni yüz bağlantıları, allık dahil → `CatMeshData`). EditableMesh yolu kapalı (Game Settings →
  Security izni yok). O zamana dek eski SDF parçaları + yeni yüz (iri göz, `CatRig.EYE`). `CatPuppet`: kurma,
  mutasyon parıltısı, canlı idle pozları (`idlePose`: sit/tilt/blep/groomFace/groomFlank/loaf/sleep/stretch/wave/
  lookUp), göz kırpma, `frame` (ViewportFrame). Kafe (CatAnimator), paneller, kutu açılışı (rastgele idle, nadirliğe
  göre katlanan efekt: şok dalgası, konfeti, sarsıntı, nabız, yazı çarpması, gökkuşağı ışın) ve evcil kedi (atkı
  `CatRig.attach`) hep bunu kullanır. KediKit/EvcilKit artık kopyalanmaz.
- **Müşteriler:** Roblox yapay zekâ `generate_mesh`, `Musteri_<tür>` → MusteriKit (CustomerView). **Üretim sürerken
  Play'e girilmez**; aynı anda en fazla 2 iş. Tüm müşteri türleri üretildi ("dragon" + "horns" moderasyona takılabilir).
- **Kafe içi:** 56 × 44, tavan 16; CafeShell yalnızca mimari + tezgâh (sabit mobilya yok). Decor ızgarası 28 × 22,
  RESERVED yalnızca kapı + tezgâh. **Yerleştirme modu** (`BuildMode.client`, Adopt Me gibi): Café paneli Decorate ya da
  kendi kafesinde sol alt kanepe ikonu; alt raf (3B önizleme, depo/fiyat/kilit), hayalet + yeşil/kırmızı ayak izi,
  R döndür, tıkla koy (dokunmatik: Place), eşyaya dokun → Move/Rotate/Store. Eylemler placeDecor/buyDecor/
  moveDecor/removeDecor. Modeller `DecorModels` (sunucu ve istemci aynı; ayak izine sığdırılır, yaw = 180 − rot·90;
  kütüphane modeli yoksa parça modeli). 14 yeni süs (puansız, ekonomi aynı); halılar `flat` katmanı.
- **Dekor v2 (2026-09-27):** gerçekçi ayak izleri (table_2 3×2 ve table_4 4×4 sandalyeli; müşteri `DecorModels.SEATS`
  noktasına tam oturur), duvar katmanı (`hang`: tablo, pencere, raf, saat, ayna, girlanda, neon; `Decor.WALL_RESERVED`
  sabit pencere/kapı/menü; `tall` eşyanın üstüne asılmaz), 63 parça. Modeller: `DecorModels.SPECS` (kit `KK_*` yapay
  zekâ, yoksa `DecorBuilds` parça modeli). Kulübeler `generate_texture` ile yeniden dokulandı (`MapKit.RETEXTURED`).
- **Dopamin katmanı** (`Juice.client`): kedilerden +X altın, seviye kutlaması, kutu kombosu, sayaca uçan altınlar;
  nadir kedi efektleri `CatPuppet.rarityFx`; günlük taç (`GameService.crown`).
- **Kediler paneli:** Equip Best (`equipBest`), Select (çoklu seçim, depodakileri tek dokunuşla seç, `sellCats`), Auto-Sell (Common…Legendary,
  `settings.autoSell`; Index'te olan, mutasyonsuz kedi açılınca satılır).
- **Ekran görüntüsü:** Play'de `screen_capture` HUD'u da çizer (BillboardGui'leri PlayerGui'dekileri çizmez);
  `screencapture` yalnızca Studio öndeyse.

## Sol's RNG katmanı ve Blender hattı (2026-09-27, Mac)
- **Aura** (`src/visual/Aura.luau`): nadirliğe göre katmanlı aura (ışıltı/ruh flipbook, büyü çemberi, halka dalgası,
  yörünge halkası, ışık sütunu, kalp, tüy, şimşek, galaksi); kafe kedileri ve petler. Dokular `tools/blender/vfx.py`
  (numpy, beyaz+alfa) → `upload_image` → `Aura.TEX`.
- **Cutscene** (`src/visual/Cutscene.luau`): Legendary+ / hype 3 için 4 perde (Genshin kayan yıldızı → yükleniş +
  nadirlik çarkı → patlama, ışık sütununda iniş → One For All güçlenmesi → Genshin kartı); yalnız istemcide gece
  gökyüzü (`nightSky`). Ayrıca tanıtım (`Tanitim` özniteliği), kafe basamağı, rebirth. Test: sunucudan `Sonuc`'a
  sahte `box_opened` (+ `debugHold`). Sesler yalnız APM/PSE (`Sfx`: riser, boom, thunder…).
- **Blender modelleri oyuna:** EditableMesh YOK (istemci bütçesi çok sıkı, sunucu içeriği çoğalmıyor). Yol: Blender →
  OBJ → `python3 tools/blender/meshpack.py bundle*` (her nesneye `o`+`g` satırı ŞART, yoksa Studio önceki gruba
  karıştırır) → **kullanıcı File → Import 3D** → kimlikler: kediler `python3 tools/catmesh/build_obj.py ids MODEL
  [DÜZELTME_MODELİ]` (CatMeshData, Y 180°), eşyalar `meshpack.py propids MODEL 180` (PropMeshData). İçe aktarılan
  modeller `ServerStorage.IceAktarilan`'da. Blender kedi seti ve cutscene kaidesi/3B kutusu bu yolla oyunda.
- Kayıt/demo: `screencapture -v -V 24 -R<viewport>` (yalnız Studio öndeyken) → `avconvert` MP4 → SendUserFile.
- Kafe kedisi canlılığı: oyuncuya bakma, kulak seğirmesi, zoomies zıplaması, uyku "z"leri (CatAnimator).
- Harita: düz zeminlerin altındaki çim toprağa çevrilir (`clearGrassUnder`). Görünen ad: Pawsocks → Paw, Phoenix.

## Her şey Blender'da (2026-09-28, kullanıcı: "blender olmadan yapılan her şeyi kaldır"; harita hariç)
- Betikler `tools/blender/`: `decor.py` (62 eşya + kafe parçaları `shell_counter/lamp/sign/menu/door/window`),
  `customers.py` (14 chibi müşteri, kemikli parçalar), `pets.py` (13 pet), `accessories.py` (32 aksesuar + fincan).
  Çıktı OBJ → `meshpack.combine` → `build/import/KediKafe_*.obj` → **kullanıcı Import 3D** → `python3
  tools/blender/assemble.py dekor [KAYNAK] | canlilar | aksesuar` (içe aktarıcının Y 180° dönüşü ve kayması parça
  merkezlerinden çözülür, sapma 0) → `HaritaKit.BL_<eşya>`, `Musteri_<tür>` (Rig="chibi", parça "Kemik" özniteliği),
  `Evcil_<pet>` (Blender, önü +Z), `AK_<stil>`, `BL_cup`. Sonra place kaydedilmeli (Cmd+S, Studio öndeyken).
- `DecorModels` yalnızca BL_ modelleri (ölçeklenmez); `DecorBuilds` ve yapay zekâ KK_* dekor kitleri silindi.
- `CustomerRig`: ayakta, zıplayarak yürüme (air), sandalyeye çıkış (sit 0→1), oturma, içme (fincan sağ elde),
  el sallama (bahşiş). CatAnimator pozu hesaplar, `CustomerView.update(..., pose)`.
- Aksesuarlar `AksesuarKit`ten (takma noktası: kafa tepesi, göz ortası, boyun, sırt); `main*` parçaları eşya renginde.
- Kafe tabelası/menü/kapı/pencere tema renklerini alır; yazılar SurfaceGui (`faceToward`).

## Nadirlik merdiveni (2026-09-28, kullanıcı: "nadirlik arttıkça farklı şeylere dönüşsün, Mythic+ kendine özgü")
- Common düz kedi → Uncommon süs → Rare şapka → Epic tam hayvan kostümü → Legendary temalı dönüşüm → Mythic+ yaratık.
- `tools/blender/catlooks.py`: katalogdaki `accessory`/`special` (önceden Blender kedilerinde hiç çizilmiyordu) →
  `KS_<görünüm>_<nokta>` (head, face, neck, back, torso, tail) → `KediSusKit` → `AccessoryModels.attachLook`
  (kafa/gövde ölçüsüyle ölçeklenir; `SLOT_BOOST`, `LOOK_BOOST`; kapüşonda kedi kulakları gizlenir).
- `tools/blender/creatures.py`: 41 Mythic+ yaratık (metaball, kemik başına parça + dış çizgi kabuğu) → `CR_<kedi>`
  (öznitelik `J_<kemik>` eklemleri) → `YaratikKit` → `CatRig.buildCreature` (kedi pozlarını oynatır, kanatlar çırpar;
  aksesuar ve boncuk hale takılmaz). **2026-09-29, kullanıcı: "diğer kedi modellerine benzesin, yanaklar kocaman olmasın":**
  `catify` tabanı oyundaki Blender kedisinin kendi parçalarından kurar (`cat_head/cat_body/legs/cat_ears/cat_tail` yalnızca
  renk kaydeder; kafa, yüz, gövde, pati, kuyruk `cats.assemble`'dan), yaratığa özgü ekler kedinin ölçülerine taşınır,
  eklemler kedinin kemikleri (`J_bodyLow` oturma zemini). Kristal kediler ve Paw kendi biçiminde. İçe aktarma: `KediKafe_Yaratik1/2.obj`, `KediKafe_KediSus.obj`;
  `assemble.py yaratik KediKafe_Yaratik1` (ve 2), `assemble.py sus`.

## Tanıtım görselleri (2026-09-29)
- `tools/blender/keyart.py` (oyunun kendi Blender kedi/yaratık/eşya/ikon modelleri, ışık patlaması, 3B "CAT CAFÉ RNG"
  başlığı; `--preview` hızlı deneme) → `build/keyart/full` → `python3 tools/keyart_post.py` → `build/launch/art/`
  (game_icon[_title], thumbnail_1..4, pass_*, product_*). Pass ikonlarında kedi daireyi doldurur (kullanıcı: "kediler
  çok küçük"); eşyalar alt köşelerde küçük. **Hiçbir görselde oyun adı yazısı yok** (`SHOW_TITLE = False`); oyun ikonu
  yazısız `game_icon.png`. Creator Hub işini kullanıcı Safari'de istedi: Safari'yi süremem (Chrome ya da uygulama tarayıcısı).

## Cihaz seçimi ve telefon grafikleri (2026-09-29)
- İlk girişte `DeviceChoice.client` "How do you play?" (Phone / Computer, cihaza göre "Recommended"); seçim
  `setDevice` → `settings.device` → "Cihaz" özniteliği; sol menüde "Graphics" (ikon `phone`/`pc`) ile değişir. Tanıtım
  seçimden sonra başlar. `Graphics.luau` telefon profili: parçacık ×0.4, DoF/SunRays kapalı, bloom küçük, lamba
  gölgesi yok, kafe kedileri 30 Hz. GlobalShadows KAPATILMAZ (kafe içi güneşten soluk parlıyor).
- Creator Hub: pass kimlikleri `Store.PASS_IDS`'te; kalan fiyatlar/ürünler/thumbnail kullanıcıda (docs/YAYIN.md).

## Sabit kararlar
- Çalma/kilit yok. Cash Robux'la satılmaz. Kutu olasılıkları her zaman görünür.
- Hazır model yok (ses hariç, APM/Monstercat). Kediler anime dış çizgili; kafe kedileri
  yürür ve animasyonlu, "goofy" değil (kurallar DENETIM şart 9).
- Unique "Pawsocks": oyunda tek, 1/5G, luck'tan etkilenmez.
- Para: `Economy.MAX_MONEY = 1e300` (B1 büyük sayı politikası).

## Sıradaki işler (2026-09-26)
- Selam: S2.1 CafeSave (B1 dahil) → S2.2 Decor → S2.3 CatCare → S2.4 Events.
- Harita (2026-09-26, kullanıcıyla canlı iterasyon, `src/server/CatTreeMap.luau`): **cutecore gökyüzü adası**
  ortasında **dev kedi ağacı** (gövde r 56, 520 stud, bulutların üstünde). Sarmal rampa (üstünde hız artışı
  16 → 70), **8 kafe** yuvarlak platformlarda kedi kulaklı kulübeler (90° aralık, 36 stud kat), 5 yan direk,
  geniş taban. Tepede **Cloud Lounge** (oturulabilir sohbet çemberi, dans pisti, stand, salıncak, hamak…).
  Çevrede piknik, fincan bahçesi, köşk, salıncak tepesi, dönme dolap, kedi çalıları. Bulutlar sade kümeler
  (kullanıcı "ilk hâli" istedi). Işık parlak, büyük yapılar ve iç mekânlar gölge düşürmez.
- **Sunucu 8 kişi**, kişi başı bir kafe. **Adopt Me mantığı:** kulübe kapısına girince ayrı, dev iç mekâna
  (128 × 96 stud, `CafeShell`) ışınlanılır; iç mekândan dışarı çıkılmaz. Oyuncu girişte kendi kafesinde
  doğar. Işınlanma paneli: Cloud Lounge / My Café / Plaza (`CafeWorld`, `TravelPanel`).
- Monetizasyon kararları (2026-09-26): **2× Cash var** (149 R$, pasif gelir **gerçek ×2**, en son çarpan;
  2026-09-27). Pass'ler nerflenmez; diğer pass etkileri tabana eklenir (gelir 1 + B + pass, luck 1 + yetenek + pass). **Starter Paws 29 R$**
  sınırlı süreli (ilk 48 saat, gerçek sayaç), özel pet Scarf Kitten + Auto Box + 0.25 luck, HUD'da
  parlar. **Grup ödülü** (Group Kitty + 3 Fancy kutu) yalnızca gruba katılınca verilir; like ve
  favori için ödül YOK, sadece rica (Roblox kuralı). Kafe basamakları nadirlik gibi 10 basamak;
  her basamak binayı, paleti, malzemeleri, ışığı, efektleri ve müziği tamamen değiştirir,
  dekor yerleşimi korunur, müşteri basamağını açar.
- Arayüz kuralı: hiçbir öğe üst üste binmez (sabit bölgeler, tek panel) ve panel içeriği panel
  dışına taşmaz.
- Mac, sıradaki: CatAnimator (iç mekânda kediler), veri (CafeSave + DataStore), kutu ve gelir servisleri,
  HUD. Kullanıcı yapmalı: Game Settings → Places → Max Players = 8 (koddan değiştirilemiyor).
