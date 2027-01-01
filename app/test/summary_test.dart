import 'package:flutter_test/flutter_test.dart';
import 'package:debitwatch/format.dart';
import 'package:debitwatch/models.dart';
import 'package:debitwatch/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final today = DateTime(2026, 12, 15);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Payment pay(String id, double amount, DateTime next,
          {Cycle cycle = Cycle.monthly, Kind kind = Kind.subscription}) =>
      Payment(id: id, name: id, amount: amount, cycle: cycle, rail: Rail.upi, kind: kind, nextDate: next);

  test('month left counts only debits from today onward', () async {
    final s = Store(clock: () => today);
    await s.replaceAll([
      pay('early', 100, DateTime(2027, 1, 5)), // fell on 5 Dec, already out
      pay('late', 250, DateTime(2026, 12, 20)),
      pay('today', 40, DateTime(2026, 12, 15)),
      pay('free', 999, DateTime(2026, 12, 25), kind: Kind.bundled),
    ]);
    expect(s.monthTotal, 390);
    expect(s.monthLeft, 290);
    expect(s.nextDue!.id, 'today');
  });

  test('year total and totals by type', () async {
    final s = Store(clock: () => today);
    await s.replaceAll([
      pay('a', 100, DateTime(2026, 12, 20)),
      pay('b', 1200, DateTime(2027, 6, 1), cycle: Cycle.yearly),
      pay('sip', 5000, DateTime(2026, 12, 28), kind: Kind.investment),
    ]);
    expect(s.yearTotal, 100 * 12 + 1200 + 5000 * 12);
    expect(s.kindTotal(Kind.subscription), 100);
    expect(s.kindTotal(Kind.investment), 5000);
  });

  test('a skipped find can be put back where it was', () async {
    final s = Store(clock: () => today);
    SmsFind find(String id) => SmsFind(id: id, name: id, amount: 99, rail: Rail.card, body: '', date: today);
    s.finds.addAll([find('one'), find('two'), find('three')]);
    final two = s.finds[1];
    await s.dismiss(two);
    expect(s.finds.map((f) => f.id), ['one', 'three']);
    await s.restoreFind(two, 1);
    expect(s.finds.map((f) => f.id), ['one', 'two', 'three']);
    await s.restoreFind(two, 1);
    expect(s.finds.length, 3);
  });

  test('due labels', () {
    expect(dueLabel(today, today), 'Today');
    expect(dueLabel(DateTime(2026, 12, 16), today), 'Tomorrow');
    expect(dueLabel(DateTime(2026, 12, 20), today), 'In 5 days');
    expect(dueLabel(DateTime(2027, 2, 3), today), '3 Feb');
  });
}
