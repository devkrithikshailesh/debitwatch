import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'detector.dart';
import 'format.dart';
import 'l10n.dart';
import 'models.dart';
import 'sms_parser.dart';

Detection _detectInBackground((List<RawSms>, DateTime, bool) args) =>
    detect(args.$1, args.$2, lenient: args.$3);

/// All app data. It lives on the device only; nothing here is sent to a
/// server.
class Store extends ChangeNotifier {
  Store({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const _prefsKey = 'debitwatch.v1';
  final DateTime Function() _clock;
  int _idSeq = 0;

  final List<Payment> payments = [];
  final List<SmsFind> finds = [];
  final Set<String> _dismissed = {};
  DateTime? lastScan;
  Settings settings = Settings();

  /// Counts from the most recent scan; not saved.
  ScanReport? lastReport;
  bool loaded = false;

  DateTime get today => dateOnly(_clock());
  /// Payments that are neither cancelled nor paused.
  List<Payment> get active => payments.where((p) => p.live).toList();

  // ---------- persistence ----------

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw != null) {
      try {
        restore(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // Unreadable data is ignored; the app starts empty.
      }
    }
    loaded = true;
    rollForward();
    notifyListeners();
  }

  void restore(Map<String, dynamic> j) {
    payments
      ..clear()
      ..addAll((j['payments'] as List? ?? [])
          .map((e) => Payment.fromJson(e as Map<String, dynamic>)));
    finds
      ..clear()
      ..addAll((j['finds'] as List? ?? [])
          .map((e) => SmsFind.fromJson(e as Map<String, dynamic>)));
    _dismissed
      ..clear()
      ..addAll((j['dismissed'] as List? ?? []).cast<String>());
    lastScan =
        j['lastScan'] == null ? null : DateTime.parse(j['lastScan'] as String);
    settings = Settings.fromJson(j['settings'] as Map<String, dynamic>?);
    L.code = settings.lang;
  }

  Map<String, dynamic> snapshot() => {
        'payments': payments.map((p) => p.toJson()).toList(),
        'finds': finds.map((f) => f.toJson()).toList(),
        'dismissed': _dismissed.toList(),
        'lastScan': lastScan?.toIso8601String(),
        'settings': settings.toJson(),
      };

  // ---------- backup ----------

  /// Everything needed to restore the app on another phone, as JSON text.
  /// Scan finds are left out; a fresh scan rebuilds them.
  String backupJson() => const JsonEncoder.withIndent('  ').convert({
        'app': 'debitwatch',
        'version': 1,
        'saved': _clock().toIso8601String(),
        'payments': payments.map((p) => p.toJson()).toList(),
        'settings': settings.toJson(),
      });

  /// Replaces the payments with those in [text]. Returns how many were
  /// loaded, or throws a [FormatException] when the file is not a backup.
  Future<int> restoreBackup(String text) async {
    final Object? j;
    try {
      j = jsonDecode(text);
    } catch (_) {
      throw const FormatException('Not an DebitWatch backup file.');
    }
    if (j is! Map<String, dynamic> || j['app'] != 'debitwatch' || j['payments'] is! List) {
      throw const FormatException('Not an DebitWatch backup file.');
    }
    final List<Payment> loaded;
    try {
      loaded = (j['payments'] as List)
          .map((e) => Payment.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      throw const FormatException('This backup file is damaged.');
    }
    final lock = settings.lock;
    payments
      ..clear()
      ..addAll(loaded);
    finds.clear();
    _dismissed.clear();
    if (j['settings'] is Map<String, dynamic>) {
      settings = Settings.fromJson(j['settings'] as Map<String, dynamic>)
        // The lock is a choice for this phone, not for the file.
        ..lock = lock;
      L.code = settings.lang;
    }
    rollForward();
    await _changed();
    return loaded.length;
  }

  /// All payments as a spreadsheet-friendly CSV.
  String csv() {
    String cell(Object? v) {
      var t = '${v ?? ''}';
      // Stop spreadsheet apps from reading a name as a formula.
      if (RegExp(r'^[=+\-@\t\r]').hasMatch(t)) t = "'$t";
      return t.contains(RegExp(r'[",\n\r]')) ? '"${t.replaceAll('"', '""')}"' : t;
    }

    final rows = <List<Object?>>[
      ['Name', 'Amount', 'Your share', 'Cycle', 'Paid by', 'Type', 'Next debit', 'Status', 'Cost a year', 'Tags', 'Note'],
      for (final p in payments)
        [
          p.name,
          p.amount,
          p.share.toStringAsFixed(2),
          p.cycle.label,
          p.rail.label,
          p.kind.label,
          p.nextDate.toIso8601String().substring(0, 10),
          !p.active ? 'Cancelled' : p.paused ? 'Paused' : p.trial ? 'Free trial' : 'Active',
          p.yearlyCost.toStringAsFixed(2),
          p.tags.join('; '),
          p.note,
        ],
    ];
    return rows.map((r) => r.map(cell).join(',')).join('\n');
  }

  Future<void> updateSettings(void Function(Settings s) change) {
    change(settings);
    L.code = settings.lang;
    return _changed();
  }

  Future<void> _changed() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(snapshot()));
  }

