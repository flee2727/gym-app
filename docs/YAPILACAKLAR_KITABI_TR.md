# H2H FITNESS — Güncel Yayın Kontrol Listesi

Son güncelleme: 22.12.2026
Branch: `main`
Son yayın AAB: `1.0.0+2` (GitHub Actions run `51026738666`)
Pubspec: `1.0.0+1`; release workflow `build_number=2` ile AAB üretti.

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
- [x] İmzalı Android AAB `1.0.0+2` üretildi ve imzası doğrulandı (run `51026738666`)
- [x] Onboarding sağlık rızası doğrulanmış yetişkin kapısına bağlandı; reşit olmayan/doğrulanmamış üye sağlık rızası olmadan onboarding'i tamamlayabiliyor (PR #30)
- [x] Supabase Auth redirect listesinde `h2hfitness://login-callback/` doğrulandı
- [x] Eski taslak PR zinciri (#1, #2, #4, #5, #7, #8, #9) ve Issue #10 kapatıldı
- [x] `admin-web` için Cloudflare Pages deploy workflow'u eklendi (PR #31)

---

## 2. Yayın öncesi dışarıdan tamamlanması gerekenler

### A. Mağaza ve Hukuk (yayın engelleyici)

- [ ] İşletmeye özel KVKK aydınlatma metnini ve üyelik sözleşmesini sürüm numarasıyla **Salon Ayarları**'na gir
- [ ] Hukukçu onayı al (açık rıza, saklama/imha, VERBİS, başvuru ve 72 saat ihlal bildirimi süreci)
- [ ] Supabase, Firebase/Google, Groq ve e-posta sağlayıcısı veri işleyen sözleşmelerini tamamla; **`AI_TRANSFER_APPROVED`** yalnızca hukuk onayı sonrası açılmalı
- [ ] Canlı gizlilik politikası URL'sini yayınla
- [ ] Play Console ve App Store Connect uygulama kayıtlarını, ekran görüntülerini, açıklamaları ve veri güvenliği formlarını doldur
- [ ] Mağaza incelemesi için örnek verili demo üye hesabı hazırla ve hesap silme akışını inceleme notlarına yaz
- [ ] `h2hfitness-release-aab-1.0.0-2` artifact'ını indir ve Play Console **Internal testing**'e yükle: https://github.com/flee2727/gym-app/actions/runs/51026738666/artifacts/17533993159

### B. iOS İmzalama ve TestFlight

- [ ] Apple Developer Program hesabı, App ID (`com.h2hfitness.h2hfitness`) ve Push Notifications yetkisi
- [ ] APNs `.p8` anahtarını Firebase Cloud Messaging'e yükle
- [ ] GitHub Actions'a iOS imzalama secret'larını ekle (`IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64`, `IOS_TEAM_ID`, `IOS_PROVISIONING_PROFILE_NAME`, `IOS_KEYCHAIN_PASSWORD`) — veya Codemagic kurulumunu tamamla (`docs/IOS_KURULUM_TR.md`)

### C. Canlı Ortam ve Fiziksel Cihaz Doğrulaması

- [ ] `admin-web/` için Cloudflare Pages deploy: GitHub'a `CLOUDFLARE_API_TOKEN` ve `CLOUDFLARE_ACCOUNT_ID` secret'larını ekle, ardından **Deploy admin web** workflow'unu manuel çalıştır. Workflow `h2h-admin` Pages projesini oluşturup `*.pages.dev` URL'sini loglar.
- [x] Supabase Dashboard → Authentication → URL Configuration → Redirect URLs içinde `h2hfitness://login-callback/` adresini doğrula
- [ ] Supabase `Site URL` değeri hâlâ `http://localhost:3000`; canlı gizlilik politikası/panel adresini yayınlayınca bu değeri HTTPS canlı adrese çevir
- [ ] İmzalı APK/AAB ve TestFlight build'i ile fiziksel telefonda tüm rol akışlarını test et
- [ ] Gerçek cihazda FCM/APNs push teslimatını, deep link yönlendirmesini ve Health Connect / Apple HealthKit izinlerini doğrula

### D. Ürün Kararları ve Depo Temizliği

- [x] **Yaş doğrulaması öncesi sağlık rızası:** Onboarding sağlık beyanı doğrulanmış yetişkinle sınırlandı; sunucu RPC'si ve Flutter ekranı güncellendi (PR #30).
- [x] Eski taslak PR zinciri (#1, #2, #4, #5, #7, #8, #9) ve Issue #10 kapatıldı; gerekli özellikler güncel main üzerinden yeniden açılmalı.

### E. Bilinen engeller

- Cloudflare `CLOUDFLARE_API_TOKEN` ve `CLOUDFLARE_ACCOUNT_ID` secret'ları yok; `admin-web` deploy workflow'u bu yüzden çalıştırılamadı.
- Supabase `Site URL` hâlâ `http://localhost:3000`.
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
