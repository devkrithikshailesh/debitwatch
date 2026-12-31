import 'dart:math';

import 'format.dart';
import 'models.dart';
import 'sms_parser.dart';

/// A recurring payment worked out from one or more messages.
class DetectedPayment {
  const DetectedPayment({
    required this.key,
    required this.name,
    required this.amount,
    required this.currency,
    required this.rail,
    required this.kind,
    required this.cycle,
    required this.count,
    required this.reason,
    required this.body,
    this.date,
    this.draftName,
    this.siblings = 1,
  });
  final String key;
  final String name;
  final double amount;

  /// 'INR' unless the card was charged in another currency.
  final String currency;
  final Rail rail;
  final Kind kind;
  final Cycle cycle;

  /// How many separate charges back this up.
  final int count;

  /// Why this was judged recurring, shown to the user.
  final String reason;

  /// The most recent message, shown as evidence.
  final String body;

  /// The last or next known debit date.
  final DateTime? date;

  /// Set when the payee name alone does not say what this is (an app store,
  /// or one payee with several payments). The user is asked for a name,
  /// starting from this text.
  final String? draftName;

  /// How many recurring payments were found for this payee.
  final int siblings;
}

/// Counts from one scan, so the user can see what was read and what was
/// missed.
class ScanReport {
  int read = 0;
  int transactions = 0;
  int found = 0;
  int unnamedCount = 0;

  /// Debit messages where no merchant could be read, with digits masked.
  final List<String> unnamed = [];

  /// Payees that were paid but not judged recurring, most paid first. The
  /// user can add any of these by hand.
  List<DetectedPayment> others = [];
}

class Detection {
  const Detection(this.found, this.report);
  final List<DetectedPayment> found;
  final ScanReport report;
}

class _Event {
  _Event(this.p, this.when, this.body);
  final ParsedSms p;
  final DateTime when;
  final String body;
}

const _cycleDays = {
  Cycle.weekly: 7,
  Cycle.monthly: 31,
  Cycle.quarterly: 92,
  Cycle.halfYearly: 183,
  Cycle.yearly: 366,
};

/// Stores that bill many unrelated subscriptions under one name, so each
/// amount has to be treated as its own payment.
const _aggregators = {'Google Play', 'Apple services'};

/// The billing cycle a gap of [days] between two charges suggests.
Cycle? cycleForGap(int days) {
  if (days >= 5 && days <= 9) return Cycle.weekly;
  if (days >= 25 && days <= 35) return Cycle.monthly;
  if (days >= 80 && days <= 100) return Cycle.quarterly;
  if (days >= 170 && days <= 195) return Cycle.halfYearly;
  if (days >= 350 && days <= 380) return Cycle.yearly;
  return null;
}

/// Finds recurring payments in a batch of messages.
///
/// Debits are grouped by payee and then by amount, so one payee can yield
/// several payments. An amount counts as recurring when any of these holds:
///  * a message says so (mandate, AutoPay, standing instruction, NACH, SIP);
///  * the payee is a known subscription service;
///  * it was charged at a steady interval: three times for weekly or
///    monthly, twice for longer cycles.
///
/// With [lenient], any named debit is accepted. That is for a message the
/// user pasted on purpose.
Detection detect(List<RawSms> messages, DateTime now, {bool lenient = false}) {
  final report = ScanReport()..read = messages.length;
  final groups = <String, List<_Event>>{};

  for (final m in messages) {
    final p = parseSms(m.body, received: m.date, sender: m.address);
    if (p == null) continue;
    report.transactions++;
    final when = dateOnly(p.upcoming ? (p.date ?? m.date) : m.date);
    final String key;
    if (p.name == unknownMerchant) {
      if (!p.explicit && !lenient) {
        report.unnamedCount++;
        if (report.unnamed.length < 15) report.unnamed.add(maskDigits(m.body));
        continue;
      }
      // Nameless mandate notices are grouped by amount instead.
      key = 'unknown${p.rail.name}${p.amount.round()}';
    } else {
      key = payeeKey(p.name);
    }
    groups.putIfAbsent(key, () => []).add(_Event(p, when, m.body));
  }

  final found = <DetectedPayment>[];
  final others = <DetectedPayment>[];
  for (final entry in groups.entries) {
    _judge(entry.key, entry.value, dateOnly(now), lenient, found, others);
  }
  found.sort((a, b) => b.count.compareTo(a.count));
  others.sort((a, b) => b.count.compareTo(a.count));
  report
    ..found = found.length
    ..others = others.take(40).toList();
  return Detection(found, report);
}

bool _near(_Event a, _Event b) =>
    a.p.currency == b.p.currency &&
    (a.p.amount - b.p.amount).abs() <= max(1.0, b.p.amount * 0.03);

class _Hit {
  _Hit(this.cluster, this.cycle, this.reason, this.explicit);
  final List<_Event> cluster;
  final Cycle? cycle;
  final String reason;
  final bool explicit;
}

