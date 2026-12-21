import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/member_ai_assistant.dart';

void main() {
  group('prompt validation', () {
    test('rejects empty and whitespace-only prompts', () {
      expect(MemberAiAssistant.promptError(''), isNotNull);
      expect(MemberAiAssistant.promptError('   '), isNotNull);
    });

    test('accepts the boundary length and rejects longer prompts', () {
      final boundary = 'a' * MemberAiAssistant.maxPromptLength;
      expect(MemberAiAssistant.promptError(boundary), isNull);
      expect(MemberAiAssistant.promptError('${boundary}a'), isNotNull);
    });
  });

  group('access gate', () {
    test('only verified adults with transfer consent are allowed', () {
      expect(
        MemberAiAssistant.access(
          role: 'member',
          consentAccepted: true,
          ageReviewStatus: 'adult_review_recorded',
        ),
        MemberAiAccess.allowed,
      );
      expect(
        MemberAiAssistant.access(
          role: 'member',
          consentAccepted: true,
          ageReviewStatus: 'guardian_review_recorded',
        ),
        MemberAiAccess.adultReviewRequired,
      );
      expect(
        MemberAiAssistant.access(
          role: 'member',
          consentAccepted: true,
          ageReviewStatus: 'pending',
        ),
        MemberAiAccess.adultReviewRequired,
      );
      expect(
        MemberAiAssistant.access(
          role: 'member',
          consentAccepted: false,
          ageReviewStatus: 'adult_review_recorded',
        ),
        MemberAiAccess.consentRequired,
      );
      expect(
        MemberAiAssistant.access(
          role: 'owner',
          consentAccepted: true,
          ageReviewStatus: 'adult_review_recorded',
        ),
        MemberAiAccess.memberOnly,
      );
    });

    test('each blocked state has an actionable message', () {
      for (final access in MemberAiAccess.values) {
        if (access == MemberAiAccess.allowed) continue;
        expect(MemberAiAssistant.accessMessage(access), isNotEmpty);
      }
    });
  });

  group('reply parsing', () {
    test('returns the answer on success', () {
      final reply = MemberAiAssistant.parseReply(200, {'answer': ' Isınma '});

      expect(reply.isAnswer, isTrue);
      expect(reply.answer, 'Isınma');
    });

    test('treats an empty answer as an error', () {
      final reply = MemberAiAssistant.parseReply(200, {'answer': '  '});

      expect(reply.isAnswer, isFalse);
      expect(reply.error, isNotEmpty);
    });

    test('maps the adult gate error', () {
      final reply = MemberAiAssistant.parseReply(403, {
        'error': 'Verified adult eligibility required',
      });

      expect(reply.isAnswer, isFalse);
      expect(reply.error, contains('18 yaş'));
    });

    test('maps the consent gate error', () {
      final reply = MemberAiAssistant.parseReply(403, {
        'error': 'AI kullanım izni gerekli',
      });

      expect(reply.error, contains('AI veri aktarım izni'));
    });

    test('maps rate limits and outages', () {
      expect(MemberAiAssistant.parseReply(429, {}).error, contains('sınır'));
      expect(MemberAiAssistant.parseReply(503, {}).error,
          contains('kullanılamıyor'));
    });

    test('never echoes html or oversized server errors', () {
      final html = MemberAiAssistant.parseReply(400, {
        'error': '<html>stack trace</html>',
      });
      final long = MemberAiAssistant.parseReply(400, {'error': 'x' * 400});

      expect(html.error, isNot(contains('<')));
      expect(long.error, isNot(contains('xxxx')));
    });

    test('does not trust a 200 response with the wrong shape', () {
      final reply = MemberAiAssistant.parseReply(200, ['unexpected']);

      expect(reply.isAnswer, isFalse);
    });
  });
}
