import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:debitwatch/l10n.dart';
import 'package:debitwatch/models.dart';
import 'package:debitwatch/reminders.dart';
import 'package:debitwatch/sms_parser.dart';
import 'package:debitwatch/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final today = DateTime(2026, 12, 15);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    L.code = 'en';
  });
  tearDown(() => L.code = 'en');

  Payment pay(String id, double amount, DateTime next,
          {Cycle cycle = Cycle.monthly,
          Kind kind = Kind.subscription,
          Rail rail = Rail.upi,
          bool trial = false,
          bool paused = false,
          int people = 1,
          List<String>? tags,
          String? note}) =>
      Payment(
          id: id,
          name: id,
          amount: amount,
          cycle: cycle,
          rail: rail,
          kind: kind,
          nextDate: next,
          trial: trial,
          paused: paused,
          people: people,
          tags: tags,
          note: note);

  Future<Store> storeWith(List<Payment> items) async {
    final s = Store(clock: () => today);
    await s.replaceAll(items);
    return s;
  }

  test('a paused payment leaves totals, upcoming and alerts', () async {
    final s = await storeWith([
      pay('a', 100, DateTime(2026, 12, 20)),
      pay('b', 300, DateTime(2026, 12, 18), paused: true),
    ]);
    expect(s.monthTotal, 100);
    expect(s.upcoming(7).map((p) => p.id), ['a']);
    expect(s.paused.map((p) => p.id), ['b']);
    await s.setPaused('b', false);
    expect(s.monthTotal, 400);
  });

  test('a split payment counts only the user share', () async {
    final s = await storeWith([pay('family', 600, DateTime(2026, 12, 20), people: 3)]);
    expect(s.monthTotal, 200);
    expect(s.yearTotal, 2400);
    expect(s.payments.single.share, 200);
  });

  test('a trial charges nothing before its first debit and raises an alert', () async {
    final s = await storeWith([
      // Weekly, so without the trial rule two earlier weeks would count.
      pay('trial', 70, DateTime(2026, 12, 18), cycle: Cycle.weekly, trial: true),
    ]);
    // 18 and 25 December only.
    expect(s.monthTotal, 140);
    final alert = s.alerts.singleWhere((a) => a.type == AlertType.trial);
    expect(alert.title, contains('18 Dec'));
  });

  test('a trial ends once its first debit date has passed', () async {
    final s = Store(clock: () => today);
    s.payments.add(pay('t', 99, DateTime(2026, 12, 1), trial: true));
    s.rollForward();
    expect(s.payments.single.trial, isFalse);
    expect(s.payments.single.nextDate, DateTime(2027, 1, 1));
  });

  test('going over the subscription budget raises an alert', () async {
    final s = await storeWith([
      pay('a', 400, DateTime(2026, 12, 20)),
      pay('sip', 5000, DateTime(2026, 12, 22), kind: Kind.investment),
    ]);
    await s.updateSettings((x) => x.budget = 500);
    expect(s.overBudget, 0);
    expect(s.alerts.where((a) => a.type == AlertType.budget), isEmpty);
    await s.updateSettings((x) => x.budget = 300);
    expect(s.overBudget, 100);
    expect(s.alerts.where((a) => a.type == AlertType.budget), hasLength(1));
  });

  test('a backup restores payments and settings but not the lock', () async {
    final a = await storeWith([
      pay('one', 199, DateTime(2026, 12, 20), tags: ['Family'], note: 'shared', people: 2),
      pay('two', 50, DateTime(2027, 1, 3), paused: true),
    ]);
    await a.updateSettings((x) => x
      ..budget = 900
      ..remindDays = 3
      ..lock = true);
    final file = a.backupJson();

    final b = Store(clock: () => today);
    expect(await b.restoreBackup(file), 2);
    final one = b.byId('one')!;
    expect(one.tags, ['Family']);
    expect(one.note, 'shared');
    expect(one.people, 2);
    expect(b.byId('two')!.paused, isTrue);
    expect(b.settings.budget, 900);
    expect(b.settings.remindDays, 3);
    expect(b.settings.lock, isFalse);
  });

  test('a file that is not a backup is refused and changes nothing', () async {
    final s = await storeWith([pay('keep', 10, DateTime(2026, 12, 20))]);
    expect(() => s.restoreBackup('hello'), throwsFormatException);
    expect(() => s.restoreBackup('{"payments": []}'), throwsFormatException);
    expect(() => s.restoreBackup('{"app":"debitwatch","payments":[{"id":1}]}'), throwsFormatException);
    expect(s.payments.single.id, 'keep');
  });

  test('settings survive a save and reload', () async {
    final a = Store(clock: () => today);
    await a.updateSettings((x) => x
      ..theme = 'dark'
      ..lang = 'hi'
      ..autoScan = false);
    final b = Store(clock: () => today);
    await b.load();
    expect(b.settings.theme, 'dark');
    expect(b.settings.lang, 'hi');
    expect(b.settings.autoScan, isFalse);
  });

  test('csv quotes commas and defuses formulas', () async {
    final s = await storeWith([
      Payment(
          id: 'x',
          name: '=SUM(A1), "plan"',
          amount: 100,
          cycle: Cycle.monthly,
          rail: Rail.card,
          kind: Kind.subscription,
          nextDate: DateTime(2026, 12, 20)),
    ]);
    final lines = s.csv().split('\n');
    expect(lines, hasLength(2));
    expect(lines.first, startsWith('Name,Amount,Your share'));
    expect(lines[1], startsWith('"\'=SUM(A1), ""plan""",100.0,100.00,Monthly,Card,Subscription,2026-12-20,Active'));
  });

  test('reminders are planned for 9 am, the chosen days before each debit', () async {
    final s = await storeWith([
      pay('soon', 100, DateTime(2026, 12, 16)),
      pay('later', 200, DateTime(2026, 12, 25)),
      pay('off', 300, DateTime(2026, 12, 25), paused: true),
      pay('free', 0, DateTime(2026, 12, 25), kind: Kind.bundled),
      pay('try', 50, DateTime(2026, 12, 28), trial: true),
    ]);
    await s.updateSettings((x) => x.remindDays = 2);
    final now = DateTime(2026, 12, 15, 10);
    final plan = planReminders(s, now);
    // 'soon' is due tomorrow, so its 2-days-before time has passed; its
    // following month still gets one.
    final first = plan.first;
    expect(first.when, DateTime(2026, 12, 23, 9));
    expect(first.title, 'later is due in 2 days');
    expect(plan.any((r) => r.title.startsWith('off') || r.title.startsWith('free')), isFalse);
    expect(plan.where((r) => r.title == 'try trial ends in 2 days'), hasLength(1));
    expect(plan.where((r) => r.title.startsWith('soon')).single.when, DateTime(2027, 1, 14, 9));
    expect(plan.map((r) => r.id).toSet().length, plan.length);

    await s.updateSettings((x) => x.remindDays = 0);
    expect(planReminders(s, now), isEmpty);
  });

  test('Hindi falls back to English for text without a translation', () {
    L.code = 'hi';
    expect('Settings'.tr, 'सेटिंग');
    expect('{n} to look at'.trp({'n': 3}), 'देखने के लिए 3');
    expect('No such phrase'.tr, 'No such phrase');
  });

  test('every placeholder in the app text is given a value', () {
    final call = RegExp(r"'([^'$]*)'\s*\.trp\(\{(.*?)\}\)", dotAll: true);
    final hole = RegExp(r'\{(\w+)\}');
    final arg = RegExp(r"'(\w+)':");
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('l10n')) continue;
      for (final m in call.allMatches(f.readAsStringSync())) {
        final need = hole.allMatches(m[1]!).map((h) => h[1]).toSet();
        final have = arg.allMatches(m[2]!).map((a) => a[1]).toSet();
        expect(have.containsAll(need), isTrue, reason: '${f.path}: "${m[1]}" needs $need, has $have');
      }
    }
  });

  test('parseSms rejects impossible calendar dates and accepts ISO dates', () {
    final bad = parseSms('UPI AutoPay of Rs 199.00 to AUDIBLE is scheduled on 31-02-27.')!;
    expect(bad.date, isNull);
    final iso = parseSms('UPI AutoPay of Rs 199.00 to AUDIBLE is scheduled on 2027-01-17.')!;
    expect(iso.date, DateTime(2027, 1, 17));
  });

  test('Payment.fromJson rejects negative or non-finite amounts', () {
    Map<String, dynamic> raw(num amount) => {
          'id': 'x',
          'name': 'Test',
          'amount': amount,
          'cycle': 'monthly',
          'rail': 'upi',
          'kind': 'subscription',
          'nextDate': '2026-12-20T00:00:00.000',
        };
    expect(() => Payment.fromJson(raw(-5)), throwsFormatException);
    expect(() => Payment.fromJson(raw(double.infinity)), throwsFormatException);
    expect(() => Payment.fromJson(raw(double.nan)), throwsFormatException);
  });

  test('rollForward leaves paused and cancelled payments alone', () async {
    final s = Store(clock: () => today);
    await s.replaceAll([
      pay('paused', 100, DateTime(2026, 12, 1), paused: true, trial: true),
      pay('off', 200, DateTime(2026, 12, 1))..active = false,
      pay('live', 300, DateTime(2026, 12, 1), trial: true),
    ]);
    expect(s.rollForward(), isTrue);
    expect(s.byId('paused')!.nextDate, DateTime(2026, 12, 1));
    expect(s.byId('paused')!.trial, isTrue);
    expect(s.byId('off')!.nextDate, DateTime(2026, 12, 1));
    expect(s.byId('live')!.nextDate, DateTime(2027, 1, 1));
    expect(s.byId('live')!.trial, isFalse);
  });

  test('restoreBackup clears stale SMS finds', () async {
    final s = await storeWith([pay('one', 199, DateTime(2026, 12, 20))]);
    final backup = s.backupJson();
    s.finds.add(SmsFind(id: 'stale', name: 'Old', amount: 99, rail: Rail.upi, body: 'msg'));
    await s.restoreBackup(backup);
    expect(s.finds, isEmpty);
  });

  test('price rise alert ignores a jump from zero', () async {
    final p = pay('a', 199, DateTime(2026, 12, 20))..previousAmount = 0;
    final s = await storeWith([p]);
    expect(s.alerts.where((a) => a.type == AlertType.priceRise), isEmpty);
  });

  test('newId is unique when called back-to-back', () {
    final s = Store(clock: () => today);
    final ids = {for (var i = 0; i < 10; i++) s.newId()};
    expect(ids, hasLength(10));
  });
}
