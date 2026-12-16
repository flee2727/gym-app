import 'package:supabase_flutter/supabase_flutter.dart';
class AuthRepository {
  AuthRepository(this._client);
  final SupabaseClient _client;
  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;
  Session? get currentSession => _client.auth.currentSession;
  Future<void> signIn({required String email, required String password}) async {
    await _client.auth.signInWithPassword(email: email.trim(), password: password);
  }
  Future<bool> signUp({required String fullName, required String email, required String password}) async {
    final response = await _client.auth.signUp(email: email.trim(), password: password,
      data: {'full_name': fullName.trim(), 'role': 'member'});
    return response.session != null;
  }
  Future<void> signOut() => _client.auth.signOut();
  Future<void> resetPassword(String email) => _client.auth.resetPasswordForEmail(email.trim());
}
