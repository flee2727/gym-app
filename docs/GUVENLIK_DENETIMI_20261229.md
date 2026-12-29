# Yayın öncesi güvenlik kontrolü — 29 Aralık 2026

| Madde | Sonuç | Kanıt / takip |
|---|---|---|
| KVKK kayıt formu | PR içinde iyileştirildi | mobile/lib/features/auth/auth_screen.dart, onboarding_screen.dart; işletme kimliği hukuk onayı gerekir. |
| RLS | Canlıda 55/55 public tablo etkin | Supabase katalog sorgusu. 7 RLS açık/politikasız tablo uyarısı, servis/kapalı tablolar için kasıtlı olabilir; 2 anonim ve 64 girişli SECURITY DEFINER uyarısı fonksiyon bazlı incelenmeli. |
| İstemci anahtarı | Web publishable; mobil CI koruması eklendi | admin-web/index.html, mobile/scripts/validate_public_supabase_key.py. Geçmiş commit ve APK taraması ayrı doğrulanmalı. |
| Veri ihlali | Teknik prosedür hazır | docs/VERI_IHLALI_MUDAHALE_TR.md; alarm, sorumlu ve operasyon tatbikatı bekliyor. |
| Pazarlama | Gönderim kodu bulunmadı | Kampanya e-posta/SMS açılmadan kanal bazlı izin, ret/İYS süreci. |
| Ödeme | Fiyat kataloğu, uygulama içi ödeme bulunmadı | mobile/lib/features/member/member_pricing_screen.dart; ödeme eklenirse ön bilgilendirme ve onay gerekli. |
| Harici kaynaklar | Kısmen | Mobil fontlar mobile/assets/fonts altında ve pubspec.yaml ile paketleniyor. Web admin-web/index.html, jsDelivr üzerinden Supabase JS modülü yüklüyor. Yerel paket/bundle ile değiştirme ve dağıtım testleri önerilir. Groq, Firebase, Supabase, Pwned Passwords işlevsel dış servislerdir; aktarım ve sağlayıcı sözleşmeleri ayrı değerlendirilmelidir. |
| AI veri maskeleme | PR içinde iyileştirildi | supabase/functions/_shared/ai_privacy.ts ve üç AI Edge Function. Serbest metin filtrelemesi tam anonimlik sağlamaz. Canlı fonksiyonların sürümleri farklı; karşılaştırma ve testten sonra dağıtılmalıdır. |

Bu bir teknik denetimdir. Mevzuata tam uyum veya bütün olası güvenlik açıklarının yokluğu garantisi değildir.
