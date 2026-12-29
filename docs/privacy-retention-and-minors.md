# H2HFITNESS — Saklama, imha ve çocuk kullanıcı politikası taslağı

Aşağıdaki genel saklama süreleri işletme ve hukuk onayı bekleyen önerilerdir. Kod, bu sürelerle mevcut kayıtları topluca silmez.

## Üyenin hesabını silmesi

Üye, yakın zamanda açılmış kendi oturumuyla silmeyi onaylar. Canlı uygulama hesabı ve bağlı kayıtlar işlem içinde kaldırılır. İşletme paneline görev veya talep açılmaz. İmha işlemi için kimlik bilgisi içermeyen günlük adet sunucunun özel şemasında tutulur.

İmzalı üyelik sözleşmesinin imza kanıtı hesap ilişkisi kaldırılarak veritabanının özel arşivine taşınır. Salon paneli arşive erişemez. Arşivdeki sözleşme ve varsa harici muhasebe belgeleri için uygulanacak saklama süresini veri sorumlusu doğrular. Bu değişiklik otomatik bir arşiv imha tarihi belirlemez. Canlı hesap silme, dış servislerin kopyalarını veya mevcut veritabanı yedeklerini anında ortadan kaldırmaz. Yedekten dönüşte silme kuralları yeniden uygulanmadan erişim açılmaz. Yedek erişimleri, saklama bitimindeki imha ve sağlayıcı silme süreleri işletmenin onaylı politikasında yürütülür.

## Önerilen saklama takvimi
| Veri | Önerilen süre / başlangıç |
|---|---|
| Hesap ve iletişim | Hesap kapanışından 30 gün sonra, gerekli hukuki kayıtlar ayrılarak |
| Üyelik ve sözleşme | Sözleşme bitiminden sonra uygulanabilir yasal zamanaşımı ve saklama yükümlülükleri; süre hukuk uzmanıyla belirlenir |
| Yoklama ve randevu | İşlemden 12 ay sonra |
| PT mesajları | Son mesajdan 6 ay sonra |
| Sağlık beyanı ve ölçümler | Amaç sona erdiğinde veya rıza geri çekildiğinde başka geçerli sebep yoksa imha; aktif kayıtlar 90 günde bir gereklilik incelemesi |
| Cihaz tokenları | Çıkışta kaldırma; son etkinlikten 30 gün sonra inceleme ve kaldırma |
| Bildirim geçmişi | Gönderim tarihinden 90 gün sonra |
| Güvenlik ve yönetici işlem kayıtları | 12 ay; gerekli hukuki koruma istisnası |
| Yedekler | Önerilen 30 günlük döngü; sağlayıcı yapılandırması doğrulanmalı |
| İmha kayıtları | En az 3 yıl |

Süreler yasal zorunluluk olarak sunulmaz; mevzuat, amaç ve hukuki muhafaza gerekliliği önceliklidir. Aylık imha incelemesi, yetkili onayı, bağımlılık kontrolü ve imha kaydı. Silinen veriler yedekten geri yüklenirse yeniden imha uygulanır. Otomatik silme önce salt okunur aday raporuyla test edilir.

## 18 yaş altı kullanıcılar
- Yaş uygunluğu sunucuda doğrulanır; gereksiz kimlik belgesi kopyası toplanmaz.
- Yasal temsilci yetkisi ve gerekli onaylar işletme tarafından doğrulanmadan çocuk hesabı etkinleştirilmez. Çocuğa da yaşına uygun sade aydınlatma sunulur.
- Aydınlatma, sözleşme ve isteğe bağlı açık rıza ayrı tutulur. Rıza vermemek temel üyelik hizmetini engellemez.
- Sağlık beyanı, cihaz sağlık entegrasyonu, AI sağlık/beslenme analizi ve herkese açık performans sıralaması çocuk hesaplarında varsayılan kapalı; gerekli hukuki ve güvenlik incelemesi olmadan açılmaz.
- Mesajlaşma yalnız yetkili atanmış personel ile; bildirme ve güvenli destek kanalı sağlanır.
- Temsilci doğrulama sonucu, tarih ve belge sürümü asgari veriyle kaydedilir. Yetki değişimi ve 18 yaşına ulaşma durumunda yeniden değerlendirme yapılır.
- Erişim, düzeltme, silme ve rıza geri çekme talepleri işletme tarafından doğrulanıp takip edilir.
- Sunucu tarafı rol testleri, rıza geri çekme, yaş sınırı ve veri imha testleri tamamlanmadan üretim uyumluluğu iddia edilmez.

Kaynaklar: KVKK Kurumu saklama ve imha yönetmeliği, aydınlatma yükümlülüğü ve açık rıza rehberleri.
