/// Where a recurring payment runs. The rail decides how it is cancelled.
enum Rail {
  upi('UPI AutoPay'),
  card('Card'),
  nach('NACH'),
  other('Other');

  const Rail(this.label);
  final String label;
}

enum Cycle {
  weekly('Weekly', 0),
  monthly('Monthly', 1),
  quarterly('Every 3 months', 3),
  halfYearly('Every 6 months', 6),
  yearly('Yearly', 12);

  const Cycle(this.label, this.months);
  final String label;

  /// Months between debits; 0 means the cycle is counted in days (weekly).
  final int months;
}

enum Kind {
  subscription('Subscription'),
  investment('Investment'),
  insurance('Insurance'),
  loan('Loan'),
  bundled('Included in a plan');

  const Kind(this.label);
  final String label;
}

T _byName<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((v) => v.name == name, orElse: () => fallback);

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Moves [d] by [steps] cycles, clamping the day to the month's length.
DateTime shiftByCycle(DateTime d, Cycle cycle, int steps) {
  if (cycle.months == 0) return DateTime(d.year, d.month, d.day + 7 * steps);
  final total = d.year * 12 + (d.month - 1) + cycle.months * steps;
  final year = total ~/ 12;
  final month = total % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, d.day > lastDay ? lastDay : d.day);
}

class Payment {
  Payment({
    required this.id,
    required this.name,
    required this.amount,
    required this.cycle,
    required this.rail,
    required this.kind,
    required this.nextDate,
    this.source = 'manual',
    this.active = true,
    this.previousAmount,
    this.note,
    this.paused = false,
    this.trial = false,
    this.people = 1,
    List<String>? tags,
  }) : tags = tags ?? [];

  final String id;
  String name;
  double amount;
  Cycle cycle;
  Rail rail;
  Kind kind;
  DateTime nextDate;

  /// 'manual', 'sms' or 'sample'.
  String source;
  bool active;

  /// Set when a later debit came in at a different amount.
  double? previousAmount;
  String? note;

  /// Still running with the company but not being charged for now.
  bool paused;

  /// In a free trial; [nextDate] is when the first charge lands.
  bool trial;

  /// How many people split the cost, counting the user. Totals use [share].
  int people;
  List<String> tags;

  /// Counted in totals, reminders and alerts.
  bool get live => active && !paused;

  /// The user's part of each debit.
  double get share => people > 1 ? amount / people : amount;

  /// Lower-cased name with punctuation removed, used to spot the same
  /// service entered twice.
  String get key => normaliseName(name);

  /// Counts towards "subscriptions" totals, as opposed to SIPs and cover.
  bool get isSubscription => kind == Kind.subscription;

  double get yearlyCost =>
      cycle.months == 0 ? share * 52 : share * 12 / cycle.months;

  /// Dates this payment falls due in the half-open range [start, end).
  /// Each date is counted from [nextDate] in whole cycles, so a debit on the
  /// 31st stays on the last day of shorter months and returns to the 31st.
  List<DateTime> occurrences(DateTime start, DateTime end) {
    final anchor = dateOnly(nextDate);
    var k = 0;
    while (!shiftByCycle(anchor, cycle, k - 1).isBefore(start) && k > -2000) {
      k--;
    }
    while (shiftByCycle(anchor, cycle, k).isBefore(start) && k < 2000) {
      k++;
    }
    // Nothing was charged before a trial's first debit.
    if (trial && k < 0) k = 0;
    final out = <DateTime>[];
    for (var d = shiftByCycle(anchor, cycle, k);
        d.isBefore(end) && out.length < 400;
        d = shiftByCycle(anchor, cycle, ++k)) {
      out.add(d);
    }
    return out;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'cycle': cycle.name,
        'rail': rail.name,
        'kind': kind.name,
        'nextDate': nextDate.toIso8601String(),
        'source': source,
        'active': active,
        'previousAmount': previousAmount,
        'note': note,
        'paused': paused,
        'trial': trial,
        'people': people,
        'tags': tags,
      };

  factory Payment.fromJson(Map<String, dynamic> j) {
    final amount = (j['amount'] as num).toDouble();
    final prev = (j['previousAmount'] as num?)?.toDouble();
    if (!amount.isFinite || amount < 0) {
      throw const FormatException('Invalid payment amount');
    }
    return Payment(
      id: j['id'] as String,
      name: j['name'] as String,
      amount: amount,
      cycle: _byName(Cycle.values, j['cycle'], Cycle.monthly),
      rail: _byName(Rail.values, j['rail'], Rail.other),
      kind: _byName(Kind.values, j['kind'], Kind.subscription),
      nextDate: DateTime.parse(j['nextDate'] as String),
      source: (j['source'] as String?) ?? 'manual',
      active: (j['active'] as bool?) ?? true,
      previousAmount: (prev != null && prev.isFinite && prev >= 0) ? prev : null,
      note: j['note'] as String?,
      paused: (j['paused'] as bool?) ?? false,
      trial: (j['trial'] as bool?) ?? false,
      people: ((j['people'] as num?)?.toInt() ?? 1).clamp(1, 50),
      tags: (j['tags'] as List? ?? const []).map((e) => '$e').toList(),
    );
  }
}

