import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AppConfig {
  AppConfig._();

  static const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const _supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get isConfigured =>
      _supabaseUrl.isNotEmpty && _supabasePublishableKey.isNotEmpty;

  static Future<void> initializeSupabase() async {
    if (!isConfigured) return;

    // Mobile apps are public clients. Never embed sb_secret_ or service_role
    // credentials here; privileged keys belong only in trusted server secrets.
    if (!_supabasePublishableKey.startsWith('sb_publishable_')) {
      throw StateError(
        'Invalid Supabase client key. Set SUPABASE_PUBLISHABLE_KEY to an '
        'sb_publishable_ key. Secret/service_role keys must never be used '
        'inside the mobile app.',
      );
    }

    await Supabase.initialize(
      url: _supabaseUrl,
      publishableKey: _supabasePublishableKey,
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: kIsWeb),
    );
  }
}
