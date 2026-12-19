# P1 — Yaş, veli doğrulama, hesap silme ve gizlilik politikası

Durum: denetim bulguları ve uygulama gereksinimleri; canlı düzeltme veya hukuk onayı değildir.

## Yaş ve veli doğrulama
- profiles.birth_date mevcut, bağımsız doğrulanmış yaş kaydı mevcut değil (önceki şema denetimi).
- Kullanıcı beyanı doğrulanmış yaş sayılmamalı. Sunucu kontrollü doğrulama durumu, yetkili doğrulayıcı, tarih ve asgari kanıt referansı tutulmalı; gereksiz kimlik belgesi saklanmamalı.
- 18 yaş altı için uygulanabilir hukuk ve hizmet koşullarına uygun veli/yasal temsilci doğrulaması ve yaşa uygun bilgilendirme tasarlanmalı. Doğrulanmamış hesaplarda hassas özellikler kapalı kalmalı.
- Güç sıralaması geçici kapalı (145929ea9392de915e4bb12e93959912440cc92b). AI beslenme analizindeki beyan edilen doğum tarihi bağımsız doğrulama değildir; doğrulanmış yetişkin uygunluğu sağlanana kadar erişim kapatılmalı.
- Testler: eksik/gelecek tarih, yaş sınırı, yetkisiz doğrulama değişikliği, veli onayı geri çekilmesi.

## Hesap silme
- Sağlık verisi imha fonksiyonu mevcut (fdd76e3265cc2a2006bf38a848eef790b228cf09); tam hesap silme değildir.
- Uygulama içi ve web üzerinden doğrulanmış hesap silme talebi, yeniden kimlik doğrulama, durum takibi, oturum ve cihaz token iptali, bağımlı kayıtlar ve depolama nesneleri için kontrollü silme akışı gerekli.
- Üyelik iptali ile hesap silme ayrı işlemler. Yasal saklama istisnaları, yedekler ve dış sağlayıcı kayıtları değerlendirilmeden toplu silme yapılmamalı.
- Testler: başka hesabı silme girişimi, tekrarlanan talep, kısmi hata, eski oturum, saklama istisnaları.

## Herkese açık gizlilik politikası
- Mevcut KVKK aydınlatma metni ve sürüm altyapısı korunmalı; herkese açık sayfanın yayınlandığı doğrulanmadı.
- Girişsiz HTTPS sayfası; veri sorumlusu ve iletişim, veri kategorileri, amaçlar, hukuki sebepler, alıcılar ve yurt dışı aktarımı, saklama süreleri, haklar, hesap silme, çocuklara ilişkin süreçler ve ayrı AI aktarım izni açıklanmalı.
- İşletme ve hukuk onayı, sürüm/tarih, mobil ve mağaza bağlantıları, erişilebilirlik ve girişsiz erişim testi gerekli.

## Yayın koşulu
Bu belge yeni kod veya canlı yayın değildir. Uygulama, migration, yetki testleri ve işletme/hukuk onayı ayrı takip edilmelidir. İlgili önceki taslak: docs/privacy-retention-and-minors.md.
