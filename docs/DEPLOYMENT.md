# Kurulum ve dağıtım notları

## Supabase veritabanı

1. Supabase projesi oluştur.
2. Supabase CLI ile giriş yap ve projeyi bağla:
   `supabase login`
   `supabase link --project-ref PROJECT_REF`
3. Migration'ları sırayla uygula: `supabase db push`
4. Örnek egzersizleri yükle: `supabase db seed`

## QR Edge Function

`supabase functions deploy qr-gateway`

`DOOR_SCANNER_SECRET` değerini uzun, rastgele ve yalnızca kapı kontrolcüsü ile Edge Function arasında bilinen bir sır olarak tanımla. Service-role anahtarını Flutter uygulamasına veya Git deposuna kesinlikle koyma.

Üye QR üretimi için doğrulanmış Supabase kullanıcı oturumu gerekir. Kapı tarayıcısı `redeem` isteğini `x-door-secret` başlığıyla gönderir. Fonksiyon yalnızca yetkili giriş ve check-in sonucu döndürür; fiziksel kilidi doğrudan çalıştırmaz. Kilit kontrolcüsünün marka/modeli, ağ protokolü ve yerel güvenlik gereksinimleri belirlenmeden kapı açma komutu eklenmeyecek.

## Flutter

`cd mobile`
`flutter pub get`
`flutter analyze`
`flutter test`
`flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`

Anon/public key mobil istemcide kullanılabilir; service-role key hiçbir zaman mobil uygulamaya eklenmez.
