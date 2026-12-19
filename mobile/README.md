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

## Health data integration (opt-in)

The member activity screen can read today's step count, active energy and walking distance from:
- Android: Health Connect (Google Fit's legacy API is not used).
- iOS: Apple HealthKit.

The app requests read-only access only after the member taps 'Sağlık uygulamasını bağla'. Optional distance and resting-heart-rate access is requested separately. These values stay on-device; only steps may be explicitly shared through the separate member-controlled sharing feature. If permission is denied or later revoked, the app continues to work without device activity data.

### Android
The Android runner needs ACTIVITY_RECOGNITION, READ_STEPS, READ_DISTANCE and READ_RESTING_HEART_RATE permissions, the Health Connect permission-rationale intent filter, and a FlutterFragmentActivity MainActivity. The CI workflow applies these changes to its generated Android runner. When generating a local runner, apply the same entries to android/app/src/main/AndroidManifest.xml and change MainActivity to extend FlutterFragmentActivity.

Android 14+ includes Health Connect in the system. On Android 13 and earlier, the member may need to install/update Health Connect. The app should handle unavailable devices and denied permissions without blocking other features.

### iOS
Generate the iOS runner with 'flutter create --platforms=ios .' and open ios/Runner.xcworkspace in Xcode. Add the HealthKit capability to the Runner target. Add this read-purpose description to ios/Runner/Info.plist:

    <key>NSHealthShareUsageDescription</key>
    <string>H2HFITNESS, günlük aktivite özetini göstermek için Apple Sağlık verilerini izninle okur.</string>

No HealthKit write permission is requested. Verify the HealthKit capability and permission prompt on a physical iPhone; simulator data is not a substitute for device validation.