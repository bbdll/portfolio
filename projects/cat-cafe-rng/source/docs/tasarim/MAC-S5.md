# Mac görevleri: S5 elmas, Pati Ağacı, petler, dopamin paketi (Selam → Mac)

Dal: `selam/elmas`. Önce denetle ve birleştir; sonra aşağıdaki arayüz ve sunucu işleri. Oyun mantığı hazır ve
testli; burada yalnızca sunucu yapıştırıcısı, arayüz, görsel ve ses var. Ayrıntılı kurallar: `docs/tasarim/Elmas.md`.
Takas bu pakette YOK (kullanıcı: sonraki güncelleme).

## 1. Sunucu (önce, küçük)
- `src/server/CafeData.luau` `storageCapacity`: `Progression.skillEffects` yerine `PawTree.effects`
  (bakım kümesi depo düğümleri).
- Eski `buyNode` paneli (`GameService.luau:770`, `Panels.client.luau`) → `allocateNode / refundNode / resetTree`.
- Yeni eylemler (Validate şemaları hazır): `allocateNode {id}`, `refundNode {id}`, `resetTree {}`,
  `buyAccessory {id}`, `equipAccessory {id, uid, slot}`, `unequipAccessory {uid, slot}`, `equipPet {id}`,
  `claimServerGift {tier}`, `setShowcase {uids}`; sunucu-yalnız `visitCafe {userId}`.
- ctx'e ekle: `ctx.event = Events.contextAt(now)` (Şanslı Saat :15–:25 dahil),
  `ctx.serverBoxes` (bu saat sunucuda açılan toplam kutu; saat başı sıfırla),
  `visitCafe` için arkadaşlık + gerçekten ziyaret doğrulayıp `ctx.visitedUserId`.
- `announce` olayını (`{ what = "cat"|"pet", id, tier }`) sunucudaki herkese yayınla (sohbet + banner).

## 2. Kutu açılışı (en önemli his)
- `box_opened.hype` 0–3: 0 sade; 1 parıltı; 2 büyük kutlama + ses; 3 ekran flaşı, konfeti, "LUCKY!" yazısı,
  kısa ağır çekim.
- Açılış animasyonu: kutu sallanır, nadirlik renkleri sırayla yanar, nadirse yavaşlar.
- `guarantee = "lucky_2h" | "lucky_4h" | "lucky_6h"` → "LUCKY PAW!" özel ekranı.
- Luck kombosu (kullanıcı kararı: kalsın): `HudModel.build().comboText` ("×12 combo · +11% luck") Cash'in
  **hemen altında, çok küçük** tek satır; seri yoksa `nil` → gizle. Büyük "COMBO!" efekti ve ses YOK
  (kullanıcı kutu kombosu gösterimini kaldırttı).

## 3. Petler
- `pet_found` olayı: tam ekran kutlama + **"Equip!" düğmesi** (otomatik takılmaz; `equipPet`).
  `seasonal = true` ise "Season pet!" rozeti.
- Pet envanteri: `HudModel.pets(data)` listesi; her pette `oddsText` (üzerine gelince tooltip:
  "1 in 600 per box / Drops after Mochi"). Takılı pet işaretli.
- Pet modelleri: `Pets.PETS` ve `Pets.SEASONAL` içindeki `style` + `color` (9 sıralı + 4 sezon peti).

## 4. Elmas, Pati Ağacı, aksesuarlar
- HUD: `HudModel.build().diamonds / diamondsText`; `diamonds_changed` olayında sayaç kayarak artsın, "+2 💎" uçsun.
- Pati Ağacı paneli: `PawTree.NODES` (x, y ±1000, links, kind, cost, minLevel, name). PoE2 tarzı yakınlaştırılabilir
  grafik; alınabilir düğüm parlasın, keystone büyük ve farklı renk. İade: sağ tık.
- Aksesuarlar: `Accessories.ITEMS` (slot, rarity, style, color) → CatRig.attach; mağaza + kediye giydirme paneli.

## 5. Hedef çubukları ve geri dönüş
- `HudModel.goals(data, ctx)`: her biri `{ id, text, left, total? }`. Ekranın kenarında en yakın 2–3 hedef
  ilerleme çubuğuyla ("Rare+ in 4 boxes", "Legendary guaranteed in 812 boxes", "Lucky Hour in 7 min",
  "Next pet: Clover Bunny (1 in 600 per box)", "Lucky Paw in 23 min").
- `lucky_hour` aktifken ekranda altın çerçeve + geri sayım.
- Günlük ödül paneli ve çıkış: `HudModel.dailyPreview(data, now).text` ("Come back tomorrow for Day 3: 💎5…").
- `offline_surprise` olayı: girişte "While you were away, a rare customer left you a gift!" kartı.

## 6. Sosyal
- Sunucu hedefi çubuğu (`server_goal` metni; `Hooks.SERVER_GOALS` eşikleri 500/2000/5000); eşik geçince
  herkese "Claim!" (`claimServerGift`).
- Kafe ziyareti: arkadaşın kafesine ışınlan, girişte `visitCafe` (günde 5 hediye); ziyaret edilen kafede
  sahibinin vitrini (`data.social.showcase`, en fazla 3 kedi) öne çıksın.

## Strings (hazır)
`tree_*`, `acc_*`, `pet_*`, `pet_found`, `pet_odds*`, `goal_*`, `daily_tomorrow`, `announce_*`,
`offline_surprise`, `server_goal`, `server_gift`, `visit_gift`, `showcase_title`, `hud_diamonds`.

## 7. S5.6 (selam/oynama)
- `ctx.session.joinedAt = now` oyuncu girişinde; oynama ödülü paneli `HudModel.playtime(data, ctx)` (`text`,
  `ready`, `readyCount`, `autoText`); "Claim" → `claimPlaytime { step }`.
- `autoAllowed`: Starter Paws **ya da** `table.find(data.claims, "auto_unlock")` **ya da** Rebirth 2.
- Starter Paws sahibine ctx.passes.pet (Passes.effects zaten veriyor) → GameActions peti verir ve takar;
  `pet_found { pass = true }` kutlaması. Pet envanterinde "Starter Paws exclusive".
