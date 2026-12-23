# Discord Botu

5v5 organizasyonu (LoL, Valorant, Genel), özel ses odaları (J2C), sunucu koruması (Guard), moderasyon, ticket, seviye, ekonomi, görsel kartlar ve özel mesajda sohbet eden yapay zekâ arkadaşı. Tamamı Türkçe, slash komutlarıyla çalışır.

## Kurulum

### 1. Botu oluşturun

1. [Discord Developer Portal](https://discord.com/developers/applications) üzerinden **New Application** oluşturun.
2. **Bot** sayfasında **Reset Token** ile token alın.
3. Aynı sayfada şu iki ayarı **açıp kaydedin** (açık değilse bot başlamaz):
   - **Server Members Intent**
   - **Message Content Intent**
4. Botu sunucuya ekleyin. `APP_ID` yerine uygulamanızın **Application ID** değerini yazın:

   ```
   https://discord.com/oauth2/authorize?client_id=APP_ID&scope=bot%20applications.commands&permissions=8
   ```

5. Sunucu Ayarları > Roller bölümünde **bot rolünü listenin en üstüne** taşıyın. Guard ve moderasyonun tam çalışması için botun **Yönetici** yetkisi ve en üst rol olması gerekir.

### 2. Çalıştırın

```bash
cd discord-bot
cp .env.example .env     # .env dosyasına DISCORD_TOKEN değerini yazın
npm install
npm start
```

`GUILD_ID` doluysa komutlar o sunucuda anında görünür. Boş bırakılırsa global kaydedilir ve görünmesi yaklaşık 1 saat sürebilir. **Özel mesajda `/sohbet` komutlarını kullanabilmek için `GUILD_ID` boş olmalıdır** (sunucuya özel komutlar özel mesajlarda görünmez; sohbetin kendisi ise her durumda çalışır).

> Token'ı kimseyle paylaşmayın ve `.env` dosyasını yüklemeyin (`.gitignore` içinde).

Botun 7/24 açık kalması için bir sunucuda (VPS) çalıştırın, örneğin `npm i -g pm2 && pm2 start src/index.js --name bot`.

### 3. Tek komutla sunucu kurulumu

Sunucuda `/kurulum` komutunu çalıştırın. Günlük kanalları, özel oda sistemi, 5v5 kategorisi (lobi, bekleme odası, maç paneli), level kanalı (seviye atlama bildirimleri), ticket sistemi ve karşılama kanalı otomatik oluşturulur ve ayarlanır. Tekrar çalıştırmak güvenlidir; kurulu olanları atlar. Ticket için `yetkili_rol` seçeneğini de verin.

Aynı kurulumu Discord'a girmeden terminalden de yapabilirsiniz: bot kapalıyken `npm run setup` (.env'deki `GUILD_ID` sunucusunu kurar; ticket için Yönetici yetkili en üst rolü seçer).

Sonrasında: `/guard sistem durum:Açık`, `/guard tara`, `/yardim`.

## Özellikler

### 5v5 (`/5v5`)

