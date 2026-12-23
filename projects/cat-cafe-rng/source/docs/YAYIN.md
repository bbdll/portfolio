# Yayın rehberi (kullanıcının Roblox'ta yapacakları)

Kod tarafı yayına hazır; aşağıdakiler yalnızca Creator Hub / Studio ayarlarından yapılabiliyor. Kimlikleri
(pass/ürün/grup) bana ilettiğinde `src/server/Store.luau`'ya yazıp senkronlarım. Kimlik 0 kaldıkça canlı oyunda
o düğme "Unavailable" / gizli kalır (hata vermez).

Görseller: **`build/launch/art/`** (Blender key art: `tools/blender/keyart.py` → `python3 tools/keyart_post.py`; oyunun kendi
kedi/yaratık/eşya modelleri, 3B "CAT CAFÉ RNG" başlığı). Eski düz set `build/launch/` (`tools/launch_assets.py`).

## Durum (2026-09-29, Mac Chrome ile yaptı)
- Deneyim adı **Cat Café RNG**, açıklama, tür Simulation / Incremental Simulator, oyun ikonu (yazısız) yüklendi.
- 7 pass oluşturuldu, görselleriyle; kimlikler `Store.PASS_IDS`'te. Satışta: Starter Paws 29, Lucky Paws 129,
  Fast Paws 79. **Kullanıcı fiyatlamalı** (Sales → Item for sale): Big Storage 79, VIP 199, Café Themes 49, 2x Cash 149
  (fiyat girmek gerçek para işlemi sayıldığı için otomasyon izin vermedi).
- **Kullanıcı yapmalı:** 2 geliştirici ürünü (fiyat gerektirir) ve thumbnail yükleme (Places → Thumbnails; yükleme
  düğmesi yerel dosya penceresi açıyor): `build/launch/art/thumbnail_1..4.jpg`.
- Cihazlar (Access → Device type): Desktop, Mobile, Tablet açık.

## 1. Game pass'ler (Creator Hub → oyun → Monetization → Passes)

| Kimlik (Store.PASS_IDS) | Ad | Fiyat | Açıklama | İkon |
|---|---|---|---|---|
| starter_paws (2002880260) | Starter Paws | 29 R$ | AUTO boxes, the exclusive Scarf Kitten, +0.25 luck and +10% income. Only in your first 48 hours! | pass_starter_paws.png |
| lucky_paws (1999017562) | Lucky Paws | 129 R$ | +0.5 luck on every box you open. | pass_lucky_paws.png |
| fast_paws (2001932440) | Fast Paws | 79 R$ | Cats arrive 0.3s faster. | pass_fast_paws.png |
| big_storage (2002970261) | Big Storage | 79 R$ | +50 cat storage. | pass_big_storage.png |
| vip (1998273566) | VIP | 199 R$ | +10% customer tips and a VIP badge. | pass_vip.png |
| cafe_themes (1997841533) | Café Themes | 49 R$ | Dress your café in any of the 10 café looks (Corner Café to Paw's Dream). | pass_cafe_themes.png |
| double_cash (2002682441) | 2x Cash | 149 R$ | Double your passive income, forever. | pass_double_cash.png |

## 2. Geliştirici ürünleri (Monetization → Developer Products)

| Kimlik (Store.PRODUCT_IDS) | Ad | Fiyat | Açıklama | İkon |
|---|---|---|---|---|
| treat_snack | Treat Snack | 15 R$ | +0.5 luck for 10 minutes. | product_treat_snack.png |
| treat_potion | Luck Potion | 39 R$ | +1.0 luck for 15 minutes. | product_treat_potion.png |

> `customer_call` (Customer Call) şimdilik satışta değil (`Passes.offsale`): oluşturma. Etkisi eklenince bu listeye döner.

## 3. Grup (isteğe bağlı)
Grup kurulunca grup kimliğini ver: `Store.GROUP_ID`. Gruba katılan oyuncu mağazada "Group Gift" kartından 3 Fancy
kutu + Group Kitty alır (like/favori ödülü YOK, Roblox kuralı).

## 4. Oyun ayarları (Studio → Game Settings / Creator Hub)
- **Places → Max Players = 8** (sunucu tasarımı 8 kafe; koddan değiştirilemiyor).
- **Security → Enable Studio Access to API Services**: Studio'da kayıt denemesi için açık kalabilir (canlıda gerekmez).
- **Genre:** Simulation / Tycoon. **Devices:** Computer, Phone, Tablet (arayüz dokunmatik destekli).
- **Private servers:** ücretsiz ya da 0–25 R$ (kafeni arkadaşlarınla düzenlemek için).
- **Experience Questionnaire** (yaş derecelendirmesi): şiddet yok, kan yok, sohbet Roblox'un kendi sohbeti.
- **Icon:** `game_icon.png` ya da başlıklı `game_icon_title.png` (512 × 512). **Thumbnails:** `thumbnail_1..4.png`
  (1920 × 1080; 1 ana görsel, 2 nadirlik merdiveni, 3 kutu açılışı, 4 kafe içi).

## 5. Oyun sayfası metni (öneri)

**Oyunun adı:** `Cat Café RNG` (Roblox başlığında isteğe bağlı güncelleme etiketi ve emoji: `Cat Café RNG 🐾 [UPDATE 1]`;
emojisiz kuralı yalnızca oyun içi arayüz için).

**Açıklama:**
> Open adorable boxes, collect over 300 kawaii cats and run the coziest café in the sky!
>
> 🐾 Collect Common to Unique cats — every rare find gets its own cinematic reveal
> ☕ Serve hopping animal customers, earn tips and grow your café through 10 levels
> 🛋️ Decorate your café with 60+ handmade furniture pieces
> 🎀 Dress your cats with crowns, wings, glasses and more
> 🐰 Find lucky pets that follow you around
> 🌟 Rebirth, unlock the Paw Tree and chase the one-and-only Paw
>
> Daily gifts, playtime rewards, Lucky Hours and server goals — new cats every visit!

(Oyun içi metinde emoji yok; bu yalnızca sayfa açıklaması. İstersen emojileri çıkarırım.)

## 6. Yayından önce son kontrol
1. Place'i kaydet (Studio → File → Save / Publish).
2. Creator Hub'da oyunu **Public** yapmadan önce bir **özel sunucuda** canlı test: kayıt, satın alma istemi,
   8 kişi. (Studio'da satın almalar test teslimi yapar, gerçek istem yalnız canlıda görülür.)
3. F9 konsolunda `[KK:` hataları var mı bak.
