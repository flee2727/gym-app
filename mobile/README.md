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

## Android and iOS Google sign-in

1. Create a **Web application** OAuth client in Google Cloud and add
   `https://YOUR_PROJECT.supabase.co/auth/v1/callback` as an authorized redirect URI.
   If the Google consent screen is in testing, add the accounts that will test sign-in.
2. In Supabase **Authentication → Sign In / Providers → Google**, enable the
   provider and enter the Google client ID and secret there.
3. In **Authentication → URL Configuration**, add the exact redirect
   `h2hfitness://login-callback/google`. Keep `h2hfitness://login-callback/` for
   email confirmation and password reset.

The app opens the Google flow in the browser using Supabase PKCE. The Google
client secret stays in Supabase. Test a Google account on a device and verify the
member onboarding flow and password reset separately.
