# Android AAB ve iOS imzalama kontrol listesi

Bu belge CI hazırlığını ve dışarıdan gereken erişimleri listeler. Bu depo
hiçbir mağazaya yayın yapmaz, ücretli işlem başlatmaz ve sırları loglamaz.
İmzalı çıktılar workflow artifact'i olarak saklanır; TestFlight/Play yüklemesi
bilinçli ve manuel bir adımdır.

## Android — `.github/workflows/release-android.yml`

### Gerekli GitHub Actions sırları

| Sır | Açıklama |
| --- | --- |
| `SUPABASE_URL` | `https://<proje>.supabase.co` |
| `SUPABASE_ANON_KEY` | Yalnızca anon/publishable anahtar. `service_role` asla konmaz. |
| `ANDROID_KEYSTORE_BASE64` | Release keystore dosyasının base64'ü |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore parolası |
| `ANDROID_KEY_ALIAS` | Anahtar takma adı |
| `ANDROID_KEY_PASSWORD` | Anahtar parolası |
| `FIREBASE_ANDROID_CONFIG` | (İsteğe bağlı) `google-services.json` içeriği |

Keystore oluşturma (kullanıcı kendi güvenli makinesinde yapar; parola
komut geçmişine yazılmamalıdır):

```bash
keytool -genkeypair -v -keystore upload-keystore.jks -keyalg RSA \
  -keysize 2048 -validity 10000 -alias h2hfitness
base64 -w 0 upload-keystore.jks > upload-keystore.b64
```

`upload-keystore.jks`, `.b64` çıktısı, `key.properties` ve parolalar depoya
eklenmez. Keystore kaybolursa aynı uygulama kimliğiyle güncelleme yayınlanamaz.

### Workflow ne yapar

1. Geçici bir Flutter Android projesi üretir ve `mobile/` kaynaklarını kopyalar.
2. `mobile/scripts/configure_android_project.py` ile compileSdk 36, minSdk 26,
   paket adı, sağlık izinleri, deep link ve isteğe bağlı Firebase eklentisini
   uygular.
3. `mobile/scripts/configure_android_signing.py` ile keystore'u bağlar.
4. `flutter analyze` ve `flutter test` çalıştırır.
5. `flutter build appbundle --release` ile AAB üretir.
6. `jarsigner -verify` ile imzayı doğrular.
7. AAB'yi artifact olarak yükler ve geçici keystore/key.properties dosyalarını
   siler.

Play Console'a yükleme yapmaz. İlk yükleme, veri güvenliği formu, içerik
derecelendirmesi ve mağaza görselleri manuel tamamlanır.

## iOS — `.github/workflows/release-ios-testflight.yml`

### Gerekli GitHub Actions sırları

| Sır | Açıklama |
| --- | --- |
| `SUPABASE_URL` | `https://<proje>.supabase.co` |
| `SUPABASE_ANON_KEY` | Anon/publishable anahtar |
| `IOS_CERTIFICATE_BASE64` | Apple Distribution `.p12` dosyasının base64'ü |
| `IOS_CERTIFICATE_PASSWORD` | `.p12` parolası |
| `IOS_PROVISIONING_PROFILE_BASE64` | App Store dağıtım profili |
| `IOS_TEAM_ID` | Apple Developer Team ID |
| `IOS_PROVISIONING_PROFILE_NAME` | Profil adı (Xcode'da görünen ad) |
| `IOS_KEYCHAIN_PASSWORD` | Geçici keychain parolası (her çalıştırmada rastgele) |
| `FIREBASE_IOS_CONFIG` | (İsteğe bağlı) `GoogleService-Info.plist` içeriği |

Apple Developer hesabı, App ID (`com.h2hfitness.h2hfitness`), Push Notifications
yetkisi ve App Store Connect kaydı dışarıdan gerekir. APNs anahtarı Firebase
Cloud Messaging ayarına yüklenir.

### Workflow ne yapar

1. Geçici iOS projesi üretir, `configure_ios_project.py` ve isteğe bağlı
   `configure_ios_firebase.py` ile Info.plist/Xcode ayarlarını uygular.
2. Sertifikayı geçici keychain'e, profili `Provisioning Profiles` dizinine
   aktarır.
3. Release yapılandırmasını manuel App Store imzalamaya ayarlar.
4. `flutter analyze` ve `flutter test` çalıştırır.
5. `flutter build ipa --export-method app-store` ile imzalı IPA üretir.
6. `codesign --verify --deep --strict` ile doğrular.
7. IPA'yı artifact olarak yükler, keychain ve profili temizler.

TestFlight veya App Store'a yükleme yapmaz. Yükleme gerektiğinde Apple
Transporter veya `xcrun altool`/`notarytool` manuel ve yetkili kişi tarafından
çalıştırılır; bu adım ücretli hesap ve ayrı onay gerektirir.

## Yayın öncesi kontrol listesi

- [ ] Sürüm adı ve build numarası artırıldı.
- [ ] `SUPABASE_URL` ve anon anahtarı doğru projeye ait.
- [ ] Supabase Auth redirect listesinde `h2hfitness://login-callback/` var.
- [ ] Android `google-services.json` paket adı `com.h2hfitness.h2hfitness`.
- [ ] iOS `GoogleService-Info.plist` bundle ID aynı.
- [ ] Firebase Cloud Messaging APNs anahtarı yüklü.
- [ ] Gizlilik politikası URL'si ve mağaza gizlilik etiketleri hazır.
- [ ] Hesap silme akışı mağaza inceleme notunda tarif edildi.
- [ ] İnceleme için demo üye hesabı ve verisi hazır.
- [ ] Sağlık/AI rıza metinleri hukuk incelemesinden geçti.
- [ ] İmzalı artifact indirildi ve cihazda duman testi yapıldı.
- [ ] Mağaza yüklemesi için ayrı onay alındı.

## Sır güvenliği

- Sır değerleri workflow loglarına yazdırılmaz; doğrulama adımı yalnızca eksik
  sır adlarını listeler.
- Keystore ve profil dosyaları `always()` adımında silinir.
- Sırlar yalnızca GitHub Actions'ta tanımlanır; `mobile/` içine veya depoya
  konmaz.
- Bir sır sızarsa keystore/anahtar iptal edilir, yeni keystore üretilir ve
  mağaza yükleme geçmişi kontrol edilir.
