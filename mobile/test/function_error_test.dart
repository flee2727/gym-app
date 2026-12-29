import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/utils/function_error.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('uses the Edge Function error detail', () {
    expect(
      functionErrorMessage(
        const FunctionException(
          status: 403,
          details: {'error': 'AI kullanım izni gerekli'},
        ),
        fallback: 'fallback',
      ),
      'AI kullanım izni gerekli',
    );
  });

  test('hides arbitrary server reason phrases', () {
    expect(
      functionErrorMessage(
        const FunctionException(status: 503, reasonPhrase: 'Service unavailable'),
        fallback: 'fallback',
      ),
      'fallback',
    );
  });

  test('never returns raw database errors', () {
    expect(functionErrorMessage(const FunctionException(status: 500,
      details: {'error': 'postgres internal stack trace'}), fallback: 'fallback'), 'fallback');
  });
  test('uses the fallback for unknown errors', () {
    expect(
      functionErrorMessage(Exception('network'), fallback: 'fallback'),
      'fallback',
    );
  });
}
