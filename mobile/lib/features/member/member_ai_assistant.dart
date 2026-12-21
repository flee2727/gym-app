enum MemberAiAccess {
  allowed,
  consentRequired,
  adultReviewRequired,
  memberOnly
}

class MemberAiReply {
  const MemberAiReply.answer(String value)
      : answer = value,
        error = null;
  const MemberAiReply.error(String value)
      : error = value,
        answer = null;

  final String? answer;
  final String? error;

  bool get isAnswer => answer != null;
}

/// Client-side mirror of the server AI gate. The server remains authoritative.
class MemberAiAssistant {
  static const noticeVersion = 'v1';
  static const maxPromptLength = 1200;
  static const _fallback =
      'Asistan şu anda kullanılamıyor. Lütfen daha sonra tekrar dene.';

  static String? promptError(String raw) {
    final prompt = raw.trim();
    if (prompt.isEmpty) return 'Mesajını yaz.';
    if (prompt.length > maxPromptLength) {
      return 'Mesaj en fazla $maxPromptLength karakter olabilir.';
    }
    return null;
  }

  static MemberAiAccess access({
    required String? role,
    required bool consentAccepted,
    required String? ageReviewStatus,
  }) {
    if (role != 'member') return MemberAiAccess.memberOnly;
    if (ageReviewStatus != 'adult_review_recorded') {
      return MemberAiAccess.adultReviewRequired;
    }
    if (!consentAccepted) return MemberAiAccess.consentRequired;
    return MemberAiAccess.allowed;
  }

  static String accessMessage(MemberAiAccess access) => switch (access) {
        MemberAiAccess.allowed => '',
        MemberAiAccess.memberOnly =>
          'AI asistanı yalnızca üye hesapları için kullanılabilir.',
        MemberAiAccess.adultReviewRequired =>
          'AI asistanı için 18 yaş üstü doğrulaması gerekir. Profil > Yaş doğrulama bölümünden durumunu görebilirsin.',
        MemberAiAccess.consentRequired =>
          'AI kullanmak için Profil > AI veri aktarım izni bölümünden izin ver.',
      };

  static MemberAiReply parseReply(int status, Object? data) {
    if (status == 200 && data is Map && data['answer'] is String) {
      final answer = (data['answer'] as String).trim();
      if (answer.isNotEmpty) return MemberAiReply.answer(answer);
      return const MemberAiReply.error(_fallback);
    }

    final serverError = data is Map ? _clean(data['error']) : null;
    if (status == 401) {
      return const MemberAiReply.error(
          'Oturumun sona erdi. Yeniden giriş yap.');
    }
    if (status == 403) {
      final lowered = (serverError ?? '').toLowerCase();
      if (lowered.contains('adult') || lowered.contains('yaş')) {
        return MemberAiReply.error(
            accessMessage(MemberAiAccess.adultReviewRequired));
      }
      if (lowered.contains('izin') || lowered.contains('izni')) {
        return MemberAiReply.error(
            accessMessage(MemberAiAccess.consentRequired));
      }
      if (lowered.contains('kapalı')) {
        return const MemberAiReply.error('AI özelliği şu anda kapalı.');
      }
      return const MemberAiReply.error('Bu işlem için yetkin yok.');
    }
    if (status == 413) {
      return const MemberAiReply.error('Mesaj çok uzun.');
    }
    if (status == 429) {
      return const MemberAiReply.error(
          'AI kullanım sınırına ulaştın. Bir süre sonra tekrar dene.');
    }
    if (status == 503) {
      return const MemberAiReply.error('AI servisi şu anda kullanılamıyor.');
    }
    if (serverError != null && status < 500) {
      return MemberAiReply.error(serverError);
    }
    return const MemberAiReply.error(_fallback);
  }

  static String? _clean(Object? value) {
    if (value is! String) return null;
    final cleaned = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty || cleaned.length > 160) return null;
    if (cleaned.contains('<')) return null;
    return cleaned;
  }
}
