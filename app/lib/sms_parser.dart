import 'models.dart';

/// A service whose charges are almost always recurring.
class KnownService {
  const KnownService(this.name, this.needles, [this.kind = Kind.subscription]);
  final String name;

  /// Lower-case fragments with no spaces or punctuation. Order in
  /// [catalogue] matters: the first entry with a matching fragment wins.
  final List<String> needles;
  final Kind kind;
}

const catalogue = <KnownService>[
  KnownService('Netflix', ['netflix']),
  KnownService('Spotify', ['spotify']),
  KnownService('JioHotstar', ['hotstar', 'jiocinema']),
  KnownService('YouTube Premium', ['youtube']),
  KnownService('Google One', ['googleone', 'googlestorage']),
  KnownService('iCloud+', ['icloud']),
  KnownService('Apple services', ['applecom', 'itunes', 'appleservices', 'applemedia']),
  KnownService('Amazon Prime', ['amazonprime', 'primevideo']),
  KnownService('ChatGPT', ['openai', 'chatgpt']),
  KnownService('Claude', ['anthropic', 'claudeai']),
  KnownService('Audible', ['audible']),
  KnownService('Kindle Unlimited', ['kindle']),
  KnownService('LinkedIn Premium', ['linkedin']),
  KnownService('Microsoft 365', ['microsoft']),
  KnownService('Adobe', ['adobe']),
  KnownService('Canva', ['canva']),
  KnownService('Notion', ['notion']),
  KnownService('Dropbox', ['dropbox']),
  KnownService('GitHub', ['github']),
  KnownService('Zee5', ['zee5']),
  KnownService('SonyLIV', ['sonyliv']),
  KnownService('Sun NXT', ['sunnxt']),
  KnownService('Discovery+', ['discoveryplus']),
  KnownService('Crunchyroll', ['crunchyroll']),
  KnownService('Tata Play', ['tataplay', 'tatasky']),
  KnownService('Times Prime', ['timesprime']),
  KnownService('Cult Fit', ['cultfit', 'curefit']),
  KnownService('Duolingo', ['duolingo']),
  KnownService('Tinder', ['tinder']),
  KnownService('Bumble', ['bumble']),
  KnownService('PlayStation Plus', ['playstation']),
  KnownService('Xbox Game Pass', ['xbox']),
  KnownService('Google Play', ['google']),
];

KnownService? knownService(String name) {
  final compact = normaliseName(name);
  for (final s in catalogue) {
    for (final n in s.needles) {
      if (compact.contains(n)) return s;
    }
  }
  return null;
}

/// Groups spellings of one payee: a known service by its name, anything
/// else by its first two words, so "Green Yoga Studio" and "Green Yoga
/// Studio Mumbai" land together.
String payeeKey(String name) {
  final service = knownService(name);
  if (service != null) return normaliseName(service.name);
  final words = name.toLowerCase().split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty);
  return words.take(2).join();
}

/// What could be read out of one bank or card SMS.
class ParsedSms {
  const ParsedSms({
    required this.name,
    required this.amount,
    required this.rail,
    required this.explicit,
    required this.upcoming,
    this.date,
    this.service,
    this.currency = 'INR',
  });
  final String name;
  final double amount;

  /// 'INR' unless the card was charged in another currency.
  final String currency;
  final Rail rail;

  /// The message itself says this is a mandate, AutoPay, standing
  /// instruction, NACH debit or SIP.
  final bool explicit;

  /// A notice about a debit that has not happened yet.
  final bool upcoming;

  /// For upcoming debits, the date in the message; otherwise when the
  /// message arrived.
  final DateTime? date;
  final KnownService? service;
}

const unknownMerchant = 'Unknown merchant';

final _promoSender = RegExp(r'-P$', caseSensitive: false);
final _personalSender = RegExp(r'^\+?\d{10,13}$');

final _explicit = RegExp(
  r'auto[\s-]?pay|auto[\s-]?debit|mandate|standing instruction|\bn?ach\b|\becs\b|\bsip\b',
  caseSensitive: false,
);
final _explicitSi = RegExp(r'\bSI\b');
final _mandateEvent = RegExp(
  r'will be|shall be|scheduled|created|registered|set up|\bdue\b|presented|processed|executed|successful',
  caseSensitive: false,
);
final _debit = RegExp(
  r'debited|\bspent\b|\bsent\b|\bpaid\b|deducted|withdrawn|charged|\btxn\b|purchase|payment of|trf to|transferred',
  caseSensitive: false,
);
final _anchor = RegExp(
  r'(?:a/c|acct|account|\bac\b|card)[^\n]{0,30}?\d{3,}|[x*]+\d{3,}|\bref\b|refno|upi[:/]\s*\d{6,}',
  caseSensitive: false,
);
final _ignore = RegExp(
  r'\botp\b|one time password|failed|declined|revoked|cancelled|canceled|paused|unsuccessful|insufficient|'
  r'refund|revers|could not|not processed|\batm\b|requested|collect request',
  caseSensitive: false,
);

