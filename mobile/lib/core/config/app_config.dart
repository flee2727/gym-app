import 'package:supabase_flutter/supabase_flutter.dart';

class AppConfig {
  AppConfig._();

  static const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      _supabaseUrl.isNotEmpty && _supabaseAnonKey.isNotEmpty;

  static Future<void> initializeSupabase() async {
    if (!isConfigured) return;

    await Supabase.initialize(
      url: _supabaseUrl,
      anonKey: _supabaseAnonKey,
      // Auth links are handled once in main.dart; the SDK's own observer
      // would exchange the same PKCE code a second time.
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
    );
  }
}
