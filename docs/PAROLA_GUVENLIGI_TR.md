# Parola güvenliği ve içerik bildirimleri — 29 Aralık 2026

- Canlı Supabase Auth parola alanları yalnızca biçim üzerinden toplu olarak denetlendi: 3/3 parola kaydı bcrypt biçiminde, beklenmeyen biçim 0. Hiçbir gerçek parola/özet okunmadı ya da dışarı aktarılmadı.
- Supabase Free planında yerleşik sızdırılmış parola önleme kapalı. Pro ve üzeri plan gerektirir. Ücretli yükseltme yapılmadı.
- Mobil kayıt ve parola yenilemesinde en az 12 karakter, bcrypt için 72 UTF-8 bayt sınırı ve Pwned Passwords aralık sorgusu uygulanır. Bu sorguda yalnızca SHA-1 özetinin ilk 5 onaltılık karakteri gönderilir; tam parola ve özeti, e-posta, kimlik ve oturum bilgisi gönderilmez. Network hatasında yeni parola kaydedilmez; mevcut girişler etkilenmez.
- Mobil kontrol, Supabase API'ye doğrudan çağrıları engellemez ve yerleşik sunucu korumasının yerine geçmez. Üretim Auth ayarlarında güçlü minimum uzunluk, güvenli parola değişikliği ve hız sınırları işletme tarafından ayrıca doğrulanmalıdır. Pro özelliği etkinleştirilmeden tam sunucu tarafı sızdırılmış parola koruması iddia edilmemelidir.
- Sohbet bildirimi yalnızca gönderenin yazdığı gerekçeyi mevcut complaints tablosuna ekler; sohbetin tamamını kopyalamaz. Salon sahibi operasyon ekranında kendi yetkisine göre bildirimleri inceleyebilir. İçerik değerlendirme/kaldırma için yetkili kişi ve hukuk süreci ayrıca belirlenmelidir. Otomatik içerik silme yapılmaz.
- Ürün fiyat ekranı çevrimiçi ödeme/otomatik yenileme başlatmaz; bu özellikler eklenirse ön bilgilendirme ve tüketici onayı için ayrı denetim gerekir.
- Web sayfalarında destek ve gizlilik bağlantıları görünür. Yasal işletme unvanı, evrak ve iş adresi gibi gerçek veriler işletme tarafından doğrulanmalı, kişisel ev adresi veya doğrulanmamış bilgi yayımlanmamalıdır.

Kaynaklar:
https://supabase.com/docs/guides/auth/password-security
https://haveibeenpwned.com/API/v3
https://mevzuat.gov.tr/anasayfa/MevzuatFihristDetayIframe?MevzuatNo=11746&MevzuatTertip=5&MevzuatTur=7

## Mobil istemci anahtarı

CI üretim öncesi doğrulaması mevcut SUPABASE_ANON_KEY secret değerini kabul etmedi; değer okunmadı. Bu değer servis anahtarı, hatalı biçim veya farklı bir değer olabilir. Derleme artık doğrulanmış, web panelinde zaten kullanılan güncel publishable anahtarı varsayılan olarak kullanır. İsteğe bağlı dönüştürme için SUPABASE_PUBLISHABLE_KEY repository variable kullanılabilir; güvenlik doğrulaması her durumda çalışır. Geçmiş APK'larda ayrıcalıklı anahtar bulunduğu varsayılmamalı; güvenli ortamda ayrıca incelenmeli ve gerçekten ifşa edilmişse işletmece kontrollü rotasyon uygulanmalı.
