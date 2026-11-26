import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sos_attendence_app/providers/auth_provider.dart';
import 'package:sos_attendence_app/services/auth_repository.dart';

/*
 * Is function ka maqsad local account creation aur login behavior test karna hai.
 */
void main() {
  /*
   * Yeh setup har test ke liye preferences ko fresh state mein rakhta hai.
   */
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  /*
   * Yeh test registered credentials, login result aur saved employee name check karta hai.
   */
  test(
    'local dummy login accepts only a registered employee credential',
    () async {
      final repository = LocalAuthRepository();
      final auth = AuthProvider(repository: repository);

      auth.setEmployeeCode('EMP081');
      auth.setPassword('demo-pass');
      expect(await auth.login(), isFalse);
      expect(auth.isAuthenticated, isFalse);

      await auth.createLocalAccount(
        employeeId: 'EMP081',
        name: 'Sana Khan',
        password: 'demo-pass',
      );
      expect(await repository.hasAccount('EMP081'), isTrue);

      auth.setPassword('wrong-pass');
      expect(await auth.login(), isFalse);
      auth.setPassword('demo-pass');
      expect(await auth.login(), isTrue);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.employeeCode, 'EMP081');
      expect(auth.employeeName, 'Sana Khan');
    },
  );

  /*
   * Yeh test duplicate employee ID ke sath account banana rokta hai.
   */
  test('local repository rejects duplicate employee IDs', () async {
    final repository = LocalAuthRepository();
    await repository.createAccount(
      employeeId: 'EMP081',
      name: 'Sana Khan',
      password: 'demo-pass',
    );

    await expectLater(
      repository.createAccount(
        employeeId: 'EMP081',
        name: 'Another Employee',
        password: 'another-pass',
      ),
      throwsA(isA<DuplicateAccountException>()),
    );
  });
}
