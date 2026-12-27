import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class AppConfig {
  AppConfig._();

  static const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      _supabaseUrl.isNotEmpty && _supabaseAnonKey.isNotEmpty;

  static Future<bool> isGoogleSignInEnabled() async {
    final endpoint = Uri.parse(_supabaseUrl).resolve('/auth/v1/settings');
    final response = await http.get(
      endpoint,
      headers: {'apikey': _supabaseAnonKey},
    ).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw StateError('Auth settings are unavailable');
    }
    final settings = jsonDecode(response.body) as Map<String, dynamic>;
    return (settings['external'] as Map?)?['google'] == true;
  }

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
