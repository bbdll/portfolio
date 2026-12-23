# M2: Kabul kriterleri ve kanıtlar

Test ortamı: Mac, Roblox Studio 0.740.19, Baseplate şablonu, yayınlanmamış place (kayıtsız mod).
Kod Studio'ya `tools/sync_to_studio.py` ile yüklendi; testler Studio'nun yerleşik MCP sunucusu üzerinden çalıştırıldı.
Ham log: `docs/ekran/m2_play_console.txt`. Görüntüler: `docs/ekran/`.

## Kapsam
- Bant: rastgele yaratık, satın alma (ProximityPrompt, E). Fiyat sunucudaki katalogdan okunur.
- Nadirlikler: Toz %62 · Nebula %25 · Kuasar %10 · Kara Delik %2.8 · Süpernova %0.2. Toplam 9 tür.
- Üste 12 yuva, pasif gelir (saniyede bir, sadece `EconomyService.addMoney`).
- Birleştirme: aynı tür ve seviyeden 3 yaratık → 1 yaratık, seviye +1 (en fazla 5). Gelir Sv2'de x3.6, Sv5'te x145.8.
- Satış: harcanan paranın yarısı.
- Olasılık gösterimi: bant yanında tablo ve HUD'da "Şans Tablosu". Çekilişle aynı tablodan hesaplanıyor.
- Kayıt şeması v2: `creatures = { {species, level, slot} }`. v1 kayıtlar otomatik yükseltilir, bozuk kayıtlar atılıp loglanır.
- M1 önerileri: (1) tekrarlanan girişe karşı koruma (Main'de `joined`, `PlayerDataService.load` içinde loading/profiles, `PlotService.assign`), (2) üs yoksa veri hiç yüklenmez, (3) para sadece `addMoney`/`trySpend` ile değişir ve istemci fiyat ya da miktar göndermez.

## Kabul listesi ve kanıt
| # | Kriter | Sonuç | Kanıt |
|---|---|---|---|
| 1 | Birim testler (Studio içinde, gerçek Luau) | ✅ | `[UK:BirimTest] 60 test, 60 geçti, 0 hata` |
| 2 | Sunucu hatasız açılıyor | ✅ | `[UK:Ana] Uzay Kaçakçıları M2 hazır`, hata satırı yok |
| 3 | Kayıtsız mod (yayınlanmamış place) | ✅ | `DataStore alınamadı, KAYITSIZ MOD`, Stop'ta `kaydedildi` satırı yok |
| 4 | Studio kontrolleri | ✅ | `[UK:Test] …: 16/16 kontrol geçti, para 100 -> 337` |
| 5 | Gerçek RNG gösterilen oranlarla uyumlu (100.000 çekiliş, tolerans 0.5 puan) | ✅ | `Toz 62.02/62.00, Nebula 25.14/25.00, Kuasar 9.84/10.00, KaraDelik 2.80/2.80, Supernova 0.20/0.20` |
| 6 | Birleştirme ve satış (sunucu mantığı) | ✅ | `birleştirdi: Blip Sv2 (yuva 1, boşalan 2,3)`, `sattı: Blip Sv2 yuva 1, +37` |
| 7 | Uçtan uca satın alma (karakter bantın yanına yürüdü, E tuşu) | ✅ | `satın aldı: Blip (Toz) -25, yuva 1`; sunucu: `gelir=1 us1_model=1` |
| 8 | Pasif gelir | ✅ | HUD `+💰1/sn`, para 318 → 368 |
| 9 | Nadir yaratık duyurusu | ✅ | `[UK:Bant] nadir yaratık: KaraDelikAhtapotu (KaraDelik)` |
| 10 | Geçersiz argüman reddi | ✅ | `UsseDon geçersiz argüman` (ışınlama olmadı) |
| 11 | Oran sınırı | ✅ | 5 hızlı istek → `UsseDon oran sınırına takıldı` |
| 12 | Sunucudan istemciye giden olay istemciden tetiklenemiyor | ✅ | `Bildirim istemciden tetiklendi (yok sayıldı)` |
| 13 | Uzak olaylar sadece `UsseDon`, `Bildirim` | ✅ | `uzaklar: UsseDon,Bildirim` |
| 14 | Harita: merkez alan, bant, şans tablosu, 8 üs, kapılar merkeze bakıyor | ✅ | `screen_capture_1790325478_0.png` |
| 15 | Üs: tabela, 12 yuva, yaratık modeli, HUD | ✅ | `screen_capture_1790325591_0.png` (Sahibi: yii, 1. yuvada Blip) |
| 16 | Oyuncu kendi üssünde doğuyor, "Üsse Dön" çalışıyor | ✅ | Işınlanma sonrası konum `185, 4, 0` = Üs 1 doğma noktası |
| 17 | Çıkışta üs boşalıyor | ✅ | `çıktı, Üs 1 boşaldı` |
| 18 | Birleştir/Sat prompt'ları sahibi olmayan oyuncuya gizli | ⚠️ doğrulanmadı | MCP ile tek oyunculu Play; çok oyunculu test yapılamadı. Sunucu tarafı sahiplik kontrolü kodda (`checkOwnerAction`) |
| 19 | Kayıt açık (DataStore) ile yaratıkların kalıcılığı | ⚠️ doğrulanmadı | Place yayınlanmadı. Şema v2 ve onarım birim testli |

## Bilinen sınırlar
- Bant eşyaları sunucuda her karede taşınıyor; ağ gecikmesinde hafif titreme olabilir. M5 cilasında istemci tarafı yumuşatma eklenecek.
- Denge değerleri (fiyat, gelir) ilk tahmin; M5'te ayarlanacak.
