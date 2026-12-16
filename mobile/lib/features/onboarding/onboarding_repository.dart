import 'package:supabase_flutter/supabase_flutter.dart';

class OnboardingRepository {
  OnboardingRepository(this._client);
  final SupabaseClient _client;

  Future<void> saveOnboarding({
    required Map<String, dynamic> healthAnswers,
    required bool healthConsent,
    required bool kvkkConsent,
    required String signedName,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Oturum bulunamadı.');

    await _client.from('health_forms').upsert({
      'member_id': user.id,
      'answers': healthAnswers,
      'risk_level': _riskLevel(healthAnswers),
      'submitted_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'member_id');

    final now = DateTime.now().toUtc().toIso8601String();
    await _client.from('consents').insert([
      {'member_id': user.id, 'consent_kind': 'kvkk', 'version': 'v1.0', 'accepted': kvkkConsent, 'accepted_at': now},
      {'member_id': user.id, 'consent_kind': 'health_data', 'version': 'v1.0', 'accepted': healthConsent, 'accepted_at': now},
    ]);

    await _client.from('contracts').insert({
      'member_id': user.id,
      'contract_version': 'v1.0',
      'contract_text_hash': 'PENDING_LEGAL_HASH_V1',
      'signature_data': signedName.trim(),
      'signed_at': now,
    });
  }

  String _riskLevel(Map<String, dynamic> answers) {
    final flags = ['heart_condition', 'blood_pressure', 'diabetes', 'asthma', 'joint_back_issue', 'regular_medication'];
    final count = flags.where((key) => answers[key] == true).length;
    if (count >= 2) return 'high';
    if (count == 1) return 'moderate';
    return 'low';
  }

  Future<bool> isComplete() async {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    final consents = await _client.from('consents').select('consent_kind,accepted').eq('member_id', user.id);
    final contract = await _client.from('contracts').select('id').eq('member_id', user.id).limit(1);
    final health = await _client.from('health_forms').select('id').eq('member_id', user.id).limit(1);
    final accepted = (consents as List).where((row) => row['accepted'] == true).map((row) => row['consent_kind']).toSet();
    return accepted.contains('kvkk') && accepted.contains('health_data') && (contract as List).isNotEmpty && (health as List).isNotEmpty;
  }
}
