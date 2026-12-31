import 'package:flutter/material.dart';

import '../format.dart';
import '../l10n.dart';
import '../motion.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'payment_pages.dart';

/// A month grid showing which day each debit lands on.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, required this.store});
  final Store store;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late DateTime _month = DateTime(
    widget.store.today.year,
    widget.store.today.month,
  );
  int? _day;

  void _shift(int months) => setState(() {
    _month = DateTime(_month.year, _month.month + months);
    _day = null;
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final store = widget.store;
      final today = store.today;
      final end = DateTime(_month.year, _month.month + 1);
      final days = end.difference(_month).inDays;

      // Day of the month -> payments debited that day.
      final byDay = <int, List<Payment>>{};
      for (final p in store.active) {
        if (p.kind == Kind.bundled) continue;
        for (final d in p.occurrences(_month, end)) {
          byDay.putIfAbsent(d.day, () => []).add(p);
        }
      }
      double sum(Iterable<Payment> list) =>
          list.fold(0.0, (s, p) => s + p.share);
      final total = sum(byDay.values.expand((l) => l));
      final busiest = byDay.values.fold(0.0, (m, l) => sum(l) > m ? sum(l) : m);
      final shownDays = _day == null ? (byDay.keys.toList()..sort()) : [_day!];
      final lead = _month.weekday - 1; // Monday first
      final isThisMonth =
          _month.year == today.year && _month.month == today.month;

      return Scaffold(
        appBar: AppBar(title: Text('Calendar'.tr)),
        body: StaggerList(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            AppCard(
              padding: EdgeInsets.fromLTRB(8, 8, 8, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous month'.tr,
                        icon: Icon(Icons.chevron_left),
                        onPressed: () => _shift(-1),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              '${monthName(_month)} ${_month.year}',
                              style: heading(17),
                            ),
                            Text(
                              '${rupees(total)} · ${'{n} debits'.trp({'n': byDay.values.fold<int>(0, (s, l) => s + l.length)})}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Brand.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next month'.tr,
                        icon: Icon(Icons.chevron_right),
                        onPressed: () => _shift(1),
                      ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Row(
                    children: [
                      for (final d in [
                        'Mon',
                        'Tue',
                        'Wed',
                        'Thu',
                        'Fri',
                        'Sat',
                        'Sun',
                      ])
                        Expanded(
                          child: Center(
                            child: Text(
                              d.tr,
                              style: TextStyle(
                                fontSize: 11,
                                color: Brand.muted,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 4),
                  AnimatedSwitcher(
                    duration: Motion.normal,
                    switchInCurve: Motion.curve,
                    child: Column(
                      key: ValueKey(_month),
                      children: [
                        for (var row = 0; row * 7 < lead + days; row++)
                          Row(
                            children: [
                              for (var col = 0; col < 7; col++)
                                Expanded(
                                  child: _cell(
                                    row * 7 + col - lead + 1,
                                    days,
                                    byDay,
                                    busiest,
                                    isThisMonth ? today.day : null,
                                    sum,
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 20),
            SectionHeader(
              _day == null
                  ? 'This month'.tr
                  : shortDate(DateTime(_month.year, _month.month, _day!)),
              trailing: _day == null
                  ? null
                  : TextButton(
                      onPressed: () => setState(() => _day = null),
                      child: Text('Show all'.tr),
                    ),
            ),
            if (shownDays.every((d) => (byDay[d] ?? const []).isEmpty))
              AppCard(
                child: Text(
                  _day == null
                      ? 'No debits this month.'.tr
                      : 'No debits on this day.'.tr,
                ),
              )
            else
              TileGroup(
                children: [
                  for (final d in shownDays)
                    for (final p in byDay[d] ?? const <Payment>[])
                      PaymentTile(
                        payment: p,
                        detail:
                            '${shortDate(DateTime(_month.year, _month.month, d))} · ${p.rail.label.tr}',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => DetailPage(store: store, id: p.id),
                          ),
                        ),
                      ),
                ],
              ),
          ],
        ),
      );
    },
  );

  Widget _cell(
    int day,
    int days,
    Map<int, List<Payment>> byDay,
    double busiest,
    int? todayDay,
    double Function(Iterable<Payment>) sum,
  ) {
    if (day < 1 || day > days) return SizedBox(height: 52);
    final list = byDay[day] ?? const <Payment>[];
    final amount = sum(list);
    final selected = _day == day;
    final isToday = todayDay == day;
    // A heavier day gets a stronger fill.
    final weight = busiest == 0 ? 0.0 : amount / busiest;
    final fill = selected
        ? Brand.green
        : list.isEmpty
        ? Colors.transparent
        : Color.lerp(Brand.greenTint, Brand.gold, weight * 0.55)!;
    final fg = selected
        ? Brand.onGreen
        : (list.isEmpty ? Brand.body : (Brand.dark ? Brand.ink : Brand.onGold));
    return Semantics(
      button: list.isNotEmpty,
      label: list.isEmpty ? '$day' : '$day, ${rupees(amount)}',
      child: Padding(
        padding: EdgeInsets.all(2),
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: isToday && !selected
                ? BorderSide(color: Brand.green, width: 1.5)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _day = selected ? null : day),
            child: SizedBox(
              height: 48,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: list.isEmpty
                          ? FontWeight.w400
                          : FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  if (list.isNotEmpty)
                    Text(
                      _compact(amount),
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 499 stays 499; 5,000 becomes 5k; 1,25,000 becomes 1.3L.
  static String _compact(double v) {
    if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(1)}L';
    if (v >= 1000) {
      return '₹${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1).replaceAll('.0', '')}k';
    }
    return '₹${v.round()}';
  }
}
