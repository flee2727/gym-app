# H2H FITNESS — Yapılacaklar Kitabı

Son güncelleme: 20.12.2026
Branch: `design/mix4`
Son commit: `405f339`

---

## 1. Tamamlananlar

- [x] Flutter mobil uygulama Karışım 04 tasarımı
- [x] Üye ana ekranı, beslenme, takvim ve sekmeler
- [x] Giriş, kayıt, onboarding ve şifre sıfırlama ekranları
- [x] Resepsiyon paneli
- [x] PT ekranları
- [x] Diyetisyen ekranları
- [x] Salon sahibi dashboard ve alt ekranları
- [x] Bildirim kutusu
- [x] Admin web paneli Karışım 04 teması
- [x] GitHub Actions ile otomatik Android debug APK
- [x] `design/mix4` branch'i GitHub'a push edildi
- [x] Supabase güvenlik testleri ve Flutter testleri geçti
- [x] Firebase push teslimat Edge Function kodu eklendi

---

## 2. Kalan işler — öncelik sırası

### A. Hemen yapılması gerekenler

- [ ] APK'yı telefona kur ve tüm akışları test et
- [ ] Firebase Android yapılandırmasını (`google-services.json`) GitHub Actions'a ekle
- [ ] Firebase servis hesabını Supabase'e ekle
- [ ] `push-delivery` Edge Function'ı deploy et
- [ ] Push teslimat cron görevini kur
- [ ] Supabase Auth redirect adresini ayarla
- [ ] Admin paneli için kalıcı yayın adresi belirle

### B. Yayın öncesi

- [ ] KVKK aydınlatma metnini Salon Ayarları'na gir
- [ ] Üyelik sözleşmesini Salon Ayarları'na gir
- [ ] Hukukçu onayı al
- [ ] İmzalı release AAB üret
- [ ] Play Store / App Store hesap ve görsellerini hazırla

### C. Son karar

- [ ] `design/mix4` branch'ini `main` ile birleştir
- [ ] Gerekirse PR aç
- [ ] Canlı ortamda son kontrolü yap

---

## 3. Telefon test listesi

APK linki:
https://work-1-yqvogfxhlytxkyeg.prod-runtime.all-hands.dev/h2hfitness-debug.apk

Test edilecekler:

- [ ] Giriş yap
- [ ] Yeni üye kaydı
- [ ] Şifremi unuttum
- [ ] Onboarding: KVKK
- [ ] Onboarding: üyelik sözleşmesi
- [ ] Onboarding: spor geçmişi ve sağlık formu
- [ ] Üye ana ekranı
- [ ] Beslenme: su ekleme
- [ ] Beslenme: öğün ekleme
- [ ] Beslenme: diyetisyen planını görme
- [ ] Takvim: grup dersi rezervasyonu
- [ ] Takvim: PT randevu talebi
- [ ] Profil: salon telefonu
- [ ] Profil: dondurma talebi
- [ ] Bildirim kutusu
- [ ] Resepsiyon: üye arama
- [ ] Resepsiyon: giriş kaydı
- [ ] Resepsiyon: çıkış kaydı
- [ ] PT: randevu onaylama
- [ ] PT: program oluşturma
- [ ] PT: gelişim ölçümü ekleme
- [ ] Diyetisyen: plan oluşturma
- [ ] Diyetisyen: plan geçmişi
- [ ] Salon sahibi: üyelik atama
- [ ] Salon sahibi: grup dersi oluşturma
- [ ] Salon sahibi: vardiya ekleme
- [ ] Salon sahibi: rapor görüntüleme

---

## 4. Firebase push kurulumu

### 4.1 Firebase Android dosyası

1. Firebase Console'a gir.
2. Projeyi aç.
3. Project settings > Your apps bölümüne git.
4. Android uygulaması `com.h2hfitness.h2hfitness` varsa seç.
5. `google-services.json` dosyasını indir.
6. GitHub deposunda Settings > Secrets and variables > Actions bölümüne git.
7. `FIREBASE_ANDROID_CONFIG` adında secret oluştur.
8. Dosyanın tüm JSON içeriğini bu secret'a yapıştır.

Bu secret yoksa APK Firebase olmadan derlenir ve telefona push bildirimi gelmez.

### 4.2 Firebase servis hesabı

