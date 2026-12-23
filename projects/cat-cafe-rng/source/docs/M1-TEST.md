# M1 — Kabul kriterleri ve test planı

Tüm sunucu logları `[UK:` ile başlar (`[UK:Us]`, `[UK:Veri]`, `[UK:Ag]`, `[UK:Test]`, `[UK:Ana]`). Studio log dosyasında bu önekle süzülebilir.

## Kurulum (Windows)
1. **Rojo** (en güncel 7.x): `rojo build -o UzayKacakcilari.rbxlx`, ardından dosyayı Studio'da aç. Eklenti gerekmez. Canlı senkron için `rojo serve` ve Studio eklentisi.
2. **Birim test:** [Lune](https://github.com/lune-org/lune) ile `lune run tests/run` ya da Luau CLI ile `luau tests/run.luau` (proje kökünden).

## 1. Birim testler (Roblox gerekmez)
- [ ] `lune run tests/run` çıktısı: `[UK:BirimTest] 34 test, 34 geçti, 0 hata`
- [ ] Hata varsa betik hata koduyla çıkar ve başarısız testleri listeler.

## 2. Studio, kayıtsız mod (yayınlanmamış place)
Play (tek oyuncu). Beklenen Output (sıra biraz değişebilir):
```
[UK:Us] harita kuruldu (8 üs)
[UK:Veri] başladı (store=UzayKacakcilari_Oyuncu_v1_Studio, sunucu=studio-…)   ← ya da: "DataStore alınamadı, KAYITSIZ MOD: …"
[UK:Ana] Uzay Kaçakçıları M1 hazır
[UK:Us] <Ad> -> Üs 1 (boş üs: 7)
[UK:Veri] UpdateAsync hatası (u_<id>, deneme 1/3): …      ← 3 kez, sonra:
[UK:Veri] DataStore kullanılamıyor, KAYITSIZ MOD (hiçbir şey kaydedilmeyecek): …
[UK:Veri] <Ad> yüklendi (yeni=true, para=100, kayıt=KAPALI)
[UK:Test] <Ad>: 10/10 kontrol geçti, para 100 -> 300
```
Stop'ta: `[UK:Us] <Ad> çıktı, Üs 1 boşaldı`. Kayıtsız modda `kaydedildi` satırı **çıkmamalı**.

- [ ] `[UK:Test]` satırında 10/10 var, `BAŞARISIZ` satırı yok.
- [ ] Hiç kırmızı (hata) satırı yok. `[UK:Veri] UpdateAsync hatası` sarı uyarıları kayıtsız modda beklenen davranış.

## 3. Studio, kayıt açık (place yayınlanmış + Game Settings → Security → "Enable Studio Access to API Services")
- [ ] 1. Play: `yüklendi (yeni=true, para=100, kayıt=AÇIK)` → `[UK:Test] … para 100 -> 300`
- [ ] Stop: `[UK:Veri] <Ad> kaydedildi (para=300, süre=…s, kilit bırakıldı)`
- [ ] 2. Play: `yüklendi (yeni=false, para=300, kayıt=AÇIK)` → `[UK:Test] … para 300 -> 500`
- [ ] 60 saniyeden uzun oynayınca otomatik kayıt satırı çıkar: `kaydedildi (para=…, süre=…s)` ("kilit bırakıldı" olmadan)
- [ ] Studio ayrı DataStore kullanır (`…_Studio`), canlı oyun verisine dokunmaz.

## 4. Görsel kontroller
- [ ] Mor bir merkez diskin çevresinde halka şeklinde dizilmiş 8 renkli üs var. Hepsinin kapısı merkeze bakıyor.
- [ ] Kendi üssünün arka duvarının üstündeki tabelada `Sahibi: <GörünenAd>` yazıyor, diğerlerinde `Boş Üs`.
- [ ] Oyuncu kendi üssünde, kapıya dönük doğuyor. Ölünce yine kendi üssünde doğuyor.
- [ ] Sağ üstteki lider tablosunda `Para` sütunu var.
- [ ] Ekranın üst ortasında `💰 300` ve `Üssün: 1 numara`, sol altta `Üsse Dön` düğmesi var.

## 5. Çok oyunculu (Test → Clients and Servers → 2 oyuncu)
- [ ] İki oyuncu farklı üslere yerleşiyor (1 ve 2), iki tabelada da doğru isim var.
- [ ] Bir istemci kapanınca `çıktı, Üs N boşaldı` satırı çıkıyor ve tabela `Boş Üs` oluyor.

## 6. İstek güvenliği (Net)
- [ ] Merkeze yürüyüp `Üsse Dön`e basınca oyuncu üssüne ışınlanıyor.
- [ ] Düğmeye hızlı hızlı basınca 3 saniyede yalnızca 1 ışınlanma oluyor. Log'da en fazla 10 saniyede bir `[UK:Ag] <Ad>: UsseDon oran sınırına takıldı` görünüyor.
- [ ] (İsteğe bağlı) İstemci konsolundan `game.ReplicatedStorage.Uzak.UsseDon:FireServer("x")` çağrısı `[UK:Ag] <Ad>: UsseDon geçersiz argüman` uyarısını veriyor ve oyuncuyu ışınlamıyor.
- [ ] M1'de istemcinin parayı değiştirebileceği hiçbir uzak olay yok (`ReplicatedStorage.Uzak` içinde sadece `UsseDon` var).

## Bilinen sınırlar
- Oturum kilidi (iki sunucu aynı anda) Studio'da denenemiyor; saf mantığı `SessionLockSpec` ile test ediliyor.
- Game Settings → Places → Max Players **8** olmalı (üs sayısı). Fazla oyuncu girerse "boş üs yok" mesajıyla atılıyor.
