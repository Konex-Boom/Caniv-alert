import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:caniv_alert/repositories/auth_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'canivalert_auth_user_id': 'admin_default',
    }),
  );
  test('a persisted legacy admin ID cannot restore a session', () async {
    expect(await AuthRepository().restoreSession(), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('canivalert_auth_user_id'), isNull);
  });
  test(
    'a password login fails closed when remote Auth is unavailable',
    () async {
      await expectLater(
        AuthRepository().login(
          email: 'test@example.test',
          password: 'anything',
        ),
        throwsA(isA<Exception>()),
      );
    },
  );
}
