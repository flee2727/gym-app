import 'package:supabase_flutter/supabase_flutter.dart';

import 'password_recovery.dart';
import 'password_security.dart';
import '../../core/services/push_device_service.dart';

const mobileAuthRedirect = 'h2hfitness://login-callback/';

class AuthRepository {
  AuthRepository(this._client);
  final SupabaseClient _client;

  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;
  Session? get currentSession => _client.auth.currentSession;

  Future<void> signIn({required String email, required String password}) async {
    await _client.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<bool> signUp({required String fullName, required String email, required String password}) async {
    await verifyNewPassword(password);
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim(), 'role': 'member'},
      emailRedirectTo: mobileAuthRedirect,
    );
    return response.session != null;
  }

  Future<void> signOut() async {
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
  }

  Future<void> updatePassword(String password) =>
      passwordRecovery.complete(_client.auth.currentUser?.id, () async {
        await verifyNewPassword(password);
        await _client.auth.updateUser(UserAttributes(password: password));
      });

  Future<void> cancelPasswordRecovery() => passwordRecovery.cancel(() async {
        if (_client.auth.currentSession != null) {
          await signOut();
        }
      });
}
