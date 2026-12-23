# LoL Lobi

Yalnızca lobi sahibinin bilgisayarında çalışır. Arkadaşların uygulama kurmaz; LoL içindeki normal daveti kabul ederler.

1. Node.js 22 veya daha yeni LTS sürümü kurulu olmalı. Ek paket kurulumu gerekmez.
2. LoL’e giriş yap. Oyuncuların doğru Riot ID ile kayıtlı olduğundan emin ol.
3. Her oyuncu Discord’da `/lolprofil riot_id:Ad#TAG` ile hesabını kaydetsin. `/register` ile kurulan takımlar mevcut rol ve sunucu içi maç puanlarına göre dengelenir. Gerçek Riot rankı çekilmez.
4. Takımlar kurulduğunda maç sahibi/yönetici `/lollobi` dosyasını indirir.
5. Mac’te `Baslat.command`, Windows’ta `Baslat.bat` aç. Tarayıcı panelinde maç dosyasını seç.
6. **Lobiyi aç**, ardından **Davetleri gönder**. Davetler yalnızca dosyadaki oyunculara gider. Arkadaş listende olmayanlar Riot ID ile aranır ve bulunan hesaba davet denenir. Arama veya davet başarısızsa panel gösterir; LoL tarafındaki davet kısıtlamaları aşılamaz.
7. **Kendi tarafıma geç**, yalnızca senin LoL hesabını A=mavi / B=kırmızı tarafına geçirir. Diğer oyuncular kendi taraflarına geçer.
8. Tam 10 kayıtlı oyuncu doğru takımdayken **Şampiyon seçimini başlat** açılır. Şampiyon seçiminden sonra oyunu normal LoL akışında oynarsınız.

Mevcut lobi kapatılmaz; maç/eşleştirme/şampiyon seçimi sırasında işlem yapılmaz. İstemci kapanırsa panel yeniden bağlanmayı dener. Paneli kapatıp açtıysan eski lobiye müdahale etmez: eski lobiden LoL içinde ayrılıp yeniden oluştur. Takımlar değiştiğinde yeni dosya al. Dosya 2 saat geçerlidir.

Panel yalnızca `127.0.0.1` üzerinde çalışır. Riot şifresi, Discord tokenı ve Riot API anahtarı istemez. LoL’ün geçici yerel bağlantı bilgisi sadece bellekte tutulur; ağdaki başka bilgisayarlara gönderilmez. Başlangıç dosyaları ve JavaScript kaynakları bu klasörde okunabilir. Arka planda otomatik başlangıç kurulmaz. Terminali kapatınca yardımcı kapanır.

League Client API resmi destek garantisi olmayan bir arayüzdür. İstemci güncellemeleri uyarlama gerektirebilir. Uygulamayı dağıtmadan önce Riot Developer Portal ürün kaydında kullanımını belirtin: https://developer.riotgames.com/docs/lol#league-client-api

Bu ürün Riot Games tarafından desteklenmez; Riot Games veya League of Legends’ın üretiminde/yönetiminde bulunan kişilerin görüşlerini yansıtmaz. Riot Games ve League of Legends ile ilişkili tüm mülkler Riot Games, Inc. şirketinin ticari markaları veya tescilli ticari markalarıdır.