/// Wording that marks an advert even when the message also looks like a
/// transaction.
final _hardPromo = RegExp(
  r'\boffers?\b|cash\s?back|voucher|coupon|discount|%\s?off|pre-?approved|apply now|subscribe now|buy now|'
  r'shop now|order now|book now|t&c|tnc\b|t & c|congrat|hurry|limited period|\bwin\b|lucky|free trial',
  caseSensitive: false,
);

/// Weaker advert signals, used only when the message lacks the shape of a
/// real debit notice.
final _softPromo = RegExp(
  r'\bupto\b|up to|eligible|rewards?\b|starting (?:at|from)|just rs|only rs|at just|per month|/month|/mo\b|'
  r'loan of|\bget\b|\bsave\b|expires|validity|\bpack\b|recharge now|upgrade|know more|download|click|\bsale\b',
  caseSensitive: false,
);
final _moneyOut = RegExp(r'debited|\bspent\b|\bsent\b|\bpaid\b|deducted|charged|will be', caseSensitive: false);
final _moneyIn = RegExp(r'credited|received|deposited', caseSensitive: false);
final _reminder = RegExp(
  r'is due|due on|due date|due by|minimum amount|min\.? amt|outstanding|bill (?:is )?generated|statement|'
  r'pay now|overdue|reminder',
  caseSensitive: false,
);
final _upcoming = RegExp(
  r'will be|shall be|scheduled|upcoming|is due|due on|created|registered|set up',
  caseSensitive: false,
);

final _money = RegExp(
  r'(?<![a-z])(rs\.?|inr|₹|usd|eur|gbp|aed|sgd|aud|cad|\$|€|£)\s*([\d,]+(?:\.\d{1,2})?)',
  caseSensitive: false,
);

/// Text just before an amount that marks it as a balance or limit, not the
/// transaction.
final _notTheCharge = RegExp(
  r'(?:avl|avbl|avail\w*|bal\w*|limit|lmt|outstanding|o/s)\W{0,4}(?:is\W{0,2})?$',
  caseSensitive: false,
);
const _currencyCodes = {'rs': 'INR', 'rs.': 'INR', 'inr': 'INR', '₹': 'INR', r'$': 'USD', '€': 'EUR', '£': 'GBP'};

/// The amount charged and its currency, skipping balances and limits.
(String, double)? _findAmount(String body) {
  for (final m in _money.allMatches(body)) {
    final before = body.substring(m.start < 24 ? 0 : m.start - 24, m.start);
    if (_notTheCharge.hasMatch(before)) continue;
    final value = double.tryParse(m.group(2)!.replaceAll(',', ''));
    if (value == null || value <= 0) continue;
    final unit = m.group(1)!.toLowerCase();
    return (_currencyCodes[unit] ?? unit.toUpperCase(), value);
  }
  final bare = _amountBare.firstMatch(body);
  final value = bare == null ? null : double.tryParse(bare.group(1)!.replaceAll(',', ''));
  return value == null || value <= 0 ? null : ('INR', value);
}
final _amountBare = RegExp(
  r'debited (?:by|for|with)\s*([\d,]+(?:\.\d{1,2})?)',
  caseSensitive: false,
);