1. Firebase Console > Project settings > Service accounts bölümüne git.
2. “Generate new private key” ile JSON dosyası indir.
3. Bu dosyayı kimseyle paylaşma ve Git'e ekleme.

### 4.3 Supabase secret ayarları

Terminalde proje klasöründe:

```bash
supabase login
supabase link --project-ref PROJE_REF
supabase functions deploy push-delivery
supabase secrets set FCM_SERVICE_ACCOUNT_JSON="$(cat service-account.json)"
supabase secrets set PUSH_WORKER_SECRET='UZUN_RASTGELE_BIR_SIFRE'
```

### 4.4 Push cron görevi

Supabase Dashboard > Integrations > Cron bölümünde yeni görev oluştur.

- Schedule: her 1 dakika
- Method: POST
- URL:
  `https://PROJE_REF.supabase.co/functions/v1/push-delivery`
- Header:
  `x-push-worker-secret: UZUN_RASTGELE_BIR_SIFRE`
- Body:
  `{}`

### 4.5 Test

1. Admin panelden bir bildirim gönder.
2. `notification_outbox` tablosunda yeni kayıt oluştuğunu kontrol et.
3. Telefonda bildirimin geldiğini kontrol et.
4. `sent_at` alanının dolduğunu kontrol et.

---

## 5. Supabase Auth ayarı

Supabase Dashboard > Authentication > URL Configuration:

- Site URL:
  `https://PROJE_REF.supabase.co`
- Redirect URLs:
  `h2hfitness://login-callback/`

Bu ayar yapılmazsa şifre sıfırlama e-postasındaki bağlantı uygulamaya dönmez.

---

## 6. Admin paneli yayını

Geçici önizleme linki:

https://work-1-yqvogfxhlytxkyeg.prod-runtime.all-hands.dev/admin/

Kalıcı yayın için iki seçenek var:

### Seçenek A — Cloudflare

```bash
npx wrangler deploy
```

Cloudflare hesabı ve `CLOUDFLARE_API_TOKEN` gerekir.

### Seçenek B — Firebase Hosting

```bash
npm install -g firebase-tools
firebase login
firebase init hosting
firebase deploy --only hosting
```

Yayın klasörü: `admin-web`

Not: Firebase Hosting için Firebase proje kimliği gerekir.

---

## 7. Mağaza sürümü

- [ ] Android keystore oluştur
- [ ] `key.properties` dosyasını güvenli yerde tut
- [ ] İmzalı release AAB üret
- [ ] Play Console'da uygulama oluştur
- [ ] Gizlilik politikası linki ekle
- [ ] Ekran görüntüleri ve açıklama ekle
- [ ] KVKK ve veri güvenliği formlarını doldur
- [ ] iOS için Codemagic/TestFlight kurulumunu tamamla

---

## 8. Hukuki metinler

Salon Ayarları ekranına girilecek:

- [ ] İşletmeye özel KVKK aydınlatma metni
- [ ] İşletmeye özel üyelik sözleşmesi
- [ ] Metin sürüm numarası
- [ ] Hukukçu onayı
- [ ] Yayın öncesi son kontrol

---

## 9. Branch birleştirme

Hazır olduğunda:

```bash
git checkout main
git pull origin main
git merge design/mix4
git push origin main
```

Veya GitHub üzerinden PR aç:

`design/mix4` → `main`

---

## 10. Benim tekrar yapabileceğim işler

Bunlar için erişim/anahtar gerekir:

- [ ] Cloudflare yayını
- [ ] Supabase Auth ayarı
- [ ] Firebase Edge Function deploy
- [ ] Firebase cron kurulumu
- [ ] Mağaza release build
- [ ] Kalan üye ekranlarının tasarımı
- [ ] Gerçek cihaz testi sonrası hata düzeltmeleri

---

## 11. Güncel linkler

- APK:
  https://work-1-yqvogfxhlytxkyeg.prod-runtime.all-hands.dev/h2hfitness-debug.apk
- Admin panel:
  https://work-1-yqvogfxhlytxkyeg.prod-runtime.all-hands.dev/admin/
- Son başarılı CI:
  https://github.com/flee2727/gym-app/actions/runs/50682740205
- Branch:
  https://github.com/flee2727/gym-app/tree/design/mix4

---

## 12. Not

Bu kitap, teknik bilgisi olmayan kullanıcı için hazırlanmıştır.
Maddeleri sırayla yapabilirsin. Takıldığın maddede tekrar sor.
