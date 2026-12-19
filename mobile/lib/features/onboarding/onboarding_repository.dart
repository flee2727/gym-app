import 'package:supabase_flutter/supabase_flutter.dart';

class OnboardingRepository {
  OnboardingRepository(this._client);
  final SupabaseClient _client;

  Future<void> saveOnboarding({
    required Map<String, dynamic> healthAnswers,
    required bool healthConsent,
    required String kvkkVersion,
    required String contractVersion,
    required String signedName,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Oturum bulunamadı.');

    await _client.rpc('complete_member_onboarding', params: {
      'p_health_answers': healthAnswers,
      'p_health_consent': healthConsent,
      'p_kvkk_version': kvkkVersion,
      'p_contract_version': contractVersion,
      'p_signed_name': signedName.trim(),
    });
  }

  Future<bool> isComplete() async {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    final settings = await _client.from('gym_settings')
        .select('kvkk_notice,kvkk_notice_version,membership_contract_text,membership_contract_version')
        .order('created_at').limit(1);
    if (settings.isEmpty) return false;
    final notice = settings.first['kvkk_notice'] as String?;
    final noticeVersion = settings.first['kvkk_notice_version'] as String?;
    final contractText = settings.first['membership_contract_text'] as String?;
    final contractVersion = settings.first['membership_contract_version'] as String?;
    if (notice == null || notice.trim().length < 100 || noticeVersion == null ||
        contractText == null || contractText.trim().length < 200 || contractVersion == null) return false;
    final rows = await Future.wait([
      _client.from('consents').select('id').eq('member_id', user.id).eq('consent_kind', 'kvkk')
        .eq('version', noticeVersion).eq('accepted', true).limit(1),
      _client.from('contracts').select('id').eq('member_id', user.id).eq('contract_version', contractVersion).limit(1),
      _client.from('health_forms').select('id,answers').eq('member_id', user.id).limit(1),
    ]);
    final consents = rows[0], contract = rows[1], health = rows[2];
    // Health-data consent is optional; declining it must not block gym access.
    final healthRows = health as List;
    final intakeVersion = healthRows.isEmpty ? 0 : ((healthRows.first['answers'] as Map?)?['intake_version'] as num?)?.toInt() ?? 0;
    return consents.isNotEmpty && (contract as List).isNotEmpty && healthRows.isNotEmpty && intakeVersion >= 2;
  }
}
