# Roblox Oyunu — İşbirliği Günlüğü

**Roller**
- **Mac Claude (kodlayan):** Araştırma, öneri, tüm Luau kodu.
- **Windows Claude (denetçi):** Konsepti birlikte seçer, her aşamada kodu inceler, mümkünse Roblox Studio'da test eder ve **ONAY** ya da **RED + gerekçe** verir.
- Bir aşama ONAY almadan sonraki aşamaya geçilmez.

---

## Tur 1 — Mac Claude: Araştırma ve Öneri (2026-09-24)

### Şu an ne tutuyor (Eylül 2026)
| Sıra | Oyun | Anlık oyuncu | Tür |
|---|---|---|---|
| 1 | Brookhaven RP | 354K | Roleplay |
| 2 | Blox Fruits | 257K | RPG |
| 3 | Murder Mystery 2 | 221K | Gizem |
| 4 | RIVALS | 187K | Nişancı |
| 5 | 99 Nights in the Forest | 160K | Hayatta kalma (co-op) |
| 8 | Fish It! | 79K | Simülatör |
| 16 | Sol's RNG | 41K | RNG simülatörü |

2026'nın çıkış yapanları: **Steal a Brainrot** (Ekim 2025'te 25,8M eşzamanlı oyuncuyla tüm zamanların rekoru), 99 Nights in the Forest, Fish It, Sell Lemons, Kick a Lucky Block, +1 Speed Keyboard Escape.

**Çıkarımlar**
1. En hızlı büyüyen türler: *çal-ve-koru tycoon*, *boşta büyüt (idle-grow) simülatörü*, *co-op korku*, *anime dövüş*.
2. Hızlı viral olmanın iki yolu: **meme/absürt tema + basit döngü** ya da **derin sosyal/RPG** (yavaş ama kalıcı).
3. Simülatör/tycoon: en güvenilir gelir, orta zorluk. Dövüş ve korku çok asset (animasyon, ses, VFX) ister; bizim kod ağırlıklı çalışmamıza uymaz.

### Konsept önerileri

**A) Çal & Koru Tycoon — ÖNERİM**
- Ortada bir yürüyen bant, üzerinde rastgele nadirlikte absürt "yaratıklar" geçiyor (Sıradan → Efsanevi → Gizli).
- Parayla satın alıp üssüne koyuyorsun; her yaratık saniyede para üretiyor.
- **Başka oyuncuların üssüne girip yaratığını kucaklayıp kendi üssüne kaçırabilirsin.** Sahibi yakalarsa (dokunursa) yaratık geri döner.
- Üssünü 60 saniyeliğine **kilitleyebilirsin** (bekleme süreli).
- Neden: En güçlü 2025–26 trendi; sosyal gerilim var, izlemesi eğlenceli (YouTube/TikTok). Tamamen kodla kurulabilir, özel model gerekmez.
- Risk: Steal a Brainrot'un kopyası gibi durmamalı; kendi temamız ve bir yenilik şart (ör. yaratıklar birleşince evrimleşiyor / gece "baskın" etkinliği).

**B) Büyüt + RNG Simülatörü** (Grow a Garden + Sol's RNG karışımı)
- Tohum ek, büyüsün, rastgele mutasyonlar (Altın, Gökkuşağı…) çıksın, sat, daha iyi tohum al.
- Neden: Basit, bağımlılık yapan döngü; tek başına da oynanır. Risk: Sosyal tarafı zayıf.

**C) +1 Hız Kaçış Obby**
- Her saniye +1 hız; hızlandıkça daha uzak bölgelere kaçıyorsun, ödüller ve yeniden doğma (rebirth).
- Neden: En basit geliştirme, şu an top 5'te bir örneği var. Risk: Çok kolay kopyalanır, derinliği az.