  /// Moves any due date that has passed on to the next one.
  /// Returns true when at least one payment changed.
  bool rollForward() {
    var changed = false;
    for (final p in payments) {
      if (!p.live) continue;
      // Counted from the saved date so the day of the month does not drift.
      final anchor = p.nextDate;
      var k = 0;
      while (shiftByCycle(anchor, p.cycle, k).isBefore(today) && k < 2000) {
        k++;
      }
      if (k > 0) {
        p.nextDate = shiftByCycle(anchor, p.cycle, k);
        // The first charge has landed, so the trial is over.
        p.trial = false;
        changed = true;
      }
    }
    return changed;
  }

  /// Refreshes past due dates (for example, when the app stays open past
  /// midnight) and persists if anything rolled forward.
  Future<void> refreshDates() async {
    if (rollForward()) await _changed();
  }

  // ---------- changes ----------

  String newId() => '${_clock().microsecondsSinceEpoch}-${_idSeq++}';

  Future<void> save(Payment p) {
    final i = payments.indexWhere((e) => e.id == p.id);
    if (i < 0) {
      payments.add(p);
    } else {
      payments[i] = p;
    }
    return _changed();
  }

  Future<void> remove(String id) {
    payments.removeWhere((p) => p.id == id);
    return _changed();
  }

  Future<void> setActive(String id, bool value) {
    byId(id)?.active = value;
    return _changed();
  }

  Future<void> setPaused(String id, bool value) {
    byId(id)?.paused = value;
    return _changed();
  }

  Future<void> clearAll() {
    payments.clear();
    finds.clear();
    _dismissed.clear();
    lastScan = null;
    return _changed();
  }

  Future<void> replaceAll(List<Payment> items) {
    payments
      ..clear()
      ..addAll(items);
    return _changed();
  }

  Payment? byId(String? id) {
    for (final p in payments) {
      if (p.id == id) return p;
    }
    return null;
  }

  // ---------- SMS ----------

  /// Turns raw messages into finds for the user to review. Returns how many
  /// new finds were added. Nothing becomes a payment here.
  ///
  /// [replace] drops finds left over from an earlier scan first. [lenient]
  /// accepts a single named debit, for a message the user pasted.
  Future<int> ingest(List<RawSms> messages,
      {bool replace = false, bool lenient = false}) async {
    // A full inbox is thousands of messages; keep the screen responsive.
    final result = messages.length > 400 && !kIsWeb
        ? await compute(_detectInBackground, (messages, _clock(), lenient))
        : detect(messages, _clock(), lenient: lenient);
    lastReport = result.report;
    if (replace) finds.clear();

    var added = 0;
    for (final d in result.found) {
      if (_offer(d)) added++;
    }
    lastScan = _clock();
    await _changed();
    return added;
  }

  String _findId(DetectedPayment d) =>
      '${d.key}-${d.currency == 'INR' ? '' : d.currency}${d.amount}-${d.rail.name}';

  /// Queues one detected payment for review. Returns false when it is
  /// already tracked, already queued or was dismissed before.
  bool _offer(DetectedPayment d, {bool force = false}) {
    final id = _findId(d);
    if (finds.any((f) => f.id == id)) return false;
    if (_dismissed.contains(id) && !force) return false;

    Payment? match;
    if (d.name != unknownMerchant && d.currency == 'INR') {
      final same = payments
          .where((p) =>
              payeeKey(p.name) == d.key &&
              p.kind != Kind.bundled &&
              p.rail == d.rail)
          .toList();
      // Already tracked at this amount: nothing to review.
      if (same.any((p) => (p.amount - d.amount).abs() < 1)) return false;
      // A different amount is a price change only when the payee has one
      // payment on each side; otherwise it is a separate payment.
      if (same.length == 1 && d.siblings == 1 && d.draftName == null) {
        match = same.single;
      }
    }

    finds.add(SmsFind(
      id: id,
      name: d.name,
      amount: d.amount,
      rail: d.rail,
      body: d.body,
      date: d.date,
      matchId: match?.id,
      cycle: d.cycle,
      kind: d.kind,
      count: d.count,
      reason: d.reason,
      currency: d.currency,
      draftName: d.draftName,
    ));
    return true;
  }

  /// Queues a payee from the scan report that the user says is recurring.
  Future<void> addCandidate(DetectedPayment d) {
    _offer(d, force: true);
    lastReport?.others.remove(d);
    return _changed();
  }

