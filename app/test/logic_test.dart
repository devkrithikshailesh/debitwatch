import 'package:flutter_test/flutter_test.dart';
import 'package:debitwatch/detector.dart';
import 'package:debitwatch/format.dart';
import 'package:debitwatch/models.dart';
import 'package:debitwatch/sample_data.dart';
import 'package:debitwatch/sms_parser.dart';
import 'package:debitwatch/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final today = DateTime(2027, 1, 1);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('rupees', () {
    test('uses Indian digit grouping', () {
      expect(rupees(499), '₹499');
      expect(rupees(10939), '₹10,939');
      expect(rupees(452300), '₹4,52,300');
      expect(rupees(12345678), '₹1,23,45,678');
      expect(rupees(199.5), '₹199.50');
    });
  });

  group('parseSms', () {
    test('reads a UPI AutoPay notice', () {
      final p = parseSms('UPI AutoPay of Rs 199.00 to AUDIBLE is scheduled on 09-01-27.')!;
      expect(p.name, 'Audible');
      expect(p.amount, 199);
      expect(p.rail, Rail.upi);
      expect(p.date, DateTime(2027, 1, 9));
    });

    test('reads a card standing instruction with a grouped amount', () {
      final p = parseSms('Rs 1,250.00 will be debited from your card ending 4821 on '
          '11-01-27 towards CULT FIT for your standing instruction.')!;
      expect(p.name, 'Cult Fit');
      expect(p.amount, 1250);
      expect(p.rail, Rail.card);
    });

    test('falls back to an unknown merchant for a NACH notice with no name', () {
      final p = parseSms('NACH debit of Rs 2,340.00 towards your policy premium is due on 15-01-27.')!;
      expect(p.name, unknownMerchant);
      expect(p.rail, Rail.nach);
      expect(p.amount, 2340);
    });

    test('reads a date written with a month name', () {
      final p = parseSms('INR 499 will be debited via UPI AutoPay to Netflix on 3 Jan 2027')!;
      expect(p.name, 'Netflix');
      expect(p.date, DateTime(2027, 1, 3));
    });

    test('ignores OTPs, failures and ordinary spends', () {
      expect(parseSms('Your OTP for UPI AutoPay mandate is 482913.'), isNull);
      expect(parseSms('UPI AutoPay of Rs 199 to AUDIBLE failed due to insufficient balance'), isNull);
    });

    test('reads an ordinary spend without calling it recurring', () {
      final p = parseSms('Rs 450.00 spent on your card ending 4821 at SWIGGY')!;
      expect(p.name, 'Swiggy');
      expect(p.explicit, isFalse);
    });

    test('drops adverts, loan offers, credits and bill reminders', () {
      expect(parseSms('Get Rs 500 cashback on your Netflix subscription at just Rs 149/month. T&C apply.'), isNull);
      expect(parseSms('Netflix at Rs 149 per month! Set up AutoPay today and save more.'), isNull);
      expect(parseSms('You are pre-approved for a loan of Rs 5,00,000. EMI starting Rs 4,999. Apply now.'), isNull);
      expect(parseSms('Rs 25,000.00 credited to your A/c XX1234 on 01-01-27. Ref 123456.'), isNull);
      expect(parseSms('Your card XX4821 bill of Rs 12,400 is due on 05-01-27. Pay now.'), isNull);
      expect(parseSms('Rs 499 debited from A/c XX1234 to NETFLIX. Ref 1234567', sender: 'VM-HDFCBK-P'), isNull);
    });

    test('reads merchants from several bank layouts', () {
      String? name(String body) => parseSms(body)?.name;
      expect(name('Sent Rs.499.00\nFrom HDFC Bank A/C *1234\nTo NETFLIX\nOn 01/01/27\nRef 412345678901'), 'Netflix');
      expect(name('ICICI Bank Acct XX123 debited for Rs 139.00 on 01-Jan-27; SPOTIFY INDIA credited. UPI:412345678901.'), 'Spotify');
      expect(name('Dear UPI user A/C X1234 debited by 1800.0 on date 01Jan27 trf to GREEN YOGA STUDIO Refno 412345678901. -SBI'), 'Green Yoga Studio');
      expect(name('INR 649.00 debited\nA/c no. XX1234\n01-01-27, 10:10:10\nUPI/P2M/412345678901/OPENAI\nNot you? SMS BLOCKUPI'), 'ChatGPT');
      expect(name('Spent Rs.1999 On HDFC Bank Card 1234 At ADOBE SYSTEMS On 2027-01-17:10:10:10'), 'Adobe');
      expect(name('Sent Rs.250.00 from Kotak Bank AC X1234 to gymfit.payu@icici on 01-01-27.UPI Ref 412345678901.'), 'Gymfit');
      expect(name('Your A/c XX1234 is debited with INR 5,000.00 on 03-01-27 towards ACH D- HDFC MUTUAL FUND-88213.'), 'Hdfc Mutual Fund');
    });
  });

  group('detect', () {
    RawSms debit(String to, num amount, int daysAgo) => RawSms(
        'AX-HDFCBK-S',
        'Sent Rs.$amount\nFrom HDFC Bank A/C *1234\nTo $to\nOn 01/01/27\nRef 412345678901',
        today.subtract(Duration(days: daysAgo)));

    test('finds a monthly payment from three equal debits', () {
      final r = detect([debit('GREEN YOGA', 1800, 62), debit('GREEN YOGA', 1800, 31), debit('GREEN YOGA', 1800, 1)], today);
      expect(r.found.single.name, 'Green Yoga');
      expect(r.found.single.cycle, Cycle.monthly);
      expect(r.found.single.count, 3);
    });

    test('two equal debits a month apart are not enough', () {
      expect(detect([debit('GREEN YOGA', 1800, 31), debit('GREEN YOGA', 1800, 1)], today).found, isEmpty);
    });

    test('a shop used often is not recurring because amounts repeat', () {
      final msgs = [
        for (var i = 0; i < 12; i++) debit('SWIGGY', 200 + i * 37, i * 6 + 2),
        debit('SWIGGY', 249, 61), debit('SWIGGY', 249, 31), debit('SWIGGY', 249, 1),
      ];
      expect(detect(msgs, today).found, isEmpty);
    });

    test('a known subscription counts after one charge', () {
      final r = detect([debit('NETFLIX', 499, 3)], today);
      expect(r.found.single.name, 'Netflix');
    });

    test('a quarterly payment needs two charges', () {
      final r = detect([debit('CITY WATER BOARD', 900, 95), debit('CITY WATER BOARD', 900, 4)], today);
      expect(r.found.single.cycle, Cycle.quarterly);
    });

    test('payments that stopped months ago are left out', () {
      final r = detect([debit('OLD GYM', 999, 200), debit('OLD GYM', 999, 170), debit('OLD GYM', 999, 140)], today);
      expect(r.found, isEmpty);
    });

    test('a notice and its debit count as one charge', () {
      final r = detect([
        RawSms('AX-HDFCBK-S', 'UPI AutoPay of Rs 199.00 to AUDIBLE is scheduled on 02-01-27.', today),
        debit('AUDIBLE', 199, -1),
      ], today);
      expect(r.found.single.count, 1);
    });

    test('infers the kind of payment', () {
      final r = detect([
        RawSms('AX-HDFCBK-S', 'Your A/c XX1234 is debited with INR 5,000.00 on 03-01-27 towards ACH D- HDFC MUTUAL FUND-88213.', today),
      ], today);
      expect(r.found.single.kind, Kind.investment);
      expect(r.found.single.rail, Rail.nach);
    });

    test('reports debits it could not name', () {
      final r = detect([RawSms('AX-HDFCBK-S', 'Rs 450.00 debited from A/c XX1234. Avl bal Rs 9,000.', today)], today);
      expect(r.report.unnamedCount, 1);
      expect(r.report.unnamed.single, contains('xxxx'));
    });
  });

  group('Payment.occurrences', () {
    test('a monthly payment falls once in a month', () {
      final p = Payment(id: 'a', name: 'N', amount: 1, cycle: Cycle.monthly, rail: Rail.upi, kind: Kind.subscription, nextDate: DateTime(2027, 3, 31));
      expect(p.occurrences(DateTime(2027, 1), DateTime(2027, 2)), [DateTime(2027, 1, 31)]);
    });

    test('a yearly payment is absent from other months', () {
      final p = Payment(id: 'a', name: 'N', amount: 1, cycle: Cycle.yearly, rail: Rail.card, kind: Kind.subscription, nextDate: DateTime(2027, 6, 12));
      expect(p.occurrences(DateTime(2027, 1), DateTime(2027, 2)), isEmpty);
      expect(p.occurrences(DateTime(2027, 6), DateTime(2027, 7)), hasLength(1));
    });

    test('a weekly payment falls several times in a month', () {
      final p = Payment(id: 'a', name: 'N', amount: 1, cycle: Cycle.weekly, rail: Rail.upi, kind: Kind.subscription, nextDate: DateTime(2027, 1, 1));
      expect(p.occurrences(DateTime(2027, 1), DateTime(2027, 2)), hasLength(5));
    });
  });

  group('Store', () {
    Future<Store> sampleStore() async {
      final s = Store(clock: () => today);
      await s.replaceAll(samplePayments(today));
      return s;
    }

    test('totals the month and splits it by rail', () async {
      final s = await sampleStore();
      // Every sample payment is due in January except nothing: all 10 paid
      // ones fall within 26 days of 1 Jan.
      expect(s.railTotal(Rail.upi), 499 + 299 + 149 + 139 + 130);
      expect(s.railTotal(Rail.card), 1999 + 1499 + 75);
      expect(s.railTotal(Rail.nach), 5000 + 1150);
      expect(s.monthTotal, 10939);
      expect(s.monthSubscriptions, 4789);
    });

    test('raises duplicate, price rise, renewal and balance alerts', () async {
      final s = await sampleStore();
      final types = s.alerts.map((a) => a.type).toSet();
      expect(types, {AlertType.duplicate, AlertType.priceRise, AlertType.renewal, AlertType.balance});
      final dup = s.alerts.firstWhere((a) => a.type == AlertType.duplicate);
      expect(dup.yearlySaving, 299 * 4);
      final rise = s.alerts.firstWhere((a) => a.type == AlertType.priceRise);
      expect(rise.yearlySaving, closeTo(240, 0.01));
    });

    test('ingest adds finds for review and adds no payments', () async {
      final s = await sampleStore();
      final before = s.payments.length;
      final added = await s.ingest(sampleMessages(today));
      expect(added, 4);
      expect(s.finds.map((f) => f.name), containsAll(['Audible', 'Cult Fit', 'Green Yoga Studio']));
      expect(s.finds.any((f) => f.name == 'Swiggy' || f.name == 'Netflix'), isFalse);
      expect(s.payments.length, before);
      // Scanning the same messages again finds nothing new.
      expect(await s.ingest(sampleMessages(today)), 0);
    });

    test('accepting a find adds a payment; dismissing hides it for good', () async {
      final s = await sampleStore();
      await s.ingest(sampleMessages(today));
      final audible = s.finds.firstWhere((f) => f.name == 'Audible');
      await s.accept(audible);
      expect(s.payments.any((p) => p.name == 'Audible' && p.source == 'sms'), isTrue);
      final other = s.finds.first;
      await s.dismiss(other);
      await s.ingest(sampleMessages(today));
      expect(s.finds.any((f) => f.id == other.id), isFalse);
      expect(s.finds.any((f) => f.id == audible.id), isFalse);
    });

    test('a new amount for a tracked payment becomes a price change', () async {
      final s = await sampleStore();
      await s.ingest([RawSms('x', 'UPI AutoPay of Rs 649.00 to NETFLIX is scheduled on 02-02-27.', today)]);
      final f = s.finds.single;
      expect(f.matchId, isNotNull);
      await s.accept(f);
      final netflix = s.payments.firstWhere((p) => p.name == 'Netflix');
      expect(netflix.amount, 649);
      expect(netflix.previousAmount, 499);
    });

    test('data survives a save and reload', () async {
      final s = await sampleStore();
      final again = Store(clock: () => today);
      await again.load();
      expect(again.payments.length, s.payments.length);
      expect(again.monthTotal, s.monthTotal);
    });

    test('past due dates roll forward on load', () async {
      final s = Store(clock: () => today);
      await s.save(Payment(id: 'old', name: 'Old', amount: 10, cycle: Cycle.monthly, rail: Rail.upi, kind: Kind.subscription, nextDate: DateTime(2026, 10, 15)));
      final again = Store(clock: () => today);
      await again.load();
      expect(again.byId('old')!.nextDate, DateTime(2027, 1, 15));
    });
  });
}
