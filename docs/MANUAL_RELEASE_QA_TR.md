# H2HFITNESS — Yayın öncesi cihaz testleri

Bu kontrol listesi, mağaza gönderiminden önce gerçek cihazda yapılmalıdır.
Otomatik testler kod yolunu doğrular; aşağıdaki adımlar mağaza incelemesinin
göreceği davranışı doğrular.

## Hazırlık

- [ ] Test üyeliği ve test PT/personel hesapları hazır.
- [ ] Supabase Auth redirect listesinde `h2hfitness://login-callback/` var.
- [ ] Android `google-services.json` paketi `com.h2hfitness.h2hfitness`.
- [ ] iOS APNs anahtarı Firebase'e yüklü.
- [ ] Test cihazında internet, bildirim izni ve saat dilimi doğru.

## Üyelik ve kimlik

- [ ] Kayıt ol, e-posta doğrula, giriş yap, çıkış yap.
- [ ] Şifre sıfırlama bağlantısı uygulamaya dönüyor.
- [ ] Gizlilik Politikası ve Kullanım Koşulları uygulama içinden açılıyor.
- [ ] Kayıt onay kutusu işaretlenmeden kayıt tamamlanmıyor.

## Bildirimler

- [ ] İlk açılışta otomatik bildirim izni istenmiyor.
- [ ] Ana ekrandaki “Bildirimleri aç” kartı gerekçeyi gösteriyor.
- [ ] İzin verilince push kaydı oluşuyor; reddedilince uygulama çalışmaya devam ediyor.
- [ ] Aynı bildirim ID'si push, poll ve realtime ile gelse bile yalnızca bir kez toast gösteriyor.
- [ ] Okunmuş bildirim tekrar toast olmuyor; bildirim kutusu ve sayaç doğru.
- [ ] Eski bildirimler ilk yüklemede toast olmuyor.
- [ ] Push'a dokununca doğru bildirim açılıyor.

## Sağlık verisi

- [ ] Sağlık formu yalnızca doğrulanmış yetişkin ve güncel açık rıza ile açılıyor.
- [ ] Rıza geri çekilince personel erişimi ve AI aktarımı duruyor.
- [ ] Reşit olmayan/doğrulanmamış kullanıcı hassas özelliklere erişemiyor.
- [ ] Health Connect / HealthKit izinleri yalnızca ilgili ekran açılınca isteniyor.
- [ ] İzin reddedilince uygulama çökmüyor.

## Hesap silme

- [ ] Migration canlıya uygulandıktan sonra Profil → Gizlilik ve açık rıza →
      “Hesabımı kalıcı olarak sil” çalışıyor.
- [ ] Silme sonrası oturum kapanıyor ve aynı hesapla giriş yapılamıyor.
- [ ] Migration uygulanmadan önce fallback “incelemeye alındı” mesajı gösteriyor.
- [ ] Web hesap silme sayfası ve destek e-postası erişilebilir.

## Arayüz

- [ ] Koyu tema ve lime vurgu tutarlı.
- [ ] PT danışan detayındaki kartlar ayrı, yuvarlatılmış ve ikonlu.
- [ ] Son antrenman kayıtları varsayılan kapalı; açılınca tarih bazlı liste.
- [ ] Kuvvet ligi satırında dambıl fotoğraflı amblem yok; özellik ve metin var.
- [ ] Küçük ekran (360×640), büyük ekran ve yatay yönlerde taşma yok.
- [ ] Açık tema ve sistem yazı tipi ölçeğinde okunabilirlik iyi.