  /// Accepts a find: updates the matching payment's amount, or adds a new one.
  /// [amount] is the rupee amount, needed when the find is in another
  /// currency.
  Future<void> accept(SmsFind f, {String? name, double? amount}) {
    finds.removeWhere((e) => e.id == f.id);
    _dismissed.add(f.id);
    final match = byId(f.matchId);
    final next = _futureDate(f.date, f.cycle);
    if (match != null) {
      match
        ..previousAmount = match.amount
        ..amount = amount ?? f.amount
        ..nextDate = next;
    } else {
      payments.add(Payment(
        id: newId(),
        name: (name == null || name.trim().isEmpty) ? f.name : name.trim(),
        amount: amount ?? f.amount,
        cycle: f.cycle,
        rail: f.rail,
        kind: f.kind,
        nextDate: next,
        source: 'sms',
      ));
    }
    return _changed();
  }

  Future<void> dismiss(SmsFind f) {
    finds.removeWhere((e) => e.id == f.id);
    _dismissed.add(f.id);
    return _changed();
  }

  /// Puts a dismissed find back at [index], for undo.
  Future<void> restoreFind(SmsFind f, [int index = 0]) {
    if (finds.any((e) => e.id == f.id)) return Future.value();
    _dismissed.remove(f.id);
    finds.insert(index.clamp(0, finds.length), f);
    return _changed();
  }

  DateTime _futureDate(DateTime? d, Cycle cycle) {
    final anchor = dateOnly(d ?? today);
    var k = 0;
    while (shiftByCycle(anchor, cycle, k).isBefore(today) && k < 2000) {
      k++;
    }
    return shiftByCycle(anchor, cycle, k);
  }

  // ---------- derived figures ----------

  DateTime get monthStart => DateTime(today.year, today.month);
  DateTime get monthEnd => DateTime(today.year, today.month + 1);

  /// What a payment takes out in the current calendar month.
  double inMonth(Payment p) {
    if (p.kind == Kind.bundled) return 0;
    return p.occurrences(monthStart, monthEnd).length * p.share;
  }

  double get monthTotal => active.fold(0.0, (s, p) => s + inMonth(p));

  /// What is still to go out between today and the end of the month.
  double get monthLeft => active
      .where((p) => p.kind != Kind.bundled)
      .fold(0.0, (s, p) => s + p.occurrences(today, monthEnd).length * p.share);

  double get yearTotal => active
      .where((p) => p.kind != Kind.bundled)
      .fold(0.0, (s, p) => s + p.yearlyCost);

  double kindTotal(Kind k) =>
      active.where((p) => p.kind == k).fold(0.0, (s, p) => s + inMonth(p));

  /// The next payment due at any distance, or null when there is none.
  Payment? get nextDue {
    final list = active
        .where((p) => p.kind != Kind.bundled && !p.nextDate.isBefore(today))
        .toList()
      ..sort((a, b) => a.nextDate.compareTo(b.nextDate));
    return list.isEmpty ? null : list.first;
  }

  double get monthSubscriptions => active
      .where((p) => p.isSubscription)
      .fold(0.0, (s, p) => s + inMonth(p));

  double railTotal(Rail r) =>
      active.where((p) => p.rail == r).fold(0.0, (s, p) => s + inMonth(p));

  List<Payment> byRail(Rail r) => active
      .where((p) => p.rail == r && p.kind != Kind.bundled)
      .toList()
    ..sort((a, b) => b.share.compareTo(a.share));

  List<Payment> get paused =>
      payments.where((p) => p.active && p.paused).toList();

