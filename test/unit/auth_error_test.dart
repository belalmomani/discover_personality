import 'package:discover_personality/features/auth/auth_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

void main() {
  test('network failures show a friendly message, not the raw exception', () {
    final m = authErrorMessage(AuthException(
        "ClientException with SocketException: Failed host lookup: 'x.supabase.co' (OS Error: No address associated with hostname, errno = 7)"));
    expect(m, contains('تعذر الاتصال'));
    expect(m, isNot(contains('supabase')));
  });

  test('common sign-in errors are translated', () {
    expect(authErrorMessage(AuthException('Invalid login credentials')), contains('غير صحيحة'));
    expect(authErrorMessage(AuthException('User already registered')), contains('مسجّل مسبقًا'));
    expect(authErrorMessage(AuthException('Something odd')), contains('تعذر إكمال العملية'));
  });
}