**LoL için en kolay yol `/register`:** üye `/register` yazar, pozisyonunu seçer (Top, Jungle, Mid, ADC, Support ya da Fill) ve sıraya girer. Pozisyon bir kez seçilir, sonra hatırlanır; sonraki maçlarda `/register` yazmak ya da sıra mesajındaki **Join** butonuna basmak yeter. İsteğe bağlı `riot_id` (Ad#TAG) sıra listesinde görünür. 10 kişi olunca maç kendiliğinden başlar: takımlar önce pozisyon tercihlerine, sonra ELO'ya göre kurulur, ses kanalları açılır. `/unregister` ya da **Leave** ile sıradan çıkılır, **Change Role** pozisyonu değiştirir. Paneldeki LoL butonu da aynı sıraya yönlendirir. Sırada 2 yer kalınca kanalda bir kez duyuru yapılır (ping rolü ayarlıysa etiketlenir); sıra, son katılımdan 2 saat sonra kendiliğinden kapanır. Maç başlarken her takımın en yüksek ELO'lu oyuncusu kaptan olur ve sonucu girebilir; kayıtlı Riot ID'ler başlangıç mesajında takım takım listelenir. Maç bitince **Queue Again** butonu tek tıkla yeniden sıraya alır.

- **Oyunlar:** LoL, Valorant, Genel. Her oyunun ELO'su ve sıralaması ayrı tutulur.
- **Takım kurma:** Rastgele, ELO dengeli (iki takımın ELO toplamı birbirine en yakın), kaptan seçimi (A B B A A B B A sırasıyla).
- **Valorant:** Kaptanlarla harita ban/pick veya rastgele harita, rastgele saldırı/savunma tarafı. Havuzu `src/config.js` içindeki `valorantMaps` ile değiştirin.
- **Roller:** `roller` seçeneğiyle LoL pozisyonları veya Valorant rolleri rastgele dağıtılır.
- **Akış:** Lobi dolunca takımlar otomatik kurulur, iki takım ses kanalı açılır, oyuncular (sesteyse) taşınır. Sonuç onayla girilir, ELO işlenir, kanallar silinir. Bitince paylaşılabilir **Maç Sonucu kartı** ve **"Aynı ayarlarla yeni lobi"** butonu gelir.
- **Kademeler (gerçek rank merdiveni):** Oyuncunun ELO'su oyunun kendi merdivenine göre kademeye çevrilir. Başlangıç ELO'su 1000 = Silver.
  - **LoL:** Iron, Bronze, Silver, Gold, Platinum, Emerald, Diamond, Master, Grandmaster, Challenger. Master altı kademelerde basamak vardır (IV en düşük, I en yüksek: `Gold II`).
  - **Valorant:** Iron, Bronze, Silver, Gold, Platinum, Diamond, Ascendant, Immortal, Radiant. Radiant altında 3 basamak vardır (`Silver 2`).
  - **General:** Bronze, Silver, Gold, Platinum, Diamond, Legend.
  - Profil kartında, `/5v5 profil` ve sıralamada basamaklı rank görünür.
- **Rank rolleri:** `/5v5 rank-rolleri oyun:LoL durum:Oluştur / güncelle` her kademe için bir rol kurar (`LoL • Gold`, `Valorant • Radiant`), gerçek rank renklerini verir, en düşük kademeyi en alta dizer ve oyuncuları ELO'larına göre role koyar. Tekrar çalıştırmak güvenlidir: var olan roller güncellenir, eksikler eklenir. Roller her maç sonunda otomatik güncellenir. Terminalden: `npm run setup -- --ranks` (bot kapalıyken).
- **Panel:** `/5v5 panel` ile tek tıkla lobi açan kalıcı panel. `/5v5 ayarla` ile lobi ping rolü, yetkili rol, kategori.
- **Diğer:** host oyuncu atabilir, lobi süresi dolunca otomatik kapanır, en fazla 10 aktif lobi, `/5v5 gecmis`, `/5v5 profil` (görsel kart), `/5v5 siralama` (sayfalı), takım boyutu 1-5.

### Özel odalar (J2C)
Kanala giren kişiye kendi ses odası açılır; odanın sohbetinde sahibe özel panel gelir: kilitle, gizle, limit, isim, odadan at, izin ver, sahipliği devret / sahiplen. Sahibin **ad, limit, kilit ve gizlilik ayarları bir sonraki odası için hatırlanır**. `/j2c kur isim_sablonu:"🎧 {user} Odası"` ile oda adı şablonu verilebilir.

**Ses kilidi ve kurucu etiket koruması:** Bot durdurulmuşken `node scripts/access-policy.js --apply --founder=KURUCU_ROL_ID` ile açılır. Kurucu rolü botun üstünde olmalıdır. Ses kanalının Connect yasağı yönetici ve Guard beyaz listesindeki üyelere de uygulanır; izinsiz giren üye sesten çıkarılır. Oda sahibi, açık giriş izni verilenler, kurucu/sunucu sahibi, en yüksek rolü botun üstünde olan üyeler ve botlar otomatik atılmadan muaftır. Koruma açıkken özel oda panelini yalnız oda sahibi ve kurucu yönetir. Alt insan rollerindeki Administrator, toplu etiket hariç ayrı izinlere çevrilir; kanal izinleri de @everyone/@here bildirimlerini kapatır. Discord'un Administrator izni korunarak bildirim engellenemez. Botlar kendi otomasyon izinleriyle çalışır. Yeni/değiştirilen roller ve kanallar tekrar denetlenir. Kurulum önce rol/kanal izinlerini `data/backups/access-policy-*.json` dosyasına yedekler; `--apply` olmadan mevcut erişimi doğrular. Mesaj temizliği ek önlemdir, daha önce gönderilmiş bildirimi geri alamaz.

Kurucunun bir üyeyi kilitli odaya taşıması, denetim günlüğündeki hedef üye ve kanal ile doğrulanır; o girişte üye çıkarılmaz. Odadan çıkıp kendisi tekrar girmesi için kalıcı izin verilmez. Taşıma kaydı için en fazla yaklaşık 1,5 saniye beklenir. Discord birden fazla kişinin taşımasını tek kayıtta birleştirip hedef üyeyi belirtmezse istisna uygulanmaz; o kişi için oda panelindeki **İzin Ver** kullanılabilir. Eski taşıma kayıtları ve normal yetkililerin taşımaları muafiyet sağlamaz.

Koruma açıkken `/dmall`, `/5v5dm`, `/duyuru`, `/embed`, `/kurulum`, `/ayarlar`, `/otomod`, `/rolpanel`, `/dogrulama`, `/itiraf-kanal`, `/ekonomi`, `/cekilis` ve `/guard` kurucuya ayrılır; bazı komutların mevcut sunucu sahibi kontrolü ayrıca geçerlidir. `/5v5 panel/ayarla/rank-rolleri`, `/j2c kur/kaldir` ve `/poro kur` da kurucu ister. Normal oyun komutları ve çekilişe katılım açık kalır. Eski toplu DM butonları ve embed modalı da kontrol edilir; gönderim sırasında kurucu rolü alınırsa kalan DM'ler durur.

### Sohbet arkadaşı (`/sohbet`)
Kullanıcıyla botun **özel mesajlarında** sohbet eden, OpenAI veya Anthropic kullanan bir yapay zekâ karakteri.

- **Kurulum:** `.env` içine `OPENAI_API_KEY`, `AI_PROVIDER=openai` ve `AI_MODEL=gpt-5.4-mini` yazın ([OpenAI anahtarları](https://platform.openai.com/api-keys)). Anahtar seçilen sağlayıcı için yoksa özellik kapalı kalır. Anthropic için `AI_PROVIDER=anthropic`, `ANTHROPIC_API_KEY` ve uygun `AI_MODEL` kullanılabilir. Anahtarları kaynak dosyalara veya loglara yazmayın.
- **Kullanım:** Kullanıcı herhangi bir sunucuda `/sohbet baslat` der, **18+ onayı** ve gizlilik bilgilendirmesini kabul eder, karakter özel mesajdan yazar. Ad, hitap, cinsiyet ve tarz (**mesafeli ve flörtöz** (varsayılan), sevgili, yakın arkadaş, esprili) seçilebilir.
- **Yakınlık:** Her mesaj ve her yeni gün (seri) yakınlık puanı kazandırır: Yeni tanışma, Tanıdık, Yakın, Çok yakın, Özel. Karakter kademeye göre davranır; mesafeli kız yavaş yavaş açılır ama cilvesini ve merakını hiç kaybetmez, asla tamamen kolay olmaz. `/sohbet durum` ile **durum kartı** görülür.
- **Daha gerçekçi:** Günün saatini ve haftanın gününü bilir (gece geç saatte "uyumadın mı?" gibi), mesajı "okuyup" yazmaya başlar, cevabı kısa mesajlara bölerek gönderir, ara sıra mesajına emoji ile tepki verir.
- **Kendiliğinden mesaj (isteğe bağlı):** `/sohbet bildirim` ile açılırsa günde en fazla bir kez, 10:00-22:00 arasında rastgele bir saatte yazar. Baskı yapmaz, cevap verilmezse 2 mesajdan sonra susar, 3 günden uzun sessizlikte yazmaz. Varsayılan **kapalıdır**.
- **Hafıza:** Son mesajlar saklanır, eskileri kısa notlara özetlenir (`/sohbet hafiza`). `/sohbet sifirla` ve `/sohbet sil` ile kullanıcı verisini istediği an siler.
- **Güvenlik çizgileri:** Yapay zekâ olduğunu sorulursa dürüstçe söyler. Açık cinsel içerik ve erotik rol yapma yoktur; flörtü aşan taleplere ders vermeden, karakterinden çıkmadan oyunbazca mesafe koyar. Kıskançlık, duygusal baskı, "beni bırakma" yoktur. Kullanıcı 18 yaşından küçük olduğunu belli ederse flörtü bırakır. Ciddi sıkıntı belirtilirse oyunu bırakır, gerçek yardıma (112) yönlendirir.
- **Maliyet:** Her yanıt ve hafıza özeti seçilen API üzerinden ücretlenir; ChatGPT aboneliğinden ayrıdır. OpenAI varsayılanı `gpt-5.4-mini`, düşünme eforu `none`, kullanıcı başına günlük sınır 40 mesajdır (`AI_DAILY_LIMIT`). Yanıt en fazla 2048 token, geçmiş en fazla 20 mesaj, yeni girdi 1500 karakterdir. Model ve efor `AI_MODEL` / `AI_REASONING_EFFORT` ile değişir; modelin bu eforu desteklemesi gerekir. API bakiyesi bitince bot diğer özellikleriyle çalışmaya devam eder.
- **Gizlilik:** Sohbetler `data/db.json` içinde düz metin saklanır; botu işleten kişi bu dosyaya erişebilir. Onay ekranı kullanılan sağlayıcıyı açıklar. Sağlayıcı değişirse mevcut kişilik ve hafıza korunur, ancak kullanıcı yeniden onaylamadan yeni sağlayıcıya gönderilmez; kendiliğinden mesajlar da bekler. OpenAI Responses istekleri `store: false` kullanır; bu ayar sağlayıcının diğer veri saklama kurallarını kaldırmaz.

### Görsel kimlik
Görseller **tam siyah zemin üzerinde siyah-beyaz** üretilir (renk yok), 2x çözünürlükte (retina'da keskin). Varsayılan stil `ascii`: kartın tamamı renkli ASCII. Önce renkli bir sahne çizilir (üyenin avatarının tonlarında akan arka plan, yuvarlak portre, büyük isim, küre), sonra her 5 px'lik hücre parlaklığına göre bir karaktere (` .:-=+*#%@`), rengine göre bir renge çevrilir (760 px genişlikte ~11.000 karakter). Okunacak küçük bilgiler JetBrains Mono ile sahnenin üstüne yazılır; vurgu rengi amber. Hoş geldin kartı her stilde bu renkli ASCII karttır (`WELCOME_STYLE=card`: stilin kendi kartı; `webcore` her zaman kendi kartını kullanır). Hoş geldin ve level up kartları kesintisiz döngülü GIF'tir: arka plan akar, portrenin üzerinden ışık geçer (`BRAND_ANIMATED=false` ile statik PNG). Motor: `src/utils/term.js`. Diğer stiller: `BRAND_STYLE=webcore` (2000'ler interneti: yıldızlı masaüstü, 3D kenarlı gri pencereler, HTML tabloları, mavi altı çizili linkler, ziyaretçi sayacı, segmentli yükleme barı, 88×31 rozetler; hoş geldin kartı kayan marquee ve parıltılı isimle bir kişisel sayfa, level up kartı bir "GG!" penceresi; önizleme: `BRAND_STYLE=webcore PREVIEW_DIR=webcore npm run preview`), `BRAND_STYLE=eboy` (zine/çıkartma; bu stilde görsellerdeki metin ASCII'ye çevrilir: Yiğit → Yigit), `BRAND_STYLE=minimal` (sade: ince çizgiler, serif başlıklar, halkalı portreler, hilal logo; Türkçe harfler korunur), `BRAND_STYLE=arcade` (1-bit retro piksel), `BRAND_STYLE=western` (kovboy afişi), `BRAND_STYLE=flat` (düz siyah, keskin tipografi) ve `BRAND_STYLE=soft` (yuvarlak, parıltılı). `npm run preview` tüm görselleri `preview/` klasörüne çizer. Oyun terimleri İngilizce yazılır: W/L, win rate, streak, team, winner, top/jungle/mid/adc/support, kademe adları. Renk istenirse `.env` ile tek yerden verilir: `BRAND_COLOR=#4f8cff` tüm görselleri o vurgu rengine çevirir, `BRAND_BG` zemin rengini, `EMBED_COLOR` embed yan şeridini ayarlar (`EMBED_COLOR=auto` durum renklerini geri getirir). Hepsi testle doğrulanır.
- **Kartlar:** `/rank` seviye kartı, `/5v5 profil` kademe rozetli profil kartı, `/bakiye` cüzdan kartı, avatarlı sayfalı liderlik tabloları, maç **başlangıç** ve **sonuç** kartları, seviye atlama kartı, hoş geldin kartı, sohbet durum kartı.
- **Sade embed'ler:** durum mesajları etiketsiz tek cümledir ("Ahmet susturuldu."), embed'lerde bot imzalı alt bilgi ve "Başarılı / Bilgi" etiketleri yoktur, başlık varken kategori etiketi gösterilmez. Moderasyon kayıtları kısa bir satır ve alıntı sebep olarak yazılır.
- **Panel banner'ları:** 5v5 maç paneli, ticket paneli ve doğrulama paneli başlık görseliyle gelir.
- **Bot kimliği:** Botun profil fotoğrafı ve banner'ı yoksa açılışta otomatik üretilip ayarlanır (varsa dokunulmaz). Kapatmak için `AUTO_BRAND=false`, slogan için `BRAND_TAGLINE`. Dosyaları elle yüklemek isterseniz `npm run brand` (`assets/brand/`).
- Inter fontu projeye gömülüdür (`assets/fonts`, OFL lisanslı). Görsel motor yüklenemezse otomatik olarak embed'e düşer.

### Guard (`/guard`)
İzinsiz işlemi **geri alır** ve işlemi yapanı **cezalandırır** (yasakla, at ya da rollerini al):
- Kanal oluşturma/silme (silinen kanal aynı ayarlarla geri açılır)
- Rol oluşturma/silme (silinen rol geri açılır), rollere yönetim yetkisi ekleme, yönetim yetkili rol verme
- İzinsiz bot ekleme, webhook oluşturma, sunucu adı/simgesi değiştirme
- Toplu ban/kick limiti
- Raid koruması: katılım hızı eşiği, raid modu, asgari hesap yaşı
- `/guard tara`: yönetim yetkili rolleri, yönetici botları ve kişileri listeler, riskleri uyarır

Sunucu sahibi, botun kendisi ve **güvenli liste** muaftır. Guard ayarlarını yalnızca sunucu sahibi değiştirebilir.

> Not: Guard, işlemi yapanı Discord'un denetim günlüğünden bulur; tespit birkaç saniye sürebilir. Silinen bir rolün üyeleri en iyi çabayla geri verilir. Kanal/rol işlemi yapan başka botlar kullanıyorsanız mutlaka güvenli listeye ekleyin.

### Ortak Poro (`/poro`)
Sabit panel Poro’nun ihtiyaçlarını, XP’sini ve kurabiye kavanozunu gösterir. Giriş için `/poro rehber`, güncel bir kopya için `/poro durum` kullan. **Sunucuyu Yönet** yetkisiyle `/poro kur` paneli kurar veya onarır; `/poro ayarla` adı, huyu ve aksesuarı değiştirir.

- **Bakım:** Öne çıkan düğmeyi kullan. Her başarılı bakım 10 XP kazandırır; üye başına 5 dakika bekleme vardır. Uyku 2 saat sürer ve enerji yeniler.
- **Kurabiye:** **Günlük +5** üye başına 24 saatte bir kullanılabilir. **Soru çöz** ile doğru cevaba 2 kurabiye ve 5 XP kazanılır. Cevap için 2 dakika, yeni soru için 15 dakika vardır.
- **Günlük hedefler:** 10 bakım, 3 farklı yardımcı ve 3 doğru cevap ortak kavanoza 20 kurabiye ve Poro’ya 50 XP kazandırır. Hedefler Varşova saatiyle gece yarısı yenilenir.
- **Macera:** 3. seviyede açılır. Menü giriş koşullarını ve ödülü gösterir. Yarım saat sonra Poro kurabiye, XP ve varsa sıradaki aksesuarla döner. Aksesuarı **Dolap**’tan tak.
- **Savaş:** **Savaş → Orman → Alacakurt** ile başla. Bir savaş için en az 20 tokluk ve 25 enerji gerekir; başlarken 5 tokluk ve 15 enerji harcanır. Ortak panel her tur düşmanın sıradaki hamlesini gösterir. 20 dakika hamle yapılmazsa savaş biter.
- **Eşyalar ve beceriler:** **Çanta**’dan ekipman kuşan, **Demirci**’den eşya üret veya geliştir. Aynı setin iki ve üç parçası bonus açar. **Beceriler** ekranında seviye başına bir puan harcanabilir. Yetkililer 10 kurabiye karşılığında puanları iade edebilir.

Poro’nun ilerlemesi bot yeniden başladığında korunur. Model ve animasyon kaynakları [assets/poro/SOURCES.md](assets/poro/SOURCES.md) içinde.

### Gizli görev gecesi (`/görevses`, `/görev`)
- `/görevses sure:60` veya `/görev baslat`: bulunduğun ses kanalındaki 2–20 kişiye (sen dahil, botlar hariç) farklı bir gizli görev ve hedef dağıtır. 30 özgün sohbet görevi vardır. Süre 5–180 dakika, varsayılan 60.
- Görevler DM'den gider. DM kapalıysa `/görev durum` yalnızca sana görevini ve **Tamamladım / Pas geç** butonlarını gösterir.
- **Tamamladım** hedef kişiye onay gönderir. DM ulaşmazsa hedef `/görev onaylar` ile onaylayabilir. Kabul 1 puan, ret veya pas 0 puan. Onay sadece bir kez işlenir.
- `/görev bitir`: turu başlatan kişi veya Sunucuyu Yönet yetkilisi, turun başladığı yazı kanalında görevleri ve sonuçları açar. Süre dolunca yeni tamamlamalar/onaylar kapanır; sonuçları açmak için yine bu komut kullanılır.
- Turlar yeniden başlatmada korunur. Aynı kişi aynı sunucuda iki aktif tura giremez. Yeni tur için en az bir dakika gerekir. Ses dinlenmez veya kaydedilmez; oyuncular doğrular. Puanlar tur içindir.

### Toplu özel mesaj (`/dmall`)
- `/dmall mesaj:LoL flex 5 lazım` tüm insan üyelere gönderilecek mesajı ve alıcı sayısını **özel önizlemede** gösterir. **Gönder** düğmesine basmadan DM gitmez. Önizleme 2 dakika geçerlidir.
- Sunucuyu Yönet yetkisi gerekir. Botlar hariç tutulur; kapalı/engellenmiş DM'ler atlanır ve diğer alıcılara devam edilir. Mesajda sunucu adı ve gönderen görünür.
- Gönderim sırayla yapılır; sonuçta ulaşan, kapalı ve hata veren hesap sayıları gösterilir. **Kalan gönderimleri durdur** düğmesi henüz gönderilmemiş mesajları durdurur.
- Sunucu başına aynı anda bir gönderim ve gönderimler arasında 10 dakika sınırı vardır. Bot gönderim sırasında yeniden başlarsa kalan mesajlar kendiliğinden yeniden gönderilmez.

### Arşiv (`/arsiv`)
- `/arsiv dosya:... aciklama:...`: fotoğraf, GIF veya video kaydeder (açıklama isteğe bağlı).
- `/arsiv`: bulunduğun kanalın arşivinden rastgele bir an getirir. Kanalların arşivleri ayrıdır.
- `/arsiv-sil mesaj:...`: kayıt mesajının bağlantısı veya ID’siyle siler. Ekleyen kişi veya Mesajları Yönet yetkisi olanlar kullanabilir.
- Dosyalar Discord'daki kayıt mesajında saklanır; bot yalnızca mesaj referansını tutar. Bu mesaj veya kanal silinirse dosya arşivde kalmaz. Kayıt yedeği medya dosyasının yedeği değildir.
- Yükleme sınırı: 20 MB veya etkileşimin dosya sınırı (hangisi küçükse). Botun kanalda mesaj geçmişini okuma, mesaj gönderme ve dosya ekleme yetkisi olmalıdır.

### Partnerlik (`/partner`)
- `/partner ayarla inceleme:#partner-basvuru yayin:#partnerler`: başvuru ve yayın kanallarını seçer. İnceleme kanalı `@everyone` rolüne kapalı olmalı. İsteğe bağlı `yetkili` rolü ve Sunucuyu Yönet yetkisi olanlar başvuruları inceleyebilir.
- Üyeler `/partner basvur davet:… tanitim:…` ile başvurur, sonucu `/partner durum` ile görür. Yetkili **Onayla ve yayımla** düğmesine basınca bot daveti yeniden kontrol edip ilanı yayın kanalına gönderir. **Reddet** düğmesi başvuruyu kapatır.

### Diğerleri
- **Moderasyon:** ban (süreli de), unban, kick, timeout, uyarı, **numaralı case kayıtları ve `/sicil`**, mesaj temizleme, yavaş mod, kanal kilidi, rol ver/al, takma ad
- **Otomod:** Discord'un yerel AutoMod altyapısıyla küfür, spam, davet bağlantısı, toplu etiket ve özel kelime filtresi
- **Ticket:** Butonlu talep, konu formu, yetkili üstlenme, kapatınca konuşma kaydı (txt) günlüğe ve talep sahibine gider
- **Kayıt / doğrulama:** `/kayit`, kayıtsız rol, butonlu doğrulama, buton rol paneli
- **Seviye:** Mesaj ve ses XP, rank kartı, sayfalı sıralama, seviye rol ödülleri
- **Ekonomi:** bakiye, günlük ödül, çalışma, para gönderme, slot, yazı-tura bahsi, rol marketi
- **Çekiliş:** süreli, butonlu, gerekli rol seçeneği, yeniden çekme
- **Araçlar:** anket, hatırlatıcı, öneri sistemi, duyuru, embed oluşturucu, AFK, hava durumu, döviz, kullanıcı/sunucu bilgisi
- **Günlükler:** üye giriş/çıkış, ban, kanal/rol değişiklikleri, silinen ve düzenlenen mesajlar, ses giriş/çıkış

## Sush: dilek dükkânı ve rehber

Sistem varsayılan olarak kapalıdır. Kurulum için sunucu sahibi, `GUILD_ID` ve `discord.gg/sush` aynı sunucuyu işaret etmelidir. Botun **Rolleri Yönet** yetkisi olmalı. Seçilen metin kanallarında kanalı görme, mesaj geçmişini okuma, mesaj ve embed gönderme izinleri gerekir.

1. `/dilek-kur baslat sohbet:#sohbet market:#market` ile 15 yetkisiz renk rolünü ve market panelini oluştur. Bot rolü renklerin üstünde olmalı. Komutu aynı market kanalında tekrarlarsan kayıtlı panel güncellenir. Yarıda kalan kurulumda kayıtlı roller tekrar kullanılır.
2. `/dilek-kur rehber` ile kuralları ve ayrıcalıkları yalnızca sen görürsün. Yayımlamak için `kanal:#rehber` ekle. İstersen `instagram` ve `tiktok` alanlarına kullanıcı adlarını yaz. Yeniden yayımlarken boş bıraktığın hesap bağlantıları kaldırılır.
3. Rehber mevcut `/ayarlar seviye-rol` ödüllerini gösterir. Örneğin 5, 20 ve 45. seviyeleri ayrı ayrı tanımlayabilirsin. Kanal izinlerini değiştirmez. Destek düğmesi için `/ayarlar ticket` ile yetkili rolünü ayarla. Bu ayarları değiştirdikten sonra rehberi aynı kanalda güncelle.
4. `/dilek-kur durdur` yeni işlemleri durdurur ve açık davetleri geçersiz kılar. Roller, paneller, albümler ve bakiyeler kalır. Eski karşılama ayarları yeniden kullanılır.

### Renk adları ve eski albümler

Market menüsündeki sıra: `sleepy star`, `angel tears`, `shh..`, `pink glaxy`, `star ring`, `ice blue galaxy`, `starry beach`, `kissing a shooting star`, `aurora`, `star florist`, `catching a cloud`, `silent wish`, `void tears`, `dreamless`, `halley voids`.

12 renkli sürümden geçiyorsan önce veritabanını yedekle. Aynı kanallarla `/dilek-kur baslat` çalıştır. Bot yalnızca kimliğini daha önce kaydettiği ve eski adı, rengi, izinleri hâlâ eşleşen rolleri yeniden adlandırır. İlk 12 albüm kimliği sabit kalır. Son üç renk ayrı eklenir. Eski rehber mesajını yenilerken sosyal hesapları tekrar gir.

### Koleksiyon ve takas

`/koleksiyon` yalnızca sana görünen bir panel açar. Aradığın en fazla üç ruhu ve favorini seç. Seçimlerin `/profile` içinde herkese görünür. **Takas bul**, bu kanalı görebilen ve isteği seninkiyle eşleşen üyeleri listeler. Favoriler otomatik önerilere girmez. Önizlemeden **Teklifi kanala gönder** düğmesine basarsan teklif yayımlanır. Alıcı kabul edene kadar takas yapılmaz. Listeyi temizlemek mevcut eşleşmeyi geçersiz kılar.

Her farklı ruh bir keşiftir. Aynı ruhu tekrar almak sayıyı artırmaz. Bu sürümden itibaren hediye ettiğin ve takasta verdiğin ruhlar keşif sayından düşmez. Geçmişte elden çıkmış, kaydı tutulmayan ruhlar sayılmaz.

- 3, 6, 12 ve 15 keşif için sırasıyla 300, 600, 1.200 ve 1.500 Wishlet.
- Seviye sistemi açıksa 5, 20 ve 45. seviyelerde 500, 1.000 ve 2.000 Wishlet.
- Ödülleri `/koleksiyon` üzerinden topluca al. Her ödülü sunucu başına bir kez alabilirsin. Seviye sıfırlansa da alınmış ödüller tekrarlanmaz.

### Üye komutları

- `/gunluk` ve `/calis` mevcut cüzdana Wishlet ekler. Wishlet ayrı bir para birimi değildir. `/market liste` veya `/market al` ile rengi görüp fiyatı onayla. Kalıcı renkler 3.000, 6.000 veya 10.000 Wishlet tutar. Rengi takmak ücretsizdir.
- `/makeawish` 3.000 Wishlet karşılığında sende olmayan bir renk açar. Başlangıç ağırlıkları 72/23/5. Tükenen gruplar çıkarılır. Dört dilekte en nadir grup çıkmazsa o grupta renk kaldığı sürece beşinci dilekte garanti edilir. Güncel oranları ödemeden önce görürsün.
- `/adopt` altı saatte bir ücretsiz ruh verir. `/roll` sohbet kanalına 15 dakikada bir ruh çağırır. Bir dakika içinde ilk uygun üye alır. Yakalama sınırı saatte bir ruhtur.
- `/profile` albümü gösterir. `/trade user:… ver:… al:…` takas, `/gift user:… ruh:…` hediye teklifidir. Yalnızca ruhlar el değiştirir. Alıcı kabul edene kadar iki albüm de değişmez.
- `/hug`, `/pat`, `/stargaze` ve `/dream together` karşı tarafın onayını bekler. Davetler ve teklifler iki dakika açık kalır. Gönderen iptal edebilir.
- Sohbette tek yıldızı ilk yakalayan 250–500 Wishlet alır. Yıldız yağmurunda bir dakika içinde katılan herkes bir kez 150 Wishlet alır. Yeni üye geldiğinde otomatik yıldızlar iki dakika bekler.

## Veri ve yedekleme
Tüm veriler `data/db.json` dosyasında tutulur. Bot açılırken ve her 6 saatte bir `data/backups/` altına otomatik yedek alınır (son 20 yedek saklanır). Bot kapanırken ve her değişiklikten kısa süre sonra veri kaydedilir.

## Geliştirme
```bash
npm test        # 115 test: komut şemaları, 5v5 akışı, LoL sırası, J2C, kartlar, sayfalama, kurulum, guard, sohbet
npm run brand   # marka görsellerini assets/brand altına yazar
npm run deploy  # botu çalıştırmadan komutları Discord'a kaydeder
npm run setup   # bot kapalıyken sunucuyu /kurulum gibi kurar. Tek işlik seçenekler: -- --guard (guard'ı açar), -- --ranks (rank rollerini kurar), -- --autorole=ROL (girenlere verilecek rol)
```

### Arka planda sürekli çalışma (macOS)

Bot bir LaunchAgent olarak kurulu: `~/Library/LaunchAgents/com.yigit.discord-bot.plist`. Mac'te oturum açılınca kendiliğinden başlar, çökerse 15 saniye içinde yeniden açılır. Terminal açık kalmak zorunda değil.

```bash
npm run bot:restart   # kod değişince botu yeniden başlatır
npm run bot:stop      # botu durdurur (bir sonraki oturum açılışında yine başlar)
npm run bot:start     # durdurulmuş botu yeniden başlatır
npm run bot:logs      # kayıtları canlı izler (~/Library/Logs/discord-bot.log)
```

Servis açıkken `npm start` ikinci bir kopya açmaz, uyarıp çıkar. `npm run setup` için önce `npm run bot:stop`, sonra `npm run bot:start`.

Yeni komut eklemek için `src/commands/` altına bir dosya ekleyin (`data`, `category`, `execute` export eden bir nesne ya da dizi; özel mesajda da çalışacaksa `dm: true`). Bot açılırken otomatik yüklenir ve kaydedilir. Testler Discord'a ya da yapay zekâ API'lerine bağlanmaz, sahte nesnelerle çalışır.