  /// Tags in use, most used first.
  List<String> get allTags {
    final count = <String, int>{};
    for (final p in payments) {
      for (final t in p.tags) {
        count[t] = (count[t] ?? 0) + 1;
      }
    }
    return count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!));
  }

  /// How far this month's subscriptions are over the budget; 0 when within
  /// it or when no budget is set.
  double get overBudget {
    final b = settings.budget;
    return b == null || monthSubscriptions <= b ? 0 : monthSubscriptions - b;
  }

  List<Payment> get bundled =>
      active.where((p) => p.kind == Kind.bundled).toList();

  /// Payments due from today up to [days] days ahead, soonest first.
  List<Payment> upcoming(int days) {
    final end = today.add(Duration(days: days + 1));
    return active
        .where((p) =>
            p.kind != Kind.bundled &&
            !p.nextDate.isBefore(today) &&
            p.nextDate.isBefore(end))
        .toList()
      ..sort((a, b) => a.nextDate.compareTo(b.nextDate));
  }

  List<AlertItem> get alerts {
    final out = <AlertItem>[];

    final over = overBudget;
    if (over > 0) {
      out.add(AlertItem(
        AlertType.budget,
        'Over budget'.tr,
        'Subscriptions are {over} over your budget'.trp({'over': rupees(over)}),
        '{spent} goes out on subscriptions in {month}, against a budget of {budget}.'.trp({
          'spent': rupees(monthSubscriptions),
          'month': monthName(today),
          'budget': rupees(settings.budget!),
        }),
        null,
      ));
    }

    final trialEnd = today.add(const Duration(days: 8));
    for (final p in active) {
      if (p.trial && !p.nextDate.isBefore(today) && p.nextDate.isBefore(trialEnd)) {
        out.add(AlertItem(
          AlertType.trial,
          'Trial ending'.tr,
          '{name} starts charging on {date}'.trp({'name': p.name, 'date': shortDate(p.nextDate)}),
          'The free trial ends and {amount} goes out by {rail}. Cancel before then if you do not want it.'
              .trp({'amount': rupees(p.amount), 'rail': p.rail.label.tr}),
          p.id,
        ));
      }
    }

    final groups = <String, List<Payment>>{};
    for (final p in active) {
      groups.putIfAbsent(p.key, () => []).add(p);
    }
    for (final g in groups.values.where((g) => g.length > 1)) {
      final paid = g.where((p) => p.kind != Kind.bundled).toList()
        ..sort((a, b) => a.yearlyCost.compareTo(b.yearlyCost));
      if (paid.isEmpty) continue;
      final hasBundle = g.any((p) => p.kind == Kind.bundled);
      // With a bundle, every paid copy is spare; otherwise all but the
      // dearest one are.
      final spare = hasBundle ? paid : paid.sublist(0, paid.length - 1);
      final saving = spare.fold(0.0, (s, p) => s + p.yearlyCost);
      final first = spare.first;
      out.add(AlertItem(
        AlertType.duplicate,
        'Paying twice'.tr,
        hasBundle
            ? '{name} is already in one of your plans'.trp({'name': first.name})
            : '{name} appears {n} times'.trp({'name': first.name, 'n': g.length}),
        hasBundle
            ? 'A plan you have includes it, and {amount} also goes out by {rail}. That is {saving} a year.'
                .trp({'amount': rupees(first.share), 'rail': first.rail.label.tr, 'saving': rupees(saving)})
            : 'You have {n} active payments with this name. Dropping the extra could save {saving} a year.'
                .trp({'n': g.length, 'saving': rupees(saving)}),
        first.id,
        yearlySaving: saving,
      ));
    }

    for (final p in active) {
      final before = p.previousAmount;
      if (before != null && before > 0 && p.amount > before) {
        final extra = p.yearlyCost - p.yearlyCost * before / p.amount;
        out.add(AlertItem(
          AlertType.priceRise,
          'Price rise'.tr,
          '{name} went up by {amount}'.trp({'name': p.name, 'amount': rupees(p.amount - before)}),
          '{before} to {after}. That is {extra} more a year.'
              .trp({'before': rupees(before), 'after': rupees(p.amount), 'extra': rupees(extra)}),
          p.id,
          yearlySaving: extra,
        ));
      }
    }

    final soon = today.add(const Duration(days: 31));
    for (final p in active) {
      if (p.cycle == Cycle.yearly &&
          p.kind == Kind.subscription &&
          !p.trial &&
          !p.nextDate.isBefore(today) &&
          p.nextDate.isBefore(soon)) {
        out.add(AlertItem(
          AlertType.renewal,
          'Yearly renewal'.tr,
          '{name} renews on {date}'.trp({'name': p.name, 'date': shortDate(p.nextDate)}),
          '{amount} will go out by {rail}. Yearly plans are easy to forget.'
              .trp({'amount': rupees(p.amount), 'rail': p.rail.label.tr}),
          p.id,
        ));
      }
    }

    final nachDue =
        upcoming(7).where((p) => p.rail == Rail.nach).toList();
    if (nachDue.isNotEmpty) {
      // The whole debit leaves the account, even when the cost is split.
      final sum = nachDue.fold(0.0, (s, p) => s + p.amount);
      out.add(AlertItem(
        AlertType.balance,
        'Keep balance ready'.tr,
        '{amount} goes out by NACH this week'.trp({'amount': rupees(sum)}),
        '{list}. A failed debit can bring bank charges.'.trp({
          'list': nachDue
              .map((p) => '${p.name} ${rupees(p.amount)}, ${shortDate(p.nextDate)}')
              .join('; '),
        }),
        nachDue.first.id,
      ));
    }
    return out;
  }

  double get possibleSaving => alerts
      .where((a) => a.type == AlertType.duplicate || a.type == AlertType.priceRise)
      .fold(0.0, (s, a) => s + a.yearlySaving);
}
