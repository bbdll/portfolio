---
name: turkce-sarki-sozu
description: Türkçe şarkı sözü ve rap yazımı. Yazmadan önce beş soru, Türkçeye özgü dil katmanı (redif ile gerçek kafiyeyi ayırmak, ünlü uyumuyla çok heceli kafiye, son hece vurgusu, hece sayımı, İngilizce karışımı), nakarat ve kıta yapısı, rap'te kafiye yoğunluğu ve punchline, sanatçı tarzı taklidi ve teslimden önce "yapay zekâ izi" kontrolü. Türkçe şarkı sözü, rap, trap, nakarat, kıta, kafiye, beat'e söz yazma, "X tarzı söz yaz" ya da var olan sözü düzeltme isteklerinde kullan. Lyrics, Turkish rap, şarkı sözü, nakarat, kafiye, punchline, ad-lib.
---

# Türkçe şarkı sözü

Bu skill'in işi, sözü "kimsenin seçim yapmadığı" metin olmaktan çıkarmak. Yapay zekânın yazdığı söz dilbilgisi olarak doğru, kafiyeli ve imgeli olur, ama her şarkıya uyar. Kulak onu bundan tanır. Aşağıdaki her kural bir seçim yapmaya zorlamak için var.

Temel kaynak, MIT lisanslı [jtydhr88/lyric-writing-skills](https://github.com/jtydhr88/lyric-writing-skills) paketi. Oradan beş fikir alındı: yazmadan önce beş soru, rap'te yoğunluk, kafiye düzenleri, simetri bozma ve teslimden önce yapay zekâ izi kontrolü. O paket de Paul Edwards'ın *How to Rap 1–2* ve Sheila Davis'in kitaplarına dayanıyor. Türkçe dil katmanı (§3) bu skill için yazıldı. Kaynak paketin Çince ve İngilizce bölümleri Türkçeye uygulanamıyor.

## 0. Hangi bölüm hangi iş için

| İş | Oku |
|---|---|
| Sıfırdan söz | §1 → §2 → §3 → (rap ise §5) → §7 |
| "X tarzı olsun" | ★ §2 önce, sonra §1 |
| Beat'e söz | §1, §3.4 hece sayımı, §5 |
| Var olan sözü düzelt | §7 kontrolü → bulunan maddeye göre ilgili bölüm |
| "Söz kötü/yapay olmuş" | §7, sonra §1'e geri dön |

## 1. Yazmadan önce beş soru

İlk satırı yazmadan beşini de cevapla. Kullanıcı vermediyse bariz olanı kendin seç. Yalnızca sonucu değiştiren tek bir şeyi sor.

| Soru | Ne ister | Yakaladığı hata |
|---|---|---|
| **Tür** | Dört türden biri: tavır (birine/bir şeye karşı tutum), durum (tek bir sahneye tepki), hikâye (olaylar ilerler), fikir (bir düşünceyi tekrar tekrar söyler) | Tür seçilmezse her kıta yeni olay ister ve şarkı hikâyeye kayar. **Varsayılan tavır ya da durumdur, hikâye değil.** Pop ve rap şarkılarının çoğu tavır şarkısıdır. |
| **Tek şey** | Şarkının söylediği tek cümle. "Hem… hem…" yasak. | İki şey söyleyen şarkı ikisini de söyleyemez. |
| **Kime** | Kime söyleniyor: sevgili, eski sevgili, hater, anne, kendi. | Muhatap yoksa ses tonu dağılır. |
| **Hangi an** | Ne zaman söyleniyor: gece 3, mesaj görüldü atıldığında, sahne arkasında. | An yoksa zaman ve bilgi miktarı rastgele olur. |
| **Sabit nesne** | Şarkı boyunca dönen, fotoğrafı çekilebilir tek bir nesne: zincir, telefon, araba anahtarı. Tavır şarkısında bunun yerine tek bir laf da olabilir. | Soyut kelime yığını. |

İkinci kıtanın birinciden neden farklı olduğunu söyleyebilmelisin. Hikâye şarkısında cevap "yeni bir şey oldu" olur. Diğer üç türde cevap "aynı şey, başka açıdan ya da daha ağır" olur.

## 2. Sanatçı tarzı ("D3 gibi olsun")

Tarz isteği **biçim** isteğidir, içerik isteği değil. Kullanıcının kendi hayatını şarkıya koyma. Kişisel detayı ancak kullanıcı verirse ya da açıkça isterse kullan. Bunu yapmak bu kullanıcıyla bir kez ters gitti: "Varşova, Java ödevi, makarna" satırları reddedildi.

Yazmadan önce tarzı şu altı eksende çözümle, sonra o kalıba yaz:

1. **Konu tipi:** flex, aşk/ayrılık, sokak, karanlık/yalnızlık, parti
2. **Kelime dağarcığı:** argo ("kanka", "bebek"), marka ve mekân adları, İngilizce kelime oranı
3. **Satır uzunluğu ve yoğunluk:** kısa, darbeli satırlar mı, uzun anlatı satırları mı
4. **Nakarat:** tekrar eden kanca kelime ("oyun oyun", "soğuk soğuk"), melodik ve uzatmalı mı
5. **Ad-lib:** "(yeah)", "(brr)", "(skrrt)", ve satır sonu kelimesinin ekosu "(dolu)"
6. **Duygu ısısı:** soğuk ve umursamaz mı, kırgın mı, öfkeli mi

**Kopyalama yasak.** Var olan şarkıdan satır, nakarat ya da belirgin bir kanca alma. Sanatçının adını, ekibinin adını ve imza ad-lib'ini kullanma. Tarzı taklit et, sözü taklit etme.

**Tür kalıpları serbest, ama sınırlı.** Flex şarkısında "ice", "deste" ya da "ekip" gibi kalıplar stilin parçasıdır, kalabilir. Ama her kıtada en az bir satır ya o kalıbı ters çevirsin ya da başka şarkıda olmayan somut bir detay eklesin.

## 3. Türkçe dil katmanı

İngilizce ya da Çince kurallarını Türkçeye doğrudan uygulama. Türkçe sondan eklemeli bir dil, ünlü uyumu var ve vurgu çoğunlukla son hecede. Bu üç özellik kafiyeyi ve prozodiyi kökten değiştirir.

### 3.1 ★ Redif ile kafiyeyi ayır

Türkçe satırlar çoğu zaman aynı ekle biter. Divan ve halk şiirinde bu ortak ek ya da kelimeye **redif** denir. **Redif tek başına kafiye değildir.**

| Satır sonları | Redif | Kafiye (rediften önceki ses) | Durum |
|---|---|---|---|
| gel**iyorum** / git**iyorum** | -iyorum | yok (l / t) | ✗ Zayıf. Sadece ek tekrarı, yapay zekâ izi. |
| b**ak**-tın / **aç**-tın | -tın | a (yarım kafiye) | ~ İdare eder |
| d**ost**-um / p**ost**-um | -um | ost (zengin kafiye) | ✓ Güçlü |
| y**alan** / s**oğan** | yok | -an (tam kafiye) | ✓ |

**Kafiye türleri (Türk şiiri terimleriyle):**
- **Yarım kafiye:** tek ses ortak (kar / dal)
- **Tam kafiye:** iki ses ortak (kar / dar)
- **Zengin kafiye:** üç ya da daha fazla ses ortak (yorgun / vurgun)
- **Cinaslı kafiye:** yazılışı aynı, anlamı farklı kelimeler (yüz = surat, yüz = 100, yüz- = yüzmek). Punchline için en güçlü malzeme bu.

**Kontrol:** Bütün satır sonlarını alt alta yaz, redifi sil ve geriye kalanlara bak. Kalanlar birbirine benzemiyorsa kafiye yok demektir.

### 3.2 Ünlü uyumuyla çok heceli kafiye

Türkçede ekler ünlü uyumuyla değişir (-dı/-di/-du/-dü), bu yüzden ünlü dizilerini eşlemek kolaydır. İngilizcedeki "multi" kafiyenin Türkçe karşılığı **ünlü dizisini eşlemektir**:

- "s**o**ğ**u**k s**o**ğ**u**k" / "**o**y**u**n **o**y**u**n" → o-u o-u
- "b**o**ş b**o**ş" / "k**o**k**u** k**o**k**u**" → o / o-u

Bütün blok kusursuz olmak zorunda değil. Bir hecede tam kafiye olsun, kalan hecelerde ünlüler uyuşsun, yeterli.

### 3.3 Vurgu ve melodi

- Türkçe kelime vurgusu genelde **son hecede** düşer: kitap**LAR**, gel**DİM**.
- **İstisnalar:** yer adları (**AN**kara, is**TAN**bul), olumsuzluk eki -me/-ma (vurgu ekten önceki hecede: **GEL**medim), -ken, -le, -mi, ve bazı zarflar (**Şİ**mdi, **YA**rın).
- **Melodik nakaratta** vurgulu hece ya güçlü vuruşa ya da en yüksek notaya denk gelsin. Vurgusuz bir heceyi uzun tutunca kelime yanlış duyulur ("geLİİİM" gibi).
- **Uzatılan hece için** açık ünlüler (a, e, o) daha iyi taşır. ı ve ü uzatılınca daralır ve autotune'da cızırdar. Nakaratın uzatılacak hecelerini açık ünlülü seç.

### 3.4 Hece sayımı

Türkçede her hecede tam bir ünlü vardır, yani **ünlüleri say**. Halk şiirinde hece ölçüsü 7'li, 8'li ve 11'li olur. Pop nakaratında da 7 ile 8 heceli satırlar doğal akar.

Rap'te önce **bir ölçüye kaç hece sığdığını** belirle (§5.1). Konuşma dilindeki kısaltmalar heceyi değiştirir, yazarken bunları işaretle:

- "diyorsun" (3 hece) → "diyon" (2)
- "geliyor" → "geliyo'"
- "bir" → "bi'"

### 3.5 İngilizce karışımı

İngilizce kelime katmak Türkçe trap'te normal ("game over", "skip", "fake"). Kural şu: kelime Türkçe cümlenin içinde ses olarak eriyorsa kalsın. Sadece kafiye tutsun diye girdiyse çıkar. Satırda ikiden fazla İngilizce kelime olursa anlaşılırlık düşer.

### 3.6 Argo ve özel isimler

- **Argo kontrolü:** Her argo kelime için "bu tarzın konuşanları bunu gerçekten diyor mu?" diye sor. Demiyorsa başka şarkıdan taşınmış demektir, çıkar.
- **Özel isim kontrolü:** Marka ya da semt adı (AF1, Range Rover, Kadıköy) iki üç hecede koca bir dünya anlatır. Ama sadece kafiye için girdiyse belli olur. Şunu sor: "Bu ismi çıkarınca satırda geriye ne kalıyor?"

## 4. Yapı

- **Nakarat 4 ya da 8 ölçü, kıta 16 ölçü** olur. Nakarat kıtadan daha basit, daha seyrek ve daha uzatmalıdır.
- **Kanca nakaratın ilk ya da son satırında** durur. Şarkının adı genelde kancadır.
- **Nakarat tekrarı normaldir.** İlk iki nakaratın aynı olması hata değil. Ama son nakarat ya 1–3 kelime değişsin ya da sonuna bir satır eklensin. Bütün nakaratı yeniden yazma.
- **Simetriyi boz.** Kıtalar aynı uzunlukta olmasın. Örneğin ikinci kıta 12 satır, birincisi 16 satır olabilir. Her satır aynı hece sayısında olmasın. Kafiye düzeni bütün şarkı boyunca aynı kalmasın. Bozduğun her yerin bir gerekçesi olsun, gerekçesiz bozma da en az simetri kadar mekaniktir.
- **Her şeyi çözme.** Yapay zekâ duyguyu baştan sona tamamlar: üzüntü, sonra kabulleniş, sonra iyi dilekler. Gerçek söz çoğu zaman acının içinde kalır. En az bir şey askıda kalsın.

## 5. Rap'e özel

### 5.1 Üç sayıyı önce belirle

| Sayı | Tipik değer |
|---|---|
| **Hece yoğunluğu** (bir ölçüde kaç hece) | 8–16 hece. 130–150 BPM'lik yarım tempo trap'te 8–12 hece rahat akar. |
| **Kafiye yoğunluğu** (bir ölçüde kaç kafiyeli hece) | 1–2: anlatı ve hikâye. 2–3: çoğu şarkı. 5 ve üstü: flex ya da battle. |
| **Anlaşılırlık hedefi** | Hikâye şarkısında ilk dinleyişte her şey anlaşılmalı. Flex şarkısında akış önce gelir. |

Bu üç sayı birbirine bağlı: yoğunluk arttıkça anlaşılırlık düşer. Bu bir seçim, ama bilerek yapılmalı. Ölçü başına kafiye sayısını sırayla yaz (örneğin 2, 3, 2, 5…). **Sayılar baştan sona aynıysa yazdığın şey şarkı değil alıştırmadır.**

### 5.2 Kafiye düzenleri

| Düzen | Ne zaman |
|---|---|
| **Beyit:** iki satır aynı kafiye | Başlangıç noktası, en yaygın düzen |
| **Çok satır:** 3–4 satır aynı kafiye | Teknik göstermek, akışa alan açmak |
| **Tek satır:** satır kendi içinde kafiyeli | Akışa çeşitlilik katmak |
| **İç kafiye:** satır ortasında kafiye | Daha konuşur gibi bir his, yoğunluğu ucuza artırmak |

Bütün şarkı tek bir düzenle yazılmasın.

### 5.3 Kafiye bulunamazsa ritimle bağla

İki satırın **hece sayısı ve vurgu yerleri** aynıysa kafiye zayıf olsa da kulak onları eşler. Zorla kafiye uydurmak yerine ritmi hizala. **Şarkının en önemli satırı kafiye için değiştirildiyse eski haline döndür, kafiyesiz kalsın.**

### 5.4 Punchline

Yapı: **hazırlık satırı + vuruş satırı.** Vuruş satırı ölçünün sonuna gelir. Test: satırı tek başına oku. Bağlamsız da çalışıyorsa punchline'dır. Açıklama gerektiriyorsa henüz sadece bir fikirdir. Cinaslı kafiye (§3.1) en iyi punchline malzemesidir.

Bir ölçüde birbiriyle ilgisiz ikiden fazla benzetme olmasın.

### 5.5 Kafiye hikâyeyi sürüklemesin

Önce satırda ne olacağına karar ver, sonra kafiye ara. Her satır için "bu satır söylenecek şey yüzünden mi var, yoksa kafiye tuttuğu için mi?" diye sor. Kafiye yüzünden var olan satır sayısı 4'ü geçmesin.

### 5.6 Ad-lib

Parantez içinde ver: "(yeah)", "(brr)", ya da satır sonu kelimesinin ekosu "(dolu)". Ad-lib sözün parçası değildir, ayrı bir track'e kaydedilir. Bunu kullanıcıya bir satırla söyle.

## 6. Çıktı biçimi

1. Bir satır: tür, tek şey ve tarz. Örnek: "Tavır, 'oyununa gelmem', D3 tarzı soğuk flex."
2. Söz: **[Nakarat]**, **[1. Kıta]** gibi bölüm etiketleriyle. Ad-lib'ler parantez içinde. Tekrarı "(2 kere)" diye belirt.
3. En fazla 2–3 satırlık kayıt notu: hangi heceler uzatılacak, ad-lib'ler ayrı track'e.

Uzun açıklama yazma. "Ne değişti" bölümünü sadece düzeltme isteklerinde ekle. Kullanıcının `no-ai-slop` tercihi açıklama metni için de geçerli.

## 7. Teslimden önce yapay zekâ izi kontrolü

Genel izlenimle karar verme, maddeleri tek tek işaretle. İşaretlenen madde 3 ya da daha fazlaysa düzelt.

| # | Belirti | Düzeltme |
|---|---|---|
| 1 | **İsimler soyut:** rüya, hayal, özgürlük, sonsuzluk, kader, ruh, umut, zaman, yalnızlık, karanlık, ışık, yol (mecaz olarak), yıldızlar | Fotoğrafı çekilebilir bir nesneyle değiştir (§1, sabit nesne) |
| 2 | **Hazır kalıplar:** "kalbim buz gibi", "yazılmış alnıma", "bu şehir benim", "sıfırdan geldik", "yarın herkes bilir adımı", "gece mavi", "ay şahit", "para gelir gider, önemli olan adam kalmak" | Tür kalıbıysa §2'deki kurala göre ters çevir. Değilse sil. |
| 3 | **Sadece redif var, kafiye yok** (§3.1) | Rediften önceki sesi eşle |
| 4 | **Simetri tam:** her kıta 4 satır, her satır aynı uzunlukta, her satır kafiyeli | §4'e göre boz |
| 5 | **Duygu tamamlanmış:** sonunda kabulleniş ya da ders çıkarma var | Bir şeyi askıda bırak |
| 6 | **Bakış açısı ve an yok** | §1'deki "kime" ve "hangi an" sorularını söze yerleştir |
| 7 | **Hep ilk akla gelen kafiye** seçilmiş (aşk/yaş, gel/sev) | İkinci ya da üçüncü adaya geç, ya da kafiyeyi satır ortasına taşı |
| 8 | **"Sen X'i sevdin, ben Y'yi" karşıtlık kalıbı** üst üste kullanılmış | En fazla bir kere |
| 9 | **Derin görünen bir kapanış satırı:** "Işıkları söndürdüm, kapıyı kapattım" gibi | Sil. Son somut satırda bitir. |
| 10 | **Son nakarat ilk nakaratla aynı ve sonuna ek yok** | 1–3 kelime değiştir |

**Son test:** Şarkının adını ve bütün özel isimleri çıkar. Sözü okuyan biri hangi somut şeyden bahsedildiğini söyleyebiliyor mu? Söyleyemiyorsa "tek şey" söze girmemiş, sadece senin aklında kalmış. §1'e geri dön.

## 8. Kapsam dışı

- **Beat, melodi, mix:** Bunlar müzik prodüksiyonunun işi. Bu skill'in işi değil.
- **Autotune ve efekt ayarı:** DAW'ın işi.
- **Var olan bir şarkının sözlerini çıkarmak ya da yeniden yazmak:** Telif nedeniyle yapma. Kısa bir alıntıyla stil analizi yapılabilir.
