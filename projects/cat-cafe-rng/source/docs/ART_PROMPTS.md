# Görsel üretme yapay zekâsı için prompt seti (oyun sayfası, pass ve ürün görselleri)

Hedef: Pet Simulator 99, Grow a Garden, Adopt Me, Sol's RNG gibi popüler Roblox oyunlarının thumbnail'leri: parlak,
doygun renkler, ortada büyük ve sevimli karakter, arkasında ışık patlaması, bolca parıltı, net siluet, tek bakışta
okunur kompozisyon.

## Kullanım
- **Referans görsel ekle** (img2img ya da "style/character reference"): kediler aynı kalsın diye
  `build/launch/kediler_render.png` (üç kedi), `build/creatures/yaratiklar_onizleme.png` (Kitsune, Ejderha…),
  `build/creatures/nadirlik_merdiveni.jpg` (oyun içinden).
- Önce **STYLE** bloğunu, sonra görselin kendi prompt'unu yapıştır. Olumsuz prompt destekleniyorsa **NEGATIVE**'i ekle.
- **Yazıyı yapay zekâya yazdırma**: harfleri bozuyor. Oyun adı (**Cat Café RNG**) ve "2x" gibi yazıları sonradan
  Canva / Photopea ile kalın, yuvarlak, beyaz dolgulu ve kalın mürdüm dış çizgili (Fredoka One benzeri) ekle. Yazıya
  pembe → sarı dikey geçiş ve altına hafif gölge vermek Roblox thumbnail'lerindeki başlık görünümünü verir.
- Boyutlar: oyun ikonu **1:1 (512 × 512)**, thumbnail **16:9 (1920 × 1080)**, pass ve ürün **1:1 (512 × 512)**.
  Roblox pass/ürün ikonlarını **daire kırpar**: önemli her şey ortadaki dairede kalsın, kenarlar sade olsun.

## STYLE (her prompt'un başına)
```
Roblox game thumbnail art style, glossy 3D cartoon render, chibi kawaii cats with oversized round mochi heads,
huge sparkly anime eyes with big white highlights, pink blush cheeks, tiny smiling mouth, chubby round bodies and
soft round paws, thin dark plum outline around characters, pastel candy palette (strawberry pink, mint green,
butter yellow, baby blue, lavender, cream), vibrant saturated colors, soft studio lighting with strong rim light,
glowing magical sparkles and stars, cozy cute cafe atmosphere, high detail, clean readable silhouettes, centered
composition, polished promotional key art
```

## NEGATIVE
```
realistic fur, realistic cat, photorealistic, creepy, scary, horror, dark gloomy lighting, text, letters, words,
watermark, logo, signature, blurry, low detail, extra limbs, deformed paws, human characters, cluttered background,
muted colors
```

---

## 1. Oyun ikonu (1:1)
```
Game icon. One adorable chibi orange tabby kitten with huge sparkly green eyes, sitting inside a big cute
cat-eared gift box that is bursting open, pastel pink and mint box with a bow, golden paw-print coins and colorful
star sparkles flying out, a tiny latte cup with latte-art heart beside it, radiant pink and lavender sunburst
background with light rays, kitten fills most of the frame, very bold simple shapes that stay readable when tiny
```

