import 'package:flutter_test/flutter_test.dart';
import 'package:debitwatch/detector.dart';
import 'package:debitwatch/models.dart';
import 'package:debitwatch/sms_parser.dart';
import 'package:debitwatch/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Card message layouts. The Axis one is a real message reported as missed;
/// the others are written from memory of common formats.
void main() {
  final now = DateTime(2026, 12, 30);

  String axis(String amount, String merchant) =>
      'Spent $amount \nusing Axis Bank Credit Card no. XX4475 on 04-12-26 16:18:54 IST at \n$merchant. \n'
      'Avl limit: INR 3031. Not you? SMS BLOCK 4475 to +919951860002.';

  RawSms axisOn(String amount, int daysAgo) =>
      RawSms('AX-AXISBK-S', axis(amount, 'GOOGLEPLAY'), now.subtract(Duration(days: daysAgo)));

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('reads the reported Axis card message', () {
    final p = parseSms(axis('INR 299', 'GOOGLEPLAY'))!;
    expect(p.name, 'Google Play');
    expect(p.amount, 299);
    expect(p.currency, 'INR');
    expect(p.rail, Rail.card);
  });

  test('takes the charge, not the available limit, and keeps the currency', () {
    final a = parseSms(axis('USD 20', 'OPENAI'))!;
    expect((a.name, a.amount, a.currency), ('ChatGPT', 20, 'USD'));
    final b = parseSms('USD 20.00 spent using ICICI Bank Card XX1234 on 17-Dec-26 on OPENAI *CHATGPT SUBSCR. '
        'Avl Limit: INR 1,20,000.00. If not you, call 18002662.')!;
    expect((b.name, b.amount, b.currency), ('ChatGPT', 20, 'USD'));
  });

  test('reads other card layouts', () {
    (String, double) read(String body) {
      final p = parseSms(body)!;
      return (p.name, p.amount);
    }

    expect(read(axis('INR 649', 'PAY*NETFLIX COM MUMBAI IN')), ('Netflix', 649));
    expect(
        read('Rs.1,999.00 spent on your SBI Credit Card ending 1234 at RAZ*CULTFIT HEALTHCARE on 17/12/26. '
            'Trxn. not done by you? Report at https://sbicard.com/Dispute'),
        ('Cult Fit', 1999));
    expect(
        read('Transaction Successful! INR 299.00 spent on your IDFC FIRST Bank Credit Card ending XX1234 at '
            'GOOGLE PLAY APP PURCHASE on 04 DEC 2026 at 04:18 PM. Avbl Limit: INR 50,000'),
        ('Google Play', 299));
    expect(
        read('Alert: You have spent INR 1,499.00 on your AMEX card ** 41002 at AMAZON PRIME on 11 December 2026 '
            'at 10:10 AM IST. Call 18004190691 if this was not made by you.'),
        ('Amazon Prime', 1499));
    expect(read('INR 139.00 spent on Kotak Credit Card x1234 on 04-DEC-26 at SPOTIFY. Avl limit INR 90,000.'),
        ('Spotify', 139));
    expect(read('Spent INR 850 \nusing Axis Bank Credit Card no. XX4475 on 04-12-26 16:18:54 IST at \nIRON GYM KORAMANGALA. \nAvl limit: INR 3031.'),
        ('Iron Gym Koramangala', 850));
  });

  test('reads a card e-mandate notice as a card payment to the merchant', () {
    final p = parseSms('E-mandate! Rs.649.00 will be deducted on 05/01/27, 00:00:00 For Netflix mandate UMN ab12cd. '
        'To manage, visit https://www.sihub.in/managesi/hdfc')!;
    expect(p.name, 'Netflix');
    expect(p.rail, Rail.card);
    expect(p.explicit, isTrue);
    expect(p.date, DateTime(2027, 1, 5));
  });

  test('one store with several subscriptions gives one find per amount', () {
    final r = detect([
      for (final d in [26, 56, 87]) axisOn('INR 299', d),
      for (final d in [2, 33, 63]) axisOn('INR 130', d),
    ], now);
    expect(r.found.map((f) => f.amount).toSet(), {299, 130});
    expect(r.found.every((f) => f.draftName == ''), isTrue, reason: 'the user is asked which app it is');
  });

  test('a single recent store charge is offered; a pile of them is not', () {
    expect(detect([axisOn('INR 299', 26)], now).found.single.amount, 299);
    final many = [for (var i = 0; i < 6; i++) axisOn('INR ${50 + i * 40}', i * 3 + 1)];
    expect(detect(many, now).found, isEmpty);
  });

  test('a price change does not become a second payment', () {
    RawSms spotify(int amount, int daysAgo) => RawSms('KM-KOTAKB-S',
        'INR $amount.00 spent on Kotak Credit Card x1234 on 04-DEC-26 at SPOTIFY. Avl limit INR 90,000.',
        now.subtract(Duration(days: daysAgo)));
    final r = detect([spotify(119, 120), spotify(119, 90), spotify(139, 60), spotify(139, 30), spotify(139, 1)], now);
    expect(r.found.single.amount, 139);
  });

  test('payees that were paid but not recurring are listed and can be added', () async {
    final s = Store(clock: () => now);
    await s.ingest([
      RawSms('AX-AXISBK-S', axis('INR 850', 'IRON GYM KORAMANGALA'), now.subtract(const Duration(days: 5))),
    ], replace: true);
    expect(s.finds, isEmpty);
    final other = s.lastReport!.others.single;
    expect(other.name, 'Iron Gym Koramangala');
    await s.addCandidate(other);
    expect(s.finds.single.name, 'Iron Gym Koramangala');
    expect(s.lastReport!.others, isEmpty);
  });

  test('a foreign-currency find is saved with the rupee amount the user gives', () async {
    final s = Store(clock: () => now);
    await s.ingest([RawSms('AX-AXISBK-S', axis('USD 20', 'OPENAI'), now.subtract(const Duration(days: 3)))], replace: true);
    final f = s.finds.single;
    expect(f.currency, 'USD');
    await s.accept(f, amount: 1790);
    expect(s.payments.single.amount, 1790);
  });

  test('two store subscriptions are saved as two payments, not a price change', () async {
    final s = Store(clock: () => now);
    await s.ingest([for (final d in [26, 56, 87]) axisOn('INR 299', d)], replace: true);
    await s.accept(s.finds.single, name: 'Truecaller');
    await s.ingest([
      for (final d in [26, 56, 87]) axisOn('INR 299', d),
      for (final d in [2, 33, 63]) axisOn('INR 130', d),
    ], replace: true);
    expect(s.finds.single.amount, 130);
    expect(s.finds.single.matchId, isNull);
  });
}