void _judge(String key, List<_Event> raw, DateTime today, bool lenient,
    List<DetectedPayment> found, List<DetectedPayment> others) {
  raw.sort((a, b) => a.when.compareTo(b.when));

  // A pre-debit notice and the debit itself are one charge, not two.
  final events = <_Event>[];
  for (final e in raw) {
    final i = events.lastIndexWhere((o) => _near(e, o));
    if (i >= 0 && e.when.difference(events[i].when).inDays <= 4) {
      if (e.p.explicit && !events[i].p.explicit) events[i] = e;
      continue;
    }
    events.add(e);
  }

  KnownService? service;
  for (final e in events) {
    service ??= e.p.service;
  }
  final aggregator = service != null && _aggregators.contains(service.name);

  // One cluster per distinct amount.
  final clusters = <List<_Event>>[];
  for (final e in events) {
    final c = clusters.where((c) => _near(e, c.first)).firstOrNull;
    if (c == null) {
      clusters.add([e]);
    } else {
      c.add(e);
    }
  }

  var hits = <_Hit>[];
  for (final c in clusters) {
    final n = c.length;
    final cycle = _cycleOf(c);
    final explicit = c.any((e) => e.p.explicit);
    String? reason;
    if (explicit) {
      reason = n > 1 ? 'Mandate notice, seen $n times' : 'Mandate notice';
    } else if (service != null) {
      if (n == 1) {
        reason = aggregator
            ? 'Charged once so far; may be a one-off purchase'
            : 'Known subscription, charged once';
      } else if (cycle != null || !aggregator) {
        reason = 'Known subscription, charged $n times';
      }
    } else if (cycle != null) {
      final need = (cycle == Cycle.weekly || cycle == Cycle.monthly) ? 3 : 2;
      // A shop used all the time will repeat an amount by chance.
      if (n >= need && _steady(c, cycle) && events.length <= n * 3) {
        reason = 'Same amount $n times, ${cycle.label.toLowerCase()}';
      }
    }
    if (reason == null) continue;
    // Charges that stopped a while ago were probably cancelled. A lone
    // mandate notice is kept, since a yearly plan may show only that.
    if (!explicit || cycle != null) {
      final allowed = (_cycleDays[cycle ?? Cycle.monthly]! * 1.5).round() + 7;
      if (today.difference(c.last.when).inDays > allowed) continue;
    }
    hits.add(_Hit(c, cycle, reason, explicit));
  }

  if (aggregator) {
    // Many single charges at a store are purchases, not subscriptions.
    final singles = hits.where((h) => h.cluster.length == 1 && !h.explicit).toList();
    if (singles.length > 3) hits.removeWhere(singles.contains);
  } else {
    // A new amount that began after the old one ended is a price change,
    // not a second payment.
    hits = hits
        .where((a) => !hits.any((b) => b.cluster.first.when.isAfter(a.cluster.last.when)))
        .toList();
  }

  DetectedPayment build(List<_Event> c, Cycle? cycle, String reason, {int siblings = 1}) {
    final last = c.last;
    final ruling = c.lastWhere((e) => e.p.explicit, orElse: () => last);
    final money = last.p.currency == 'INR' ? rupees(last.p.amount) : '${last.p.currency} ${last.p.amount}';
    return DetectedPayment(
      key: key,
      name: last.p.name,
      amount: last.p.amount,
      currency: last.p.currency,
      rail: ruling.p.rail,
      kind: inferKind(last.p.name, ruling.body, last.p.service),
      cycle: cycle ?? Cycle.monthly,
      count: c.length,
      reason: reason,
      body: last.body,
      date: last.when,
      draftName: aggregator ? '' : (siblings > 1 ? '${last.p.name} $money' : null),
      siblings: siblings,
    );
  }

  if (hits.isNotEmpty) {
    for (final h in hits) {
      found.add(build(h.cluster, h.cycle, h.reason, siblings: hits.length));
    }
  } else if (lenient) {
    found.add(build([events.last], null, 'From a pasted message'));
  } else if (events.last.p.name != unknownMerchant) {
    others.add(build(events, null, 'Picked by you'));
  }
}

List<int> _gaps(List<_Event> c) => [
      for (var i = 1; i < c.length; i++) c[i].when.difference(c[i - 1].when).inDays,
    ];

Cycle? _cycleOf(List<_Event> c) {
  final gaps = _gaps(c)..sort();
  if (gaps.isEmpty) return null;
  return cycleForGap(gaps[gaps.length ~/ 2]);
}

/// At least two thirds of the gaps fit the cycle.
bool _steady(List<_Event> c, Cycle cycle) {
  final gaps = _gaps(c);
  final fit = gaps.where((g) => cycleForGap(g) == cycle).length;
  return fit * 3 >= gaps.length * 2;
}
