# H2H FITNESS — Güncel Yayın Kontrol Listesi

Son güncelleme: 25.12.2026
Branch: `main`
Son yayın AAB: `1.0.0+4` (yeni release workflow çalıştırması)
Pubspec: `1.0.0+4`; release workflow `build_number=4` ile AAB üretir.
Admin panel: https://flee2727.github.io/gym-app/ (GitHub Pages)

---

## 1. Tamamlananlar (kod, CI ve altyapı)

- [x] Flutter mobil uygulama Karışım 04 tasarımı ve tüm rol ekranları (`main`)
- [x] `design/mix4` ve güvenlik sertleştirme PR'ları `main` ile birleştirildi
- [x] Canlı şema uyumluluk migration'ı (`20261222090000`) ve personel vardiya/randevu çakışma koruması (PR #21) `main`'de
- [x] Tüm GitHub Actions CI kontrolleri yeşil (`flutter analyze`, `flutter test`, APK ve SQL güvenlik testleri)
- [x] `H2HFITNESS Android release AAB` workflow'u imzalı `.aab` üretebiliyor (Android keystore ve `FIREBASE_ANDROID_CONFIG` secret'ları tanımlı)
- [x] `Deploy Supabase Edge Functions`, `pg_net` ve push cron doğrulama workflow'ları çalıştı
- [x] iOS imzalı build workflow'u (`release-ios-testflight.yml`) desteklenen `macos-latest` runner'ına taşındı
- [x] `mobile/pubspec.yaml` sürümü `1.0.0+4` olarak hizalandı
- [x] `admin-web` bildirimler ekranı denemesi tükenen (`exhausted_at`) bildirimleri "Denemeler tükendi" olarak gösteriyor ve okunmamış tüm tükenen bildirimler `owner_retry_notice` ile yeniden kuyruğa alınabiliyor
- [x] PT danışan detay ekranı ayrı ikonlu kartlara bölündü; son antrenman kayıtları varsayılan kapalı özet kart oldu ve tarih bazlı açılıyor (PR #34)
- [x] Tekrarlayan "bildirimin var" toast'u kökten düzeltildi: bildirim ID tekilleştirmesi, okundu durumu ve oturum öncesi eski bildirim filtresi (PR #34)
- [x] Kuvvet ligi ekranındaki dambıl fotoğraflı banner kaldırıldı; özellik ve metin korundu (PR #34)
- [x] İmzalı Android AAB `1.0.0+4` üretildi ve imzası doğrulandı ([GitHub Actions](https://github.com/flee2727/gym-app/actions/runs/51796442020))
- [x] Onboarding sağlık rızası doğrulanmış yetişkin kapısına bağlandı; reşit olmayan/doğrulanmamış üye sağlık rızası olmadan onboarding'i tamamlayabiliyor (PR #30)
- [x] Gizlilik politikası, kullanım koşulları ve hesap silme sayfaları GitHub Pages'te yayında; giriş/kayıt ve profil ekranlarından erişilebilir
- [x] Yasal sayfalar taslak ibaresinden arındırıldı; iç bağlantılar GitHub Pages ve Cloudflare Pages'te çalışacak şekilde göreli yapıldı
- [x] Üye hesabını uygulama içinden kalıcı silen `delete_my_member_account` RPC'si ve negatif yetki testi eklendi (canlı DB'ye uygulanmadı)
- [x] Supabase Auth redirect listesinde `h2hfitness://login-callback/` doğrulandı
- [x] Eski taslak PR zinciri (#1, #2, #4, #5, #7, #8, #9) ve Issue #10 kapatıldı
- [x] `admin-web` için Cloudflare Pages deploy workflow'u eklendi (PR #31)
- [x] `admin-web` GitHub Pages üzerinde canlıya alındı: https://flee2727.github.io/gym-app/
- [x] Supabase Auth `Site URL` değeri `https://flee2727.github.io/gym-app/` olarak güncellendi; allow list'e GitHub Pages ve `h2hfitness://login-callback/` eklendi

---

## 2. Yayın öncesi dışarıdan tamamlanması gerekenler

### A. Mağaza ve Hukuk (yayın engelleyici)

- [ ] İşletmeye özel KVKK aydınlatma metnini ve üyelik sözleşmesini sürüm numarasıyla **Salon Ayarları**'na gir
- [ ] Hukukçu onayı al (açık rıza, saklama/imha, VERBİS, başvuru ve 72 saat ihlal bildirimi süreci)
- [ ] Supabase, Firebase/Google, Groq ve e-posta sağlayıcısı veri işleyen sözleşmelerini tamamla; **`AI_TRANSFER_APPROVED`** yalnızca hukuk onayı sonrası açılmalı
- [x] Canlı gizlilik politikası URL'sini yayınla: https://flee2727.github.io/gym-app/privacy-policy.html
- [x] Kullanım koşulları: https://flee2727.github.io/gym-app/terms-of-service.html
- [x] Hesap silme sayfası: https://flee2727.github.io/gym-app/account-deletion.html
- [ ] Play Console ve App Store Connect uygulama kayıtlarını, ekran görüntülerini, açıklamaları ve veri güvenliği formlarını doldur; taslak metinler `docs/STORE_SUBMISSION_PACK_TR.md` içinde
- [ ] Google Play geliştirici hesabının sağlık kategorisi için organizasyon hesabı olduğunu doğrula
- [ ] App Links / Universal Links için release imza SHA-256 ve Apple Team ID ile ilişkilendirme dosyalarını yayınla
- [ ] Mağaza incelemesi için örnek verili demo üye hesabı hazırla ve hesap silme akışını inceleme notlarına yaz
- [ ] `h2hfitness-release-aab-1.0.0-4` artifact'ını indir ve Play Console **Internal testing**'e yükle

### B. iOS İmzalama ve TestFlight

- [ ] Apple Developer Program hesabı, App ID (`com.h2hfitness.h2hfitness`) ve Push Notifications yetkisi
- [ ] APNs `.p8` anahtarını Firebase Cloud Messaging'e yükle
- [ ] GitHub Actions'a iOS imzalama secret'larını ekle (`IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64`, `IOS_TEAM_ID`, `IOS_PROVISIONING_PROFILE_NAME`, `IOS_KEYCHAIN_PASSWORD`) — veya Codemagic kurulumunu tamamla (`docs/IOS_KURULUM_TR.md`)

### C. Canlı Ortam ve Fiziksel Cihaz Doğrulaması

- [x] `admin-web/` GitHub Pages üzerinde yayında: https://flee2727.github.io/gym-app/
- [ ] Cloudflare Pages'e geçiş (opsiyonel, güvenlik başlıkları için): token'da `Account → Cloudflare Pages → Edit` iznini ve **Account Resources → Include → [salon hesabı]** seçimini doğrula; `CLOUDFLARE_ACCOUNT_ID` dashboard URL'sindeki 32 karakterli hesap ID'si olmalı. Sonra **Deploy admin web** workflow'unu çalıştır.
- [x] Supabase Dashboard → Authentication → URL Configuration → Redirect URLs içinde `h2hfitness://login-callback/` adresini doğrula
- [x] Supabase `Site URL` değeri `https://flee2727.github.io/gym-app/` olarak güncellendi; `h2hfitness://login-callback/`, GitHub Pages URL'si ve yerel geliştirme için `http://localhost:3000/**` allow list'te
- [ ] İmzalı APK/AAB ve TestFlight build'i ile fiziksel telefonda tüm rol akışlarını test et
- [ ] `20261225120000_member_self_deletion.sql` migration'ını inceleyip canlıya uygula; uygulamadan hesap silmeyi gerçek cihazda doğrula
- [ ] Gerçek cihazda FCM/APNs push teslimatını, deep link yönlendirmesini ve Health Connect / Apple HealthKit izinlerini doğrula

### D. Ürün Kararları ve Depo Temizliği

- [x] **Yaş doğrulaması öncesi sağlık rızası:** Onboarding sağlık beyanı doğrulanmış yetişkinle sınırlandı; sunucu RPC'si ve Flutter ekranı güncellendi (PR #30).
- [x] Eski taslak PR zinciri (#1, #2, #4, #5, #7, #8, #9) ve Issue #10 kapatıldı; gerekli özellikler güncel main üzerinden yeniden açılmalı.

### E. Bilinen engeller

- Cloudflare token'ı `/user/tokens/verify` ile **active**; ancak `/accounts` **0 hesap** döndürüyor ve Pages API **403**. Token'ın **Account Resources** bölümünde hesap seçili değil veya `CLOUDFLARE_ACCOUNT_ID` yanlış. Admin panel şimdilik GitHub Pages'te yayında.
- GitHub Pages `admin-web/_headers` dosyasını uygulamıyor. HTML'e `noindex`, `no-referrer` ve frame-busting eklendi; tam güvenlik başlıkları için Cloudflare Pages'e geçilmeli.
- GitHub Pages proje siteleri `flee2727.github.io` origin'ini paylaşır. Aynı kullanıcı altındaki başka bir Pages sitesi admin panelin `localStorage` oturumunu okuyabilir; bu yüzden Cloudflare Pages'e (özel origin) geçiş önerilir.
- Apple Developer/App Store Connect hesabı ve iOS imzalama secret'ları yok.
- Play Console hesabı, mağaza görselleri ve veri güvenliği formları yok.
- Fiziksel cihaz testleri yapılmadı.

---

## 3. İlgili belgeler

- İmzalama ve mağaza kontrol listesi: `docs/RELEASE_SIGNING_CHECKLIST.md`
- iOS kurulum rehberi: `docs/IOS_KURULUM_TR.md`
- Migration rehberi: `docs/MIGRATION_RUNBOOK_TR.md`
- Güvenlik denetimi: `docs/security-audit-20261221.md`
- KVKK teknik kontrol listesi: `docs/kvkk-teknik-kontrol-listesi.md`