/// Merchant positions used by particular banks, tried before the generic
/// "to X" wording.
final _merchantPatterns = <RegExp>[
  RegExp(r'UPI/(?:P2[MA]/)?\d{6,}/([^\n/]{2,40})', caseSensitive: false),
  RegExp(r';\s*([^;.\n]{2,40}?)\s+credited', caseSensitive: false),
  RegExp(r'\btrf to\s+([^\n]{2,40}?)(?=\s+ref|\s*\.|\s*$)', caseSensitive: false, multiLine: true),
  RegExp(r'^\s*(?:to|at)\s+([^\n]{2,40}?)\s*$', caseSensitive: false, multiLine: true),
  RegExp(
    r'\b(?:n?ach|ecs)\s*(?:d(?:r|ebit)?)?\s*[-/:]+\s*([A-Za-z][^\n/]{2,40}?)(?=\s*[-/]\s*\d|\s*[.,;]|\s+ref|\s*$)',
    caseSensitive: false,
    multiLine: true,
  ),
  RegExp(r'\bInfo[:\-]\s*([^\n.]{2,40})', caseSensitive: false),
];
final _merchantGeneric = RegExp(
  r"\b(?:to|towards|for|at|on)\s+([A-Za-z0-9][A-Za-z0-9 &.'+*@_\-]{1,40}?)"
  r'(?=\s+(?:is|will|on|at|has|was|from|via|using|scheduled|due|ref|upi|a/c|ac|of|for|towards|by|avl|avbl|bal|not|if|txn|trxn|mandate|e-mandate|autopay|umn|through|vide|with|subscription)\b'
  r'|\s*[.,;:(]|\s*$)',
  caseSensitive: false,
  multiLine: true,
);
final _dateLine = RegExp(r'^\s*\d{1,2}[-/]\d{1,2}[-/]\d{2,4}');
final _isoDate = RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b');
final _numericDate = RegExp(r'\b(\d{1,2})[-/](\d{1,2})[-/](\d{2,4})\b');
final _namedDate = RegExp(
  r'\b(\d{1,2})[- ]?(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*[- ,]*(\d{2,4})?\b',
  caseSensitive: false,
);
const _monthIndex = {
  'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
  'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
};

/// Phrases that follow "for" or "towards" in bank messages but are not a
/// merchant name.
const _notMerchants = {
  'standing instruction', 'policy premium', 'premium', 'policy', 'loan',
  'emi', 'nach', 'the', 'more details', 'details', 'dispute', 'help',
  'any queries', 'queries', 'more', 'info', 'sms', 'call', 'manage',
  'view', 'know', 'block', 'report', 'stop', 'cancel', 'check', 'avoid',
  'visit', 'raise', 'register', 'activate', 'update', 'continue', 'proceed',
  'modify', 'pause', 'revoke', 'e-mandate',
};
final _notMerchantWords = RegExp(
  r'\b(?:bank|card|a/c|acct|account|upi|mandate|autopay|ref|limit|bal|balance|rs|inr|ending|avl|blockupi)\b',
  caseSensitive: false,
);

/// Reads one SMS. Returns null when it is not a notice about money leaving
/// an account: adverts, OTPs, credits, failures and bill reminders are all
/// dropped here. Bank wording varies, so this is a best effort and the user
/// confirms every result.
ParsedSms? parseSms(String body, {DateTime? received, String sender = ''}) {
  // Indian sender IDs end in -P for promotional traffic.
  if (_promoSender.hasMatch(sender) || _personalSender.hasMatch(sender)) return null;
  if (_ignore.hasMatch(body) || _hardPromo.hasMatch(body)) return null;

  final explicit = _explicit.hasMatch(body) || _explicitSi.hasMatch(body);
  final structured = _debit.hasMatch(body) && _anchor.hasMatch(body);
  if (!structured) {
    // Without a debit verb and an account reference, only a clear mandate
    // notice is accepted.
    if (!explicit || !_mandateEvent.hasMatch(body) || _softPromo.hasMatch(body)) return null;
  }
  if (_moneyIn.hasMatch(body) && !_moneyOut.hasMatch(body)) return null;
  if (!explicit && _reminder.hasMatch(body)) return null;

  final money = _findAmount(body);
  if (money == null) return null;
  final (currency, amount) = money;

  final lower = body.toLowerCase();
  final Rail rail;
  if (lower.contains('upi') || RegExp(r'auto[\s-]?pay').hasMatch(lower) || RegExp(r'\S@[a-z]{2,}').hasMatch(lower)) {
    rail = Rail.upi;
  } else if (RegExp(r'card|standing instruction|sihub|e-?mandate').hasMatch(lower)) {
    // E-mandates are how cards run recurring charges.
    rail = Rail.card;
  } else if (RegExp(r'\bn?ach\b|\becs\b|\bsip\b|mandate').hasMatch(lower)) {
    rail = Rail.nach;
  } else {
    rail = Rail.other;
  }

  final upcoming = _upcoming.hasMatch(body);
  var name = _findMerchant(body);
  final service = name == unknownMerchant ? null : knownService(name);
  if (service != null) name = service.name;

  return ParsedSms(
    name: name,
    amount: amount,
    rail: rail,
    explicit: explicit,
    upcoming: upcoming,
    date: upcoming ? _findDate(body, received) : received,
    service: service,
    currency: currency,
  );
}