/// Choices the user makes in Settings. Saved with the payments.
class Settings {
  /// Monthly limit for subscriptions in rupees; null means no budget.
  double? budget;

  /// Days before a debit to send a reminder; 0 turns reminders off.
  int remindDays = 1;

  /// Check new bank SMS when the app opens, once access was granted.
  bool autoScan = true;

  /// Ask for fingerprint or PIN when the app opens.
  bool lock = false;

  /// 'system', 'light' or 'dark'.
  String theme = 'system';

  /// 'en' or 'hi'.
  String lang = 'en';

  Map<String, dynamic> toJson() => {
        'budget': budget,
        'remindDays': remindDays,
        'autoScan': autoScan,
        'lock': lock,
        'theme': theme,
        'lang': lang,
      };

  static Settings fromJson(Map<String, dynamic>? j) {
    final s = Settings();
    if (j == null) return s;
    final budget = (j['budget'] as num?)?.toDouble();
    s.budget = (budget != null && budget.isFinite && budget > 0) ? budget : null;
    s.remindDays = ((j['remindDays'] as num?)?.toInt() ?? 1).clamp(0, 7);
    s.autoScan = (j['autoScan'] as bool?) ?? true;
    s.lock = (j['lock'] as bool?) ?? false;
    s.theme = const ['system', 'light', 'dark'].contains(j['theme']) ? j['theme'] as String : 'system';
    s.lang = const ['en', 'hi', 'ta'].contains(j['lang']) ? j['lang'] as String : 'en';
    return s;
  }
}

String normaliseName(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// One raw message as read from the phone's inbox.
class RawSms {
  const RawSms(this.address, this.body, this.date);
  final String address;
  final String body;
  final DateTime date;
}

/// A recurring payment spotted in an SMS, waiting for the user to accept it.
class SmsFind {
  SmsFind({
    required this.id,
    required this.name,
    required this.amount,
    required this.rail,
    required this.body,
    this.date,
    this.matchId,
    this.cycle = Cycle.monthly,
    this.kind = Kind.subscription,
    this.count = 1,
    this.reason = '',
    this.currency = 'INR',
    this.draftName,
  });

  final String id;
  final String name;
  final double amount;
  final Rail rail;
  final String body;
  final DateTime? date;

  /// Id of an existing payment this looks like a new amount for.
  final String? matchId;
  final Cycle cycle;
  final Kind kind;

  /// How many charges were seen, and why it was judged recurring.
  final int count;
  final String reason;

  /// 'INR' unless the card was charged in another currency; the user then
  /// enters the rupee amount when accepting.
  final String currency;

  /// When set, the user is asked to name the payment, starting from this.
  final String? draftName;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'rail': rail.name,
        'body': body,
        'date': date?.toIso8601String(),
        'matchId': matchId,
        'cycle': cycle.name,
        'kind': kind.name,
        'count': count,
        'reason': reason,
        'currency': currency,
        'draftName': draftName,
      };

  factory SmsFind.fromJson(Map<String, dynamic> j) => SmsFind(
        id: j['id'] as String,
        name: j['name'] as String,
        amount: (j['amount'] as num).toDouble(),
        rail: _byName(Rail.values, j['rail'], Rail.other),
        body: j['body'] as String,
        date: j['date'] == null ? null : DateTime.parse(j['date'] as String),
        matchId: j['matchId'] as String?,
        cycle: _byName(Cycle.values, j['cycle'], Cycle.monthly),
        kind: _byName(Kind.values, j['kind'], Kind.subscription),
        count: (j['count'] as int?) ?? 1,
        reason: (j['reason'] as String?) ?? '',
        currency: (j['currency'] as String?) ?? 'INR',
        draftName: j['draftName'] as String?,
      );
}

enum AlertType { duplicate, priceRise, renewal, balance, trial, budget }

class AlertItem {
  const AlertItem(this.type, this.label, this.title, this.text, this.paymentId,
      {this.yearlySaving = 0});
  final AlertType type;
  final String label;
  final String title;
  final String text;
  final String? paymentId;
  final double yearlySaving;
}
