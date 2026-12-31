import 'models.dart';

/// Made-up payments for trying the app out. Amounts are illustrative, not
/// current prices.
List<Payment> samplePayments(DateTime today) {
  var n = 0;
  DateTime inDays(int d) => today.add(Duration(days: d));
  Payment p(String name, double amount, Rail rail, int days,
          {Cycle cycle = Cycle.monthly,
          Kind kind = Kind.subscription,
          double? was}) =>
      Payment(
        id: 'sample-${n++}',
        name: name,
        amount: amount,
        cycle: cycle,
        rail: rail,
        kind: kind,
        nextDate: inDays(days),
        source: 'sample',
        previousAmount: was,
      );
  return [
    p('Netflix', 499, Rail.upi, 2),
    p('JioHotstar', 299, Rail.upi, 8, cycle: Cycle.quarterly),
    p('YouTube Premium', 149, Rail.upi, 14),
    p('Spotify Premium', 139, Rail.upi, 5, was: 119),
    p('Google One', 130, Rail.upi, 21),
    p('ChatGPT Plus', 1999, Rail.card, 18),
    p('Amazon Prime', 1499, Rail.card, 12, cycle: Cycle.yearly),
    p('iCloud+', 75, Rail.card, 26),
    p('Flexi cap fund SIP', 5000, Rail.nach, 4, kind: Kind.investment),
    p('Term insurance', 1150, Rail.nach, 6, kind: Kind.insurance),
    p('JioHotstar', 0, Rail.other, 20, kind: Kind.bundled),
  ];
}

/// Made-up bank messages in common shapes, for testing detection without
/// granting SMS access: three mandate notices, one payment that only shows
/// up as a monthly pattern, and five messages that must be ignored.
List<RawSms> sampleMessages(DateTime now) {
  String d(int days) {
    final t = now.add(Duration(days: days));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}-${two(t.month)}-${t.year % 100}';
  }

  RawSms yoga(int daysAgo) => RawSms(
      'AX-HDFCBK-S',
      'Sent Rs.1800.00\nFrom HDFC Bank A/C *1234\nTo GREEN YOGA STUDIO\nOn ${d(-daysAgo)}\nRef 412345678901',
      now.subtract(Duration(days: daysAgo)));

  return [
    RawSms('AX-HDFCBK-S',
        'UPI AutoPay of Rs 199.00 to AUDIBLE is scheduled on ${d(9)}.', now),
    RawSms(
        'VM-ICICIB-S',
        'Rs 1,250.00 will be debited from your card ending 4821 on ${d(11)} '
            'towards CULT FIT for your standing instruction.',
        now),
    RawSms(
        'BP-SBIINB-S',
        'NACH debit of Rs 2,340.00 towards your policy premium is due on '
            '${d(15)}.',
        now),
    yoga(62),
    yoga(31),
    yoga(1),
    // Everything below must be ignored.
    RawSms('AD-HDFCBK-S', 'Your OTP for UPI AutoPay mandate is 482913.', now),
    RawSms(
        'VM-OFFERS-P',
        'Get Rs 500 cashback on your Netflix subscription at just Rs 149/month. '
            'Offer ends soon. T&C apply.',
        now),
    RawSms('JD-LOANSS-S',
        'You are pre-approved for a loan of Rs 5,00,000. EMI starting Rs 4,999. Apply now.', now),
    RawSms('AX-HDFCBK-S',
        'Rs 450.00 spent on your card ending 4821 at SWIGGY. Avl limit Rs 81,200.', now),
  ];
}
