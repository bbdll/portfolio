# Doğrulama — 22 Ekim 2026

- Canlı macOS LoL istemcisine yalnızca okuma erişimiyle bağlanıldı. Riot ID alanları, lobi/davet/takım değiştirme ve şampiyon seçimi uçlarının mevcut olduğu istemcinin `/help?format=Full` çıktısından doğrulandı.
- Güncel istemci özel maç kuyruğu `3130`, `TournamentPickStrategy` olarak görüldü. Uygulama bu kimliği sabitlemez; kullanılabilir turnuva draftını her lobi açılışında istemciden bulur.
- Oyuncu o sırada maçtaydı (`InProgress`). Canlı lobi oluşturma, davet gönderme, taraf değiştirme veya şampiyon seçimi başlatma yapılmadı. Bu dört işlem gerçek 10 oyunculu akışta henüz doğrulanmadı.
- Otomatik testler: dosya doğrulama, yanlış hesap, devam eden maç engeli, mevcut lobiyi koruma, tekrar tıklama, yalnızca kayıtlı arkadaşlara davet, başarısız davet, eksik/yanlış/fazla oyuncu, başlatma kontrolü, güncel kuyruk seçimi ve yerel HTTP erişim denetimleri.
- Masaüstü ve 390px mobil panel örnek kadroyla kontrol edildi; örnek veriler uygulamaya dahil edilmez.

Kaynaklar:
- https://developer.riotgames.com/docs/lol#league-client-api
- Açık LoL istemcisinin yerel arayüz şeması ve `/lol-game-queues/v1/queues` yanıtı.

- Arkadaş listesi dışındaki hesaplar için Riot ID araması eklendi. Kendi hesabında canlı arama doğrulandı; arkadaş olmayan bir oyuncuya davetin teslim edilmesi henüz doğrulanmadı. Hatalar panelde gösterilir.