## 2. Thumbnail'ler (16:9)
**2a — Ana görsel (kafe + kutu açılışı)**
```
Wide promotional thumbnail. A cozy pastel cat cafe interior in the sky, wooden floor, arched windows with pink
curtains, round cafe tables. In the center a glowing cat-eared mystery box explodes open with a beam of rainbow
light, and a legendary golden kitten with a lion mane floats out surrounded by sparkles. Around it, happy chibi
cats of different breeds cheer: a calico with a pink bow, a tuxedo cat in a top hat, a white cat in a frog hood.
Cute animal customers (a bunny, a penguin, a bear cub) sit at tables holding tiny coffee cups. Big empty space at
the top center for a title logo.
```
**2b — Nadirlik ve efsanevi yaratıklar**
```
Wide epic thumbnail. A lineup of cute cats that get more magical from left to right: a plain kitten, a kitten in a
beanie, a kitten in a shark costume hood, a kitten with a golden lion mane, then legendary creatures: a white
nine-tailed kitsune kitten with red markings and blue fox-fire on its tail tips, a pink baby dragon kitten with
bat wings, a fiery phoenix kitten, a cosmic kitten with a nebula mane and planet crown. Each glows brighter with a
colored aura and light pillar. Night sky with stars and a big full moon behind, dramatic lighting.
```
**2c — Kutu açılışı / şans**
```
Wide exciting thumbnail. Close-up of a chibi kitten's paws opening a glowing royal cat-shaped gift box, a huge
burst of rainbow light, confetti, stars and shooting meteors, a shocked-happy kitten face with sparkling eyes,
floating rarity gems in pink, purple, gold and rainbow colors around it, strong radial light rays, cosmic purple
and pink background.
```
**2d — Kafeni dekore et**
```
Wide cozy thumbnail. Top-down three-quarter view of a cute pastel cat cafe being decorated: a pink sofa, a cat
tree, a fish tank, a fireplace, potted plants, fairy lights and a round rug. Chibi cats nap, play with yarn and
climb the cat tree, a kitten carries a tiny cupcake. Warm sunlight through arched windows, soft golden glow,
sparkles.
```

## 3. Game pass'ler (1:1, daire kırpılır)
Her birinin sonuna: `centered circular badge composition, simple radial gradient background, important elements
inside the center circle`

| Pass | Prompt |
|---|---|
| **Starter Paws** | `A tiny chibi kitten wearing a cozy red-pink knitted scarf, sitting on top of an opened mint gift box with a pink bow, golden paw coins and a four-leaf clover floating around, warm butter-yellow glow` |
| **Lucky Paws** | `A chibi cat hugging a giant glowing four-leaf clover, shiny golden stars and lucky sparkles swirling around, a rainbow arc behind, mint green magical glow` |
| **Fast Paws** | `A chibi kitten dashing forward with speed lines and motion streaks, little dust puffs, a big glowing pink paw print behind it, baby blue background with wind swooshes` |
| **Big Storage** | `A cute pastel cat house with cat ears on the roof, overflowing with many tiny happy kittens peeking out of the windows and door, peach and pink glow` |
| **VIP** | `A chibi kitten wearing a golden crown and a tiny velvet royal cape, sitting on a pink heart-shaped cushion, golden sparkles and a shining VIP-style golden heart badge behind it, rose pink glow` |
| **Café Themes** | `A chibi kitten holding a paintbrush in front of a row of tiny cat-eared cafe houses in different colors (mint, lavender, golden, sakura pink, midnight blue), paint splashes and sparkles, lavender glow` |
| **2x Cash** | `A chibi kitten sitting on a big pile of shiny golden paw-print coins, coins raining down, one giant glowing paw coin in front, golden glow` (sonradan büyük "2x" yazısı ekle) |

## 4. Geliştirici ürünleri (1:1)
| Ürün | Prompt |
|---|---|
| **Treat Snack** | `A shiny cute blue fish-shaped cat treat with a happy face, small sparkles and a +luck clover glow, baby blue background` |
| **Luck Potion** | `A cute round glass potion bottle shaped like a cat head, filled with glowing pink-purple liquid and floating stars, a four-leaf clover charm on the cork, magical sparkles, pink glow` |

## 5. İsteğe bağlı: rozetler (Badges, 1:1, daire)
- **First Box:** `a chibi kitten popping out of a cardboard box, confetti, celebratory glow`
- **Legendary Find:** `a golden kitten with a lion mane inside a golden star frame, radiant rays`
- **Kitsune:** `a nine-tailed white kitsune kitten with blue fox-fire, night sky`
- **Paw (Unique):** `a single ultra-rare kitten in a pink cat-eared hoodie and paw socks, rainbow aura, cosmic sparkles`
