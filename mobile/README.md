# Flutter app

## Generate platform folders
This repository contains the Dart application skeleton. Generate the native Android/iOS runner folders with a current Flutter SDK:

```bash
cd mobile
flutter create --platforms=android,ios .
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

Use only the Supabase publishable/anon key in the client. Never use the service-role key here.
