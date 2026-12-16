import 'package:supabase_flutter/supabase_flutter.dart';

class OnboardingRepository {
  OnboardingRepository(this._client);
  final SupabaseClient _client;

  Future<void> saveOnboarding({
    required Map<String, dynamic> healthAnswers,
    required bool healthConsent,
    required bool kvkkConsent,
    required String kvkkVersion,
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
      {'member_id': user.id, 'consent_kind': 'kvkk', 'version': kvkkVersion, 'accepted': kvkkConsent, 'accepted_at': now},
      {'member_id': user.id, 'consent_kind': 'health_data', 'version': 'v1.1', 'accepted': healthConsent, 'accepted_at': healthConsent ? now : null},
    ]);

    await _client.from('contracts').insert({
      'member_id': user.id,
      'contract_version': 'draft-v1.1',
      'contract_text_hash': '05f403034a19651bb0baf13163ad19ce8c0252fe4afeaefbfab10588997748e',
      'signature_data': signedName.trim(),
      'signed_at': now,
    });
  }

  Future<bool> isComplete() async {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    final settings = await _client.from('gym_settings')
        .select('kvkk_notice,kvkk_notice_version')
        .order('created_at').limit(1);
    if (settings.isEmpty) return false;
    final notice = settings.first['kvkk_notice'] as String?;
    final noticeVersion = settings.first['kvkk_notice_version'] as String?;
    if (notice == null || notice.trim().length < 100 || noticeVersion == null) return false;
    final consents = await _client.from('consents').select('id')
        .eq('member_id', user.id).eq('consent_kind', 'kvkk')
        .eq('version', noticeVersion).eq('accepted', true).limit(1);
    final contract = await _client.from('contracts').select('id').eq('member_id', user.id).limit(1);
    final health = await _client.from('health_forms').select('id,answers').eq('member_id', user.id).limit(1);
    // Health-data consent is optional; declining it must not block gym access.
    final healthRows = health as List;
    final intakeVersion = healthRows.isEmpty ? 0 : ((healthRows.first['answers'] as Map?)?['intake_version'] as num?)?.toInt() ?? 0;
    return consents.isNotEmpty && (contract as List).isNotEmpty && healthRows.isNotEmpty && intakeVersion >= 2;
  }
}
