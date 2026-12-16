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

    // Do not persist sensitive health answers unless the member explicitly opts in.
    final safeAnswers = <String, dynamic>{
      'sport_history': healthAnswers['sport_history'],
      'health_data_shared': healthConsent,
      'intake_version': 2,
      if (healthConsent) ...healthAnswers,
    };
    await _client.from('health_forms').upsert({
      'member_id': user.id,
      'answers': safeAnswers,
      // This is a self-reported intake form, not a medical risk assessment.
      'risk_level': 'unknown',
      'submitted_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'member_id');

    final now = DateTime.now().toUtc().toIso8601String();
    await _client.from('consents').insert([
      {'member_id': user.id, 'consent_kind': 'kvkk', 'version': 'v1.1', 'accepted': kvkkConsent, 'accepted_at': now},
      {'member_id': user.id, 'consent_kind': 'health_data', 'version': 'v1.1', 'accepted': healthConsent, 'accepted_at': healthConsent ? now : null},
    ]);

    await _client.from('contracts').insert({
      'member_id': user.id,
      'contract_version': 'draft-v1.1',
      'contract_text_hash': '5152b60736d2b77bcc9b9a2be2feca424def37816bec76006d6af8f0fc64446e',
      'signature_data': signedName.trim(),
      'signed_at': now,
    });
  }

  Future<bool> isComplete() async {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    final consents = await _client.from('consents').select('consent_kind,accepted').eq('member_id', user.id);
    final contract = await _client.from('contracts').select('id').eq('member_id', user.id).limit(1);
    final health = await _client.from('health_forms').select('id,answers').eq('member_id', user.id).limit(1);
    final accepted = (consents as List).where((row) => row['accepted'] == true).map((row) => row['consent_kind']).toSet();
    // Health-data consent is optional; declining it must not block gym access.
    final healthRows = health as List;
    final intakeVersion = healthRows.isEmpty ? 0 : ((healthRows.first['answers'] as Map?)?['intake_version'] as num?)?.toInt() ?? 0;
    return accepted.contains('kvkk') && (contract as List).isNotEmpty && healthRows.isNotEmpty && intakeVersion >= 2;
  }
}