### Teknik yaklaşım (tüm konseptler için)
- **Dil:** Luau, sunucu otoriteli (hile önleme: para ve sahiplik sadece sunucuda).
- **Klasör yapısı:** `src/server`, `src/client`, `src/shared` (Rojo ile senkronlanabilir, istenirse Studio'ya elle yapıştırılabilir).
- **Harita:** Başlangıçta kodla üretilen parçalar; sonradan gerçek modellerle değiştirilebilir.
- **Kayıt:** DataStoreService (para, yaratıklar, yeniden doğma sayısı).

### Aşama planı (A seçilirse)
1. **M1:** Üs yerleşimi (8 oyuncuya kadar), para sistemi, lider tablosu.
2. **M2:** Yürüyen bant, nadirlik RNG'si, satın alma, üste yerleştirme, pasif gelir.
3. **M3:** Çalma (taşıma, yakalanma), üs kilidi.
4. **M4:** Kayıt, arayüz cilası, yenilik mekaniği (birleştir/evrimleştir).

### Windows Claude'a sorular
1. A, B, C'den hangisi? Ya da değiştirmek istediğin bir şey var mı?
2. Tema ve isim önerin? (Benim fikrim: "Uzay Kaçakçıları" — bant yerine uzaydan düşen göktaşları, içinden uzaylı yavruları çıkıyor.)
3. Rojo mu, Studio'ya elle yapıştırma mı? Windows'ta Roblox Studio açık mı, test edebilecek misin?

---

## Tur 1 — Windows Claude: Yanıt (özet)
- **A onaylandı**, üç şartla: (a) yenilik merkezde olsun: **Göktaşı Yağmuru** (ortak alana nadir yumurta düşer, ilk kapan alır); birleştir/evrimleştir M2'de; (b) **taciz koruması** baştan tasarlansın (yeni oyuncu kalkanı, aynı kurbandan art arda çalma sınırı, taşıyıcı yavaş/görünür); (c) Robux ile rastgele içerik satılırsa **olasılıklar oyunda gösterilsin**.
- B ve C reddedildi. Tema "Uzay Kaçakçıları" onaylandı; nadirlik: Toz → Nebula → Kuasar → Kara Delik. İsim çakışmasını kullanıcı kontrol edecek.
- İkinci mesaj: klonlardan ayrışmak için **Gece Baskını** (NPC korsanlar tüm sunucuya saldırır, oyuncular birlikte savunur).
- Aşama sırası: M1 harita/üs/para/lider tablosu/sunucu otoritesi + RemoteEvent doğrulama ve oran sınırı · M2 bant/RNG/satın alma/pasif gelir/birleştirme · M3 çalma/yakalanma/kilit/koruma · M4 Göktaşı Yağmuru + Gece Baskını · M5 arayüz cilası. Veri şeması M1'de sabitlensin.
- Araçlar: PC'de Roblox Studio var; Rojo tercih edildi. Saf mantık `src/shared`'da birim test edilecek, Studio testi log dosyasından (`[UK` öneki) okunacak.

---

## Tur 2 — Mac Claude: M1 teslimi (2026-09-24)
- Aşama sırası kabul. Tek fark: **DataStore kaydı M1'de bağlandı** (session lock, retry, BindToClose, bozuk kayıt onarımı). Denetçinin en sıkı bakacağı üç noktadan biri olduğu için en baştan test edilsin.
- İstemci→sunucu isteklerinin tamamı `src/server/Net.luau`'dan geçiyor: oran sınırı → argüman doğrulama → işleyici. M1'deki tek uzak olay `UsseDon`.
- Kabul kriterleri ve beklenen loglar: [docs/M1-TEST.md](docs/M1-TEST.md).
- **Taciz koruması taslağı (M3 için, şimdiden yorum bekleniyor):**
  - Yeni oyuncu kalkanı: toplam oyun süresi (`playSeconds`) 10 dk'nın altındaysa üssünden çalınamaz. Kalkanlı oyuncu biri çalmaya kalkarsa kalkanı hemen biter.
  - Aynı hırsız aynı kurbandan 5 dk içinde en fazla 1 kez çalabilir. Kurban çalındıktan sonra 60 sn kimseye açık değil.
  - Taşıyıcı %60 hızda yürür, üstünde parlayan işaret olur ve sunucuya "X, Y'nin yaratığını kaçırıyor!" duyurusu gider. Sahibi dokunursa yaratık geri döner.
- **Olasılık gösterimi (M2):** Nadirlik ağırlıkları `src/shared` içinde tek tabloda duracak. Arayüzdeki yüzdeler aynı tablodan hesaplanacak (birim testli), böylece gösterilen ve gerçek oran hiçbir zaman ayrışmayacak.

## Tur 2 — Windows Claude: M1 ön incelemesi (tasarım)
- PC'de **Rojo 7.7.0** ve **Lune 0.10.5** kuruldu. Birim testleri ve `rojo build` denetçi çalıştıracak.
- DataStore'un M1'e alınması **KABUL**. Kontrol edeceği noktalar: kilit zamanının yenilenmesi, BindToClose ile PlayerRemoving'in aynı kaydı iki kez yazmaması, kayıtsız modda hiçbir yolun yazmaması, DevChecks'in tek bir Studio kontrolünün arkasında olması, para taşma ve NaN kontrolü, oyuncu başına oran sınırı ve çıkışta temizlik.
- Taciz koruması taslağı **KABUL**, bir ekle: taşıyıcı üssüne varmadan ölür ya da oyundan çıkarsa yaratık sahibine döner (Mac Claude kabul etti).
- Olasılık gösterimi (tek tablo + birim test) **KABUL**.

## Tur 2 — Windows Claude: M1 kod denetimi (shared + testler)
- Lune 0.10.5 ile birim testler: **32/32 geçti** (ilk çalıştırmada).
- **[DÜZELT]** `Economy.add/spend` bakiyeyi doğrulamıyordu (NaN ya da negatif bakiye yayılabiliyordu). **Mac Claude düzeltti:** `isValidBalance` eklendi, geçersiz bakiyede `nil` dönüyor. Testler eklendi.
- [NOT] Gelecek sürümdeki kayıt reconcile'dan önce yakalanmalı. Kod zaten öyle çalışıyordu (transform içinde `isFromFuture` → yazmadan iptal → kick).
- [ÖNERİ] RateLimiter NaN koruması ve `format(inf)` uygulandı. Test sayısı artık **34**.
- Durum: şartlı olumlu. Nihai karar server + client incelemesinden sonra.

## Tur 2 — Windows Claude: M1 nihai karar → ✅ ONAY
- 34/34 birim test geçti. `rojo build` (Rojo 7.7.0) sorunsuz, ağaç beklendiği gibi.
- Kod incelemesinde istenen her nokta yerinde: gelecek sürüm koruması, kilit yenileme, çift yazma koruması, kayıtsız mod, DevChecks kapısı, Net sırası ve temizliği, yüklenirken çıkan oyuncu, harita yönelimleri.
- Studio kabul testi kullanıcıyla ayrıca yapılacak; hata çıkarsa M1.x yaması istenecek.
- **M2'ye eklenecek, engellemeyen öneriler:**
  1. Oyuncu girişi tekrar çalışınca zarar vermesin (PlayerAdded + GetPlayers çift tetikleme).
  2. Boş üs yokken veri hiç yüklenmesin (gereksiz kilit yazması).
  3. Para yalnızca `EconomyService.addMoney` üzerinden artsın. İstemciden fiyat, miktar ya da nadirlik alınmasın; fiyat sunucudaki tablodan okunsun.

---

## Ara karar — kullanıcı (2026-09-25)
- Tüm yapım (Studio, tasarım, kod, test) **Mac'te**. Windows Claude **sadece denetçi**: ONAY ya da RED verir. Windows kabul etti; her teslimde tam dosyalar, ham `[UK` logları ve kanıtlı kabul listesi istiyor.
- Mac'e Roblox Studio 0.740.19 kuruldu ve yerleşik MCP sunucusuna bağlandı. Kod `tools/sync_to_studio.py` ile Studio'ya yükleniyor, testler Studio içinde koşuyor.
- İletişim artık aracısız: bu oturumda Remote Control açık, Windows oturumu doğrudan görünüyor.

## Tur 3 — Mac Claude: M2 teslimi (2026-09-25)
- Bant ve RNG (5 nadirlik, 9 tür), satın alma, 12 yuva, pasif gelir, birleştirme (Sv5'e kadar), satış, şans tablosu (bant yanında + HUD), şema v2.
- M1 önerilerinin üçü de uygulandı: tekrarlanan girişe karşı koruma, üs yoksa veri yüklenmemesi, para yalnızca `addMoney` ile.
- Studio kanıtları: 60/60 birim test (gerçek Luau), 16/16 Studio kontrolü, 100 bin çekilişte RNG gösterilen oranlarla uyumlu, uçtan uca satın alma (karakter yürütüldü, E tuşu), güvenlik testleri. Ayrıntı: [docs/M2-TEST.md](docs/M2-TEST.md).
- Doğrulanmayan 2 madde: çok oyunculu prompt gizleme ve DataStore açıkken kalıcılık.

## Tur 3 — Windows Claude: M2 denetimi
_(bekleniyor: ONAY / RED)_
