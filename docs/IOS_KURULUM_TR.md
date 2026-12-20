# iOS (iPhone / App Store) Kurulum Rehberi — Linux Kullanıcıları İçin

Linux bilgisayarın olduğu için **Mac satın almana gerek yok**. Projedeki iOS altyapısı iki hazır bulut hattı üzerinden çalışır:

1. **GitHub Actions (Ücretsiz test derlemesi — imzasız)** — `.github/workflows/ios-ci.yml`
2. **Codemagic (TestFlight ve App Store — imzalı `.ipa`)** — `codemagic.yaml`

Her iki hat da otomatik olarak şunları yapar:
- iOS proje klasörünü (`com.h2hfitness.h2hfitness`) üretir,
- `assets/branding/gym_logo.svg` logosundan 1024×1024 saydam olmayan App Store ikonunu oluşturur,
- Uygulama adını **`H2HFİTNESS`**, minimum sürümü **iOS 13.0+**, telefon arama iznini (`tel:`), şifreleme bildirimini (`ITSAppUsesNonExemptEncryption=false`) ve e-posta giriş dönüş bağlantısını (`h2hfitness://login-callback/`) ayarlar,
- İsteğe bağlı olarak Firebase iOS bildirim dosyasını (`GoogleService-Info.plist`) ve APNs yetkisini ekler,
- `flutter analyze` ve `flutter test` kontrollerini çalıştırır.

---

## Adım 1: GitHub Actions ile ücretsiz iOS derleme testi (Apple hesabı gerekmez)

1. Önce bu projedeki değişiklikleri **GitHub**'a gönder.
2. GitHub deponda **Settings → Secrets and variables → Actions** bölümüne şu 2 değeri ekle:
   - `SUPABASE_URL` → Supabase projenin `https://...supabase.co` adresi
   - `SUPABASE_ANON_KEY` → Supabase **anon / publishable** anahtarı *(`service_role` anahtarını **asla** ekleme!)*
   - *(İsteğe bağlı: bildirim istiyorsan `FIREBASE_IOS_CONFIG`)*
3. GitHub'da **Actions** sekmesi → **`H2HFITNESS iOS unsigned build`** → **Run workflow** düğmesine bas.
4. Yeşil tik çıkarsa iOS kodların, ikonların ve ayarların Apple derlemesinden sorunsuz geçiyor demektir.

---

## Adım 2: Apple Developer & App Store Connect (Gerçek iPhone ve mağaza için)

1. **Apple Developer Program** hesabı aç (yıllık ücretli).
2. **Certificates, Identifiers & Profiles → Identifiers** bölümünde yeni App ID oluştur:
   - **Bundle ID:** `com.h2hfitness.h2hfitness`
   - Bildirim kullanacaksan **Push Notifications** kutusunu işaretle.
3. **App Store Connect → Apps → + New App** diyerek `H2HFİTNESS` uygulamasını oluştur ve aynı Bundle ID'yi seç.
4. **Users and Access → Integrations → App Store Connect API** bölümünden bir API anahtarı (`.p8` dosyası, `Key ID`, `Issuer ID`) oluştur ve güvenli sakla.

---

## Adım 3: İsteğe bağlı Firebase iOS push bildirimleri

Bildirimlerin iPhone'a düşmesini istiyorsan:
1. Firebase konsolunda aynı proje içine **iOS uygulaması** ekle (`com.h2hfitness.h2hfitness`).
2. İndirdiğin **`GoogleService-Info.plist`** dosyasının tüm metnini `FIREBASE_IOS_CONFIG` adıyla GitHub / Codemagic gizli değişkenine yapıştır.
3. Apple'dan aldığın **APNs Authentication Key (`.p8`)** dosyasını Firebase → **Cloud Messaging → Apple app configuration** alanına yükle.

---

## Adım 4: Codemagic ile TestFlight'a yükleme (Mac'siz)

1. **codemagic.io**'da hesap aç ve GitHub deponu bağla (projedeki `codemagic.yaml` dosyası otomatik tanınır).
2. **Team settings → Integrations → App Store Connect** altında **`h2hfitness_asc`** adıyla Apple API anahtarını (`.p8`, `Key ID`, `Issuer ID`) bağla.
3. **Environment variables** içinde **`h2hfitness_ios`** adlı bir grup oluştur ve ekle:
   - `SUPABASE_URL`
   - `SUPABASE_ANON_KEY`
   - *(İsteğe bağlı)* `FIREBASE_IOS_CONFIG` (`GoogleService-Info.plist` içeriği)
4. **`H2HFITNESS iOS TestFlight (Signed IPA)`** iş akışını başlat. Derleme bitince uygulama otomatik olarak **TestFlight**'a düşer ve kendi iPhone'una kurup test edebilirsin.

---

## Adım 5: App Store incelemesine göndermeden önce kontrol listesi

- **Gizlilik politikası adresi:** KVKK + Groq yurt dışı aktarım açıklamasını içeren canlı web adresini (hukukçu onayı sonrası) App Store Connect'e gir.
- **App Privacy etiketleri:** Sağlık/antrenman verileri ve isteğe bağlı AI aktarımı (Groq) için doğru veri beyanlarını doldur.
- **Hesap silme:** Uygulama içi hesap silme talebi akışı mevcut; Apple inceleme notlarında nereden ulaşıldığını belirt.
- **İnceleme test hesabı:** Apple inceleme ekibi için içinde demo verisi olan bir üye test hesabı bilgilerini **App Review Information** alanına yaz.
- **Mağaza görselleri:** TestFlight'taki uygulamadan ekran görüntüleri ve kısa Türkçe açıklama ekle.
- **Supabase Redirect URL:** Supabase → **Authentication → URL Configuration → Redirect URLs** listesine `h2hfitness://login-callback/` adresinin ekli olduğunu doğrula.
