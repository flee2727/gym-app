# H2H FITNESS — Güncel Yayın Kontrol Listesi

Son güncelleme: 22.12.2026
Branch: `main`
Son sürüm: `1.0.0+1` (`mobile/pubspec.yaml`)

---

## 1. Tamamlananlar (kod, CI ve altyapı)

- [x] Flutter mobil uygulama Karışım 04 tasarımı ve tüm rol ekranları (`main`)
- [x] `design/mix4` ve güvenlik sertleştirme PR'ları `main` ile birleştirildi
- [x] Canlı şema uyumluluk migration'ı (`20261222090000`) ve personel vardiya/randevu çakışma koruması (PR #21) `main`'de
- [x] Tüm GitHub Actions CI kontrolleri yeşil (`flutter analyze`, `flutter test`, APK ve SQL güvenlik testleri)
- [x] `H2HFITNESS Android release AAB` workflow'u imzalı `.aab` üretebiliyor (Android keystore ve `FIREBASE_ANDROID_CONFIG` secret'ları tanımlı)
- [x] `Deploy Supabase Edge Functions`, `pg_net` ve push cron doğrulama workflow'ları çalıştı
- [x] iOS imzalı build workflow'u (`release-ios-testflight.yml`) desteklenen `macos-latest` runner'ına taşındı
- [x] `mobile/pubspec.yaml` sürümü `1.0.0+1` olarak hizalandı
- [x] `admin-web` bildirimler ekranı denemesi tükenen (`exhausted_at`) bildirimleri "Denemeler tükendi" olarak gösteriyor ve okunmamış tüm tükenen bildirimler `owner_retry_notice` ile yeniden kuyruğa alınabiliyor

---

## 2. Yayın öncesi dışarıdan tamamlanması gerekenler

### A. Mağaza ve Hukuk (yayın engelleyici)

- [ ] İşletmeye özel KVKK aydınlatma metnini ve üyelik sözleşmesini sürüm numarasıyla **Salon Ayarları**'na gir
- [ ] Hukukçu onayı al (açık rıza, saklama/imha, VERBİS, başvuru ve 72 saat ihlal bildirimi süreci)
- [ ] Supabase, Firebase/Google, Groq ve e-posta sağlayıcısı veri işleyen sözleşmelerini tamamla; **`AI_TRANSFER_APPROVED`** yalnızca hukuk onayı sonrası açılmalı
- [ ] Canlı gizlilik politikası URL'sini yayınla
- [ ] Play Console ve App Store Connect uygulama kayıtlarını, ekran görüntülerini, açıklamaları ve veri güvenliği formlarını doldur
- [ ] Mağaza incelemesi için örnek verili demo üye hesabı hazırla ve hesap silme akışını inceleme notlarına yaz

### B. iOS İmzalama ve TestFlight

- [ ] Apple Developer Program hesabı, App ID (`com.h2hfitness.h2hfitness`) ve Push Notifications yetkisi
- [ ] APNs `.p8` anahtarını Firebase Cloud Messaging'e yükle
- [ ] GitHub Actions'a iOS imzalama secret'larını ekle (`IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64`, `IOS_TEAM_ID`, `IOS_PROVISIONING_PROFILE_NAME`, `IOS_KEYCHAIN_PASSWORD`) — veya Codemagic kurulumunu tamamla (`docs/IOS_KURULUM_TR.md`)

### C. Canlı Ortam ve Fiziksel Cihaz Doğrulaması

- [ ] `admin-web/` için kalıcı yayın adresi belirle ve deploy et (`npx wrangler deploy` veya Firebase Hosting)
- [ ] Supabase Dashboard → Authentication → URL Configuration → Redirect URLs içinde `h2hfitness://login-callback/` adresini doğrula
- [ ] İmzalı APK/AAB ve TestFlight build'i ile fiziksel telefonda tüm rol akışlarını test et
- [ ] Gerçek cihazda FCM/APNs push teslimatını, deep link yönlendirmesini ve Health Connect / Apple HealthKit izinlerini doğrula

### D. Açık Ürün Kararları ve Depo Temizliği

- [ ] **Yaş doğrulaması öncesi sağlık rızası:** `set_ai_transfer_permission` ve `accept_member_nutrition_consent` doğrulanmış yetişkin şartı arıyor. Onboarding'deki isteğe bağlı sağlık beyanının da doğrulanmış yetişkinle sınırlanıp sınırlanmayacağına karar ver.
- [ ] Eski taslak PR zinciri (`#1, #2, #4, #5, #7, #8, #9`) ve Issue `#10`: hangilerinin kapatılacağını belirle.

---

## 3. İlgili belgeler

- İmzalama ve mağaza kontrol listesi: `docs/RELEASE_SIGNING_CHECKLIST.md`
- iOS kurulum rehberi: `docs/IOS_KURULUM_TR.md`
- Migration rehberi: `docs/MIGRATION_RUNBOOK_TR.md`
- Güvenlik denetimi: `docs/security-audit-20261221.md`
- KVKK teknik kontrol listesi: `docs/kvkk-teknik-kontrol-listesi.md`