/// Guesses what kind of payment this is from the merchant and the message.
Kind inferKind(String name, String body, KnownService? service) {
  if (service != null) return service.kind;
  final text = '$name $body'.toLowerCase();
  if (RegExp(r'mutual|\bmf\b|\bamc\b|\bsip\b|iccl|clearing corp|\bbse\b|zerodha|groww|kuvera|smallcase|\bnps\b')
      .hasMatch(text)) {
    return Kind.investment;
  }
  if (RegExp(r'insurance|\blic\b|assurance|premium|policy').hasMatch(text)) return Kind.insurance;
  if (RegExp(r'\bloan\b|\bemi\b|finance|finserv|housing').hasMatch(text)) return Kind.loan;
  return Kind.subscription;
}

/// Replaces long digit runs so a message can be shown or shared without
/// account or reference numbers.
String maskDigits(String body) =>
    body.replaceAllMapped(RegExp(r'\d{3,}'), (m) => 'x' * m.group(0)!.length);

String _findMerchant(String body) {
  for (final pattern in _merchantPatterns) {
    for (final m in pattern.allMatches(body)) {
      final name = _clean(m.group(1)!);
      if (name != null) return name;
    }
  }
  for (final m in _merchantGeneric.allMatches(body)) {
    final name = _clean(m.group(1)!);
    if (name != null) return name;
  }
  // Some card messages put the merchant alone on the line after the date.
  final lines = body.split('\n');
  for (var i = 0; i + 1 < lines.length; i++) {
    if (_dateLine.hasMatch(lines[i])) {
      final name = _clean(lines[i + 1]);
      if (name != null) return name;
    }
  }
  return unknownMerchant;
}

/// Tidies a candidate merchant name, or returns null if it is not one.
String? _clean(String raw) {
  var s = raw.trim();
  if (s.contains('@')) {
    // A UPI address: keep the part before the @, which often names the payee.
    s = s.split('@').first.replaceAll(RegExp(r'[._\-]'), ' ').replaceAll(RegExp(r'\d'), '');
  }
  // Card networks prefix the payment gateway: "PAY*NETFLIX", "RAZ*CULTFIT".
  s = s.replaceFirst(RegExp(r'^[A-Za-z.]{2,12}\s*\*\s*(?=\S)'), '');
  s = s.replaceAll(RegExp(r'[*_]'), ' ');
  s = s.replaceFirst(RegExp(r'^(?:your|the|m/s\.?)\s+', caseSensitive: false), '');
  s = s.replaceFirst(RegExp(r'^www\.', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'\b(?:pvt|private|ltd|limited)\b\.?', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'\s+'), ' ').replaceFirst(RegExp(r"[\s.,\-/']+$"), '').trim();

  final lower = s.toLowerCase();
  if (s.length < 2 || s.length > 40) return null;
  if (!RegExp(r'[A-Za-z]{2}').hasMatch(s)) return null;
  if (_notMerchants.contains(lower) || _notMerchantWords.hasMatch(s)) return null;
  if (RegExp(r'^\d{1,2}[-/ ]?(?:\d|[A-Za-z]{3}\b)').hasMatch(s)) return null;
  if (RegExp(r'\d').allMatches(s).length >= 5) return null;
  return _titleCase(s);
}

String _titleCase(String s) {
  // Leave mixed-case names such as "YouTube" as the bank wrote them.
  if (s != s.toUpperCase() && s != s.toLowerCase()) return s;
  return s
      .toLowerCase()
      .split(' ')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

DateTime? _validDate(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final d = DateTime(year, month, day);
  return (d.year == year && d.month == month && d.day == day) ? d : null;
}

DateTime? _findDate(String body, DateTime? received) {
  final iso = _isoDate.firstMatch(body);
  if (iso != null) {
    final valid = _validDate(
      int.parse(iso.group(1)!),
      int.parse(iso.group(2)!),
      int.parse(iso.group(3)!),
    );
    if (valid != null) return valid;
  }
  final n = _numericDate.firstMatch(body);
  if (n != null) {
    final day = int.parse(n.group(1)!);
    final month = int.parse(n.group(2)!);
    var year = int.parse(n.group(3)!);
    if (year < 100) year += 2000;
    final valid = _validDate(year, month, day);
    if (valid != null) return valid;
  }
  final t = _namedDate.firstMatch(body);
  if (t != null) {
    final day = int.parse(t.group(1)!);
    final month = _monthIndex[t.group(2)!.toLowerCase()]!;
    final base = received ?? DateTime.now();
    var year = t.group(3) == null ? base.year : int.parse(t.group(3)!);
    if (year < 100) year += 2000;
    var d = _validDate(year, month, day);
    if (d != null) {
      // "5 Jan" read in late December means next year.
      if (t.group(3) == null && d.isBefore(base.subtract(const Duration(days: 180)))) {
        d = _validDate(year + 1, month, day);
      }
      return d;
    }
  }
  return null;
}
