import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/password_recovery_store.dart';
import '../../core/services/push_device_service.dart';

const mobileAuthRedirect = 'h2hfitness://login-callback/';

class AuthRepository {
  AuthRepository(this._client);
  final SupabaseClient _client;

  static bool passwordRecoveryPending = false;

  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;
  Session? get currentSession => _client.auth.currentSession;

  Future<void> signIn({required String email, required String password}) async {
    await _clearRecoveryState();
    await _client.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<bool> signUp({required String fullName, required String email, required String password}) async {
    await _clearRecoveryState();
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim(), 'role': 'member'},
      emailRedirectTo: mobileAuthRedirect,
    );
    return response.session != null;
  }

  Future<void> signOut() async {
    await _clearRecoveryState();
    try {
      await PushDeviceService.instance.unregisterBeforeSignOut();
    } finally {
      await _client.auth.signOut();
    }
  }

  Future<void> resetPassword(String email) async {
    await _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: mobileAuthRedirect,
    );
    try {
      await PasswordRecoveryStore.markRequested();
    } catch (_) {}
  }

  Future<void> updatePassword(String password) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: password));
    } catch (_) {
      passwordRecoveryPending = true;
      rethrow;
    }
    await _clearRecoveryState();
  }

  Future<void> _clearRecoveryState() async {
    passwordRecoveryPending = false;
    try {
      await PasswordRecoveryStore.clear();
    } catch (_) {}
  }
}
