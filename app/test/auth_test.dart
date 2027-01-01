import 'package:flutter_test/flutter_test.dart';
import 'package:debitwatch/auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a new install waits for a name, then remembers it', () async {
    SharedPreferences.setMockInitialValues({});
    final a = Auth();
    await a.init();
    expect(a.signedIn, isFalse);
    await a.start('  Asha ');
    expect(a.signedIn, isTrue);
    expect(a.name, 'Asha');

    final again = Auth();
    await again.init();
    expect(again.signedIn, isTrue);
    expect(again.name, 'Asha');
  });

  test('an install from the guest-button builds goes straight in', () async {
    SharedPreferences.setMockInitialValues({'debitwatch.guest': true});
    final a = Auth();
    await a.init();
    expect(a.signedIn, isTrue);
    expect(a.name, '');
  });

  test('reset brings the welcome screen back', () async {
    SharedPreferences.setMockInitialValues({'debitwatch.name': 'Asha'});
    final a = Auth();
    await a.init();
    await a.reset();
    expect(a.signedIn, isFalse);
    final again = Auth();
    await again.init();
    expect(again.signedIn, isFalse);
  });
}
