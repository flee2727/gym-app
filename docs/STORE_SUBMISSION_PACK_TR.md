# H2HFITNESS — Mağaza gönderim paketi (Türkçe)

Bu dosya, Play Console ve App Store Connect'e girilecek metinleri ve inceleme
notlarını tek yerde toplar. Mağaza formlarındaki alanların son hali, gönderim
öncesinde işletme ve hukuk tarafından onaylanmalıdır.

## 1. Uygulama kimliği

| Alan | Değer |
|---|---|
| Görünen ad | H2HFITNESS |
| Android paketi | `com.h2hfitness.h2hfitness` |
| iOS bundle | `com.h2hfitness.h2hfitness` |
| Sürüm | `1.0.0+4` (yayın öncesi son sürüm kontrol edilmeli) |
| Kategori | Health & Fitness |
| Fiyat | Ücretsiz |
| Uygulama içi satın alma | Yok (üyelik ödemesi salon tarafından yönetiliyor) |
| Reklam | Yok |

## 2. Mağaza metinleri

### Kısa açıklama (80 karakter hedefi)

> Salon üyeliğini, antrenmanlarını, ölçümlerini ve PT iletişimini tek yerde yönet.

### Tam açıklama

> H2HFITNESS, spor salonu üyeleri ve salon ekibi için geliştirilmiş bir üyelik
> ve antrenman yönetimi uygulamasıdır.
>
> Üyeler; üyelik bilgilerini, yoklama kayıtlarını, antrenman ve ölçümlerini,
> haftalık hizmet planlarını, PT mesajlarını ve salon duyurularını uygulamadan
> takip edebilir. İsteğe bağlı sağlık ve ölçüm özellikleri yalnızca ayrı açık
> rıza ile açılır.
>
> Salon ekibi; üye ve personel kayıtlarını, ders/randevu takvimini, yoklamayı,
> paketleri ve raporları yetkileri ölçüsünde yönetebilir. Sağlık verilerine
> erişim ayrı rıza ve yetki kontrollerine tabidir.
>
> Bildirim izni isteğe bağlıdır. Uygulama içi bildirim kutusu, izin verilmese de
> çalışmaya devam eder.

### Anahtar kelimeler (iOS)

`spor salonu, fitness, antrenman, PT, üyelik, ölçüm, sağlık, salon yönetimi`

## 3. Zorunlu URL'ler

- Gizlilik politikası: https://flee2727.github.io/gym-app/privacy-policy.html
- Kullanım koşulları: https://flee2727.github.io/gym-app/terms-of-service.html
- Hesap silme: https://flee2727.github.io/gym-app/account-deletion.html
- Destek: `mailto:h2hfitness.destek@gmail.com`
- Pazarlama URL'si: https://flee2727.github.io/gym-app/ (yönetim paneli; public
  landing page değilse mağazada kullanılmamalı)

## 4. Veri güvenliği / gizlilik etiketleri

Play Console “Data safety” ve App Store “App Privacy” formları aşağıdaki
gerçek davranışla eşleşmelidir:

| Veri | Amaç | Zorunlu mu? | Üçüncü tarafla paylaşım |
|---|---|---|---|
| Ad, e-posta, telefon | Hesap, üyelik, iletişim | Evet | Barındırma/kimlik sağlayıcısı |
| Üyelik ve yoklama | Hizmetin yürütülmesi | Evet | Hayır (barındırma hariç) |
| Sağlık formu, ölçüm | Güvenli antrenman, isteğe bağlı özellik | Hayır, açık rıza | AI özelliği kullanılırsa Groq |
| Antrenman/beslenme kaydı | Kişisel takip | Hayır | AI özelliği kullanılırsa Groq |
| Cihaz bildirim kimliği | Push bildirimi | Hayır, izinle | Firebase/Google |
| AI soruları | İsteğe bağlı asistan | Hayır, ayrı izin | Groq (yurt dışı) |

Not: Sağlık verisi ve AI aktarımı varsayılan olarak kapalıdır. Reklam/izleme
amaçlı profilleme yoktur.

## 5. Ekran görüntüsü planı

1. Üye ana ekranı: üyelik durumu ve hızlı işlemler.
2. Haftalık hizmet planı / aktif program.
3. Gelişim ve ölçüm takibi.
4. PT mesajları veya danışan detayı.
5. Bildirim kutusu ve okunmamış sayacı.
6. Profil → gizlilik, hesap silme ve destek ekranı.

Ekran görüntüleri gerçek cihazdan alınmalı; sağlık verisi, gerçek üye adı veya
telefon numarası görünmemelidir. Demo veri kullanılmalıdır.

## 6. İnceleme notları (App Store / Play)

- Demo üye hesabı: `[mağaza incelemesi için doldurulacak]`
- Demo şifre: `[mağaza incelemesi için doldurulacak]`
- Sağlık/HealthKit: Uygulama yalnızca **okuma** yapar (adım, mesafe, nabız,
  uyku, egzersiz). Veri yazmaz, reklam veya satış için kullanmaz.
- Health Connect: İzinler yalnızca kullanıcı ilgili ekranı açtığında istenir.
- Bildirim izni: Zorunlu değildir; uygulama içi bildirim kutusu izinsiz çalışır.
- AI: Spor asistanı ve öğün analizi isteğe bağlıdır; ayrı açık rıza ve yetişkin
  doğrulaması olmadan çalışmaz.
- Hesap silme: Profil → Gizlilik ve açık rıza → “Hesabımı kalıcı olarak sil”.
  Ayrıca web sayfası ve destek e-postası vardır.
- Yaş: Reşit olmayan kullanıcılar için veli doğrulaması tamamlanmadan hassas
  özellikler açılmaz.

## 7. Gönderim öncesi kalan dış adımlar

- [ ] `20261225120000_member_self_deletion.sql` migration'ını canlıya uygula.
- [ ] Google Play geliştirici hesabının **organizasyon** hesabı olduğunu doğrula.
- [ ] App Links / Universal Links için release imza SHA-256 ve Apple Team ID ile
      `assetlinks.json` / `apple-app-site-association` dosyalarını yayınla.
- [ ] İşletme ticari unvanı, adresi ve VERBİS bilgisini hukuk onayıyla tamamla.
- [ ] Demo üye hesabı oluştur ve inceleme notlarına ekle.
- [ ] Ekran görüntülerini gerçek cihazdan al.
- [ ] Play Console ve App Store Connect formlarını doldur.
- [ ] Fiziksel cihazda push, HealthKit/Health Connect, hesap silme ve küçük ekran
      testlerini yap.
