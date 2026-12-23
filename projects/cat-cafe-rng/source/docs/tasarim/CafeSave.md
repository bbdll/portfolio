# S2.1 Tasarım notu — `src/shared/CafeSave.luau` (Kedi Kafe v1 oyuncu kaydı)

Durum: **ŞARTLI ONAY** (denetim b3b2b2d), uygulandı (Selam, 2026-09-26). Dal: `selam/cafe-save`.
Kaynak: docs/SELAM.md S2.1. Eski `PlayerDataSchema` (Uzay Kaçakçıları v3) yerine geçer. Store:
`KediKafesi_Oyuncu_v1`. SessionLock ve DataStore akışı (M1'de denetlenen) aynen kullanılır; bu modül
yalnızca **şema, varsayılan, onarım (reconcile) ve boyut** ile ilgilenir.

## 1. İlkeler

- **Saf modül.** Katalog ve kurallar `Rules` ile dışarıdan gelir (eski şemadaki gibi); require yok.
- **Kimlik sabitliği.** Bilinmeyen kimlik (kedi, mutasyon, düğüm, dekor, müdavim …) asla silinmez.
  Kediler "askı" listesine alınır; öbür kümelerde bilinmeyen kimlik olduğu gibi tutulur ve etkisiz
  sayılır. Katalog geri gelince kendiliğinden geri döner.
- **JSON uyumu.** DataStore ve HttpService için karışık anahtarlı tablo yok. Kümeler sıralı string
  dizisi olarak tutulur, sayısal anahtar kullanılmaz.
- **Tahmin yürütmeme.** Onarılamayan alt yapı (ör. bozuk görev seti) `nil` olur ve oyun onu
  yeniden üretir. Her düzeltme `fixes` listesine yazılır (sunucu `[UK:Kayit]` ile loglar).

## 2. Şema (v1)

```lua
export type Cat = {
	uid: string,          -- "c<n>", benzersiz; nextUid sayacından
	catId: string,
	size: number,         -- 0.80–1.60, 2 ondalık
	mutation: string,     -- Income.MUTATIONS
	fuseLevel: number,    -- 1–5
	friendshipXp: number, -- ≥ 0 (seviye CatCare'den; S2.3)
	slot: number?,        -- 1..maxCafeSlots; nil = depo
}
export type Data = {
	version: number,      -- 1
	cash: number, carry: number,              -- Income.payout kesri [0,1)
	firstJoin: number, lastSeen: number, playSeconds: number,
	nextUid: number,
	cats: { Cat },
	quarantine: { { raw: any, reason: string, at: number } }, -- askı: bilinmeyen catId / taşma
	index: { string },                         -- görülen catId'ler (sıralı, tekrarsız)
	boxState: { opened, sinceEpic, sinceLegendary, starTreats, lastBox?, lastWishAt? },
	onboarding: { boxes, consumed: { string }, firstCatId?, firstTier?, bestRank },
	progression: { xp, nodes: { string }, upgrades: { [upgradeId]: level }, rebirths, respecs },
	quests: { daily?: QuestSet, weekly?: QuestSet, starter?: QuestSet, streak: number, lastLoginDay: number? },
	achievements: { string },
	cafe: { satisfactionAvg: number, satisfactionCount: number, layout: { { item, x, z, rot } } },
	regulars: { [regularId]: { points: number, giftClaimed: boolean } },
	buffs: { food: { luck: number, expiresAt: number }? },
	settings: { reducedMotion: boolean, musicVolume: number, sfxVolume: number, showTips: boolean },
}
```

`Rules`:

| Alan | Açıklama |
|---|---|
| `startingCash` | Başlangıç Cash'i |
| `maxCafeSlots` | 24 |
| `maxStorage` | 150 (soru 1) |
| `maxFuse` | 5 |
| `maxStarTreats` | Boxes |
| `isKnownCat`, `isKnownMutation`, `isKnownSkill`, `isKnownDecor`, `isKnownRegular`, `isKnownAchievement` | Kimlik doğrulama fonksiyonları |
| `upgradeMax(id) → number?` | Yükseltmenin en üst seviyesi |
| `validateQuestSet(set) → boolean` | Görev seti doğrulaması (Quests'ten) |
| `validateLayout(layout) → (layout, fixes)?` | Dekor yerleşimi doğrulaması (S2.2 gelince) |

## 3. reconcile(raw, now, rules) → (Data, fixes)

1. Tablo değil, sürüm yok ya da sürüm 1'den küçükse varsayılan döner. `isFromFuture` doğruysa sunucu
   yazmadan oyuncuyu atar (M1'deki akış).
2. Sayılar: NaN, ±sonsuz, negatif ya da yanlış tür → varsayılan. Tam sayı alanlar `floor` edilir,
   hepsi `MAX_INT` ile kırpılır. `carry` [0, 1), `size` 0.8–1.6, `fuseLevel` 1–maxFuse,
   `satisfactionAvg` 0.4–1.2, ses 0–1 aralığına alınır.
3. Kediler:
   - `catId` bilinmiyorsa → askı (`reason = "unknown_cat"`).
   - uid yoksa ya da tekrar ediyorsa → yeni uid (`nextUid`).
   - Yuva: geçersiz ya da tekrar eden yuva → depo.
   - `slot > maxCafeSlots` → depo.
   - Depo `maxStorage`'ı aşarsa en düşük değerli fazlalar → askı (`reason = "overflow"`). Silinmez;
     yer açılınca geri alınır.
4. Askı listesindeki kayıtlar her reconcile'da yeniden denenir: kimlik artık biliniyorsa ve depoda
   yer varsa depoya döner.
5. Kümeler (index, achievements, nodes, consumed): string olmayanlar atılır, tekrarlar silinir,
   sıralanır.
6. `progression.upgrades`: bilinmeyen yükseltme tutulur. Bilinen yükseltmenin seviyesi
   0..`upgradeMax`.
7. Görev setleri `validateQuestSet` ile doğrulanır; geçersizse `nil` (yeniden üretilir). streak ≥ 0.
8. `buffs.food`: luck 0–2, `expiresAt ≤ now + 3600` (fazlası kırpılır).
9. `lastSeen > now` (saat kayması) → `now`. Çevrimdışı kazanç `min(now − lastSeen, cap)` ile
   Income.offline'da hesaplanır.

## 4. Diğer arayüz

```lua
CafeSave.STORE_NAME, CafeSave.VERSION
CafeSave.default(now, rules): Data
CafeSave.isFromFuture(raw): boolean
CafeSave.reconcile(raw, now, rules): (Data, { string })
CafeSave.newCat(data, catId, size, mutation): (Data, Cat)   -- uid atar, boş yuvaya ya da depoya koyar
CafeSave.copy(value)                                          -- derin kopya (kayıt öncesi)
CafeSave.cafeCats(data), CafeSave.storageCats(data)
```

## 5. Test planı

1. **Varsayılan kayıt** reconcile'dan değişmeden geçer (idempotent). İki kez reconcile aynı sonucu
   verir.
2. **Bozuk alanlar:** NaN, sonsuz, negatif, yanlış tür, eksik tablo her alan için onarılır ve
   `fixes` dolar.
3. **Kediler:** bilinmeyen catId askıya gider, katalog dönünce geri gelir. uid tekrarları düzelir.
   Yuva çakışması ve tavan aşımı depoya gider, depo taşması askıya gider. Kedi hiç silinmez
   (toplam sayı korunur).
4. **Kümeler:** tekrarsız, sıralı. Bilinmeyen kimlik korunur.
5. **isFromFuture**, sürüm yükseltme kancası (v1 → v2 için yer).
6. **Boyut:** en kötü durum (174 kedi, 310 Index, tüm düğümler, görevler, 100 müdavim, 60 dekor)
   JSON uzunluğu < 200 KB. Test içinde küçük bir JSON kodlayıcı kullanılır (require yok).
7. **Altın liste:** alan adları (şema kimlikleri), `STORE_NAME`.

## 6. Denetçiye sorular

1. **Depo tavanı:** SELAM 150 diyor, ama Progression'da cozy_storage ×2 ile +50, yani 200. Kurala
   `maxStorage = Progression.storageSlots(storageLevel, effects)` mı verilsin (oyuncuya göre),
   yoksa sabit 150 mü?
2. **Askıdaki kediler** oyuncuya gösterilsin mi (ör. "bakımdaki kediler: 2")? Önerim: evet, gri
   ve dokunulmaz olarak.
3. **Eski store** (`UzayKacakcilari_Oyuncu_v1`) okunmayacak, yani göç yok. Doğru mu?

## 7. Uygulama notları (denetim sonrası)

Denetim cevapları ve B1 uygulandı. Tasarımdan farklar:
- `Rules.maxStorage` → `Rules.storageCapacity(progression) → number`. Mutlak tavan
  `STORAGE_HARD_CAP = 200`. Kural hata verirse kapasite 0 sayılır: kediler askıya gider, silinmez.
- `CafeSave.fitsStorage(data, capacity)` eklendi (sunucu depoyu taşıracak respec'i reddeder).
- Askı metinleri `Strings`'te: `cat_spa_napping_one`, `cat_spa_napping` ({count}), `cat_spa_hint`.
  `CafeSave.quarantineCount(data)`.
- `isKnownSkill` / `Decor` / `Regular` / `Achievement` kurallara eklenmedi. Bilinmeyen kimlikler
  zaten olduğu gibi tutuluyor (etkisiz); doğrulama fonksiyonu gereksizdi. Kediler için
  `isKnownCat` + `isKnownMutation` var; bilinmeyen mutasyon da askıya gider (`unknown_mutation`).
- `newCat(data, catId, size, mutation, slots, capacity, now) → (Cat, "cafe" | "storage" | "quarantine")`.
  Depo doluysa kedi askıya gider, kaybolmaz.
- Taşmada sıralama: önce mevcut kediler, sonra `Rules.catValue` (yoksa fuse × 10 + boy) yüksekten,
  sonra uid. Askıdan dönenler en sonda yer alır.
- Askıdaki kayıtların uid'leri `nextUid` hesabına girer; katalog dönünce çakışma olmaz.
- `toMap` / `toList`: Onboarding.consumed gibi sözlüklerle dönüşüm.
- `MIGRATIONS[v]` kancası (v1'de boş).
- B1: cash `0..1e300` (2^53 altında tam sayı). Sayaçlar `MAX_INT`.

Boyut: en kötü durum 60.2 KB (224 kedi, 30 askı, 310 Index, 100 müdavim, 60 dekor).
