import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'device.dart';
import 'format.dart';
import 'l10n.dart';
import 'models.dart';
import 'store.dart';

/// One notification to schedule.
class Reminder {
  const Reminder(this.id, this.when, this.title, this.body);
  final int id;
  final DateTime when;
  final String title;
  final String body;
}

/// Works out the reminders for the next two debits of every live payment:
/// at 9 in the morning, [Settings.remindDays] days before each debit.
/// Kept apart from the plugin so it can be tested.
List<Reminder> planReminders(Store store, DateTime now) {
  final days = store.settings.remindDays;
  if (days <= 0) return const [];
  final out = <Reminder>[];
  for (final p in store.active) {
    if (p.kind == Kind.bundled) continue;
    for (var step = 0; step < 2; step++) {
      final due = shiftByCycle(p.nextDate, p.cycle, step);
      final when = DateTime(due.year, due.month, due.day - days, 9);
      if (!when.isAfter(now)) continue;
      final first = p.trial && step == 0;
      final dayText = days == 1 ? 'tomorrow'.tr : 'in {n} days'.trp({'n': days});
      out.add(Reminder(
        // Stable per payment and step, and inside the 32-bit range Android needs.
        (p.id.hashCode & 0x3FFFFFF) * 2 + step,
        when,
        first
            ? '{name} trial ends {day}'.trp({'name': p.name, 'day': dayText})
            : '{name} is due {day}'.trp({'name': p.name, 'day': dayText}),
        first
            ? '{amount} will be charged by {rail} on {date}. Cancel before then if you do not want it.'
                .trp({'amount': rupees(p.amount), 'rail': p.rail.label.tr, 'date': shortDate(due)})
            : '{amount} goes out by {rail} on {date}.'
                .trp({'amount': rupees(p.amount), 'rail': p.rail.label.tr, 'date': shortDate(due)}),
      ));
    }
  }
  out.sort((a, b) => a.when.compareTo(b.when));
  // Android caps how many alarms one app may hold.
  return out.take(200).toList();
}

/// Schedules debit reminders as local notifications. Nothing is sent to a
/// server; the phone raises them itself.
class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static bool get supported => Device.supported;

  static Future<void> _init() async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notify')),
    );
    _ready = true;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Whether Android currently lets the app show notifications.
  static Future<bool> allowed() async {
    if (!supported) return false;
    await _init();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  /// Shows Android's permission prompt if needed. Call from a button tap.
  static Future<bool> askPermission() async {
    if (!supported) return false;
    await _init();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  static bool _syncing = false;
  static bool _resyncNeeded = false;

  /// Replaces every scheduled reminder with a fresh set for [store].
  /// Overlapping calls are serialized so one cancelAll() cannot wipe out
  /// another call's notifications mid-schedule.
  static Future<void> sync(Store store) async {
    if (!supported) return;
    if (_syncing) {
      _resyncNeeded = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _resyncNeeded = false;
        await _syncOnce(store);
      } while (_resyncNeeded);
    } finally {
      _syncing = false;
    }
  }

  static Future<void> _syncOnce(Store store) async {
    try {
      await _init();
      await _plugin.cancelAll();
      if (store.settings.remindDays <= 0 || !await allowed()) return;
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          'debits',
          'Debit reminders'.tr,
          channelDescription: 'A heads-up before a recurring payment goes out'.tr,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      for (final r in planReminders(store, DateTime.now())) {
        await _plugin.zonedSchedule(
          id: r.id,
          // The same instant written in UTC, so no time-zone data is needed.
          scheduledDate: tz.TZDateTime.from(r.when, tz.UTC),
          notificationDetails: details,
          // Within a few minutes is fine and needs no exact-alarm permission.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: r.title,
          body: r.body,
        );
      }
    } catch (e) {
      debugPrint('Reminders could not be scheduled: $e');
    }
  }
}
