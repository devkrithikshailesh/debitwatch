import 'l10n_en.dart';
import 'l10n_hi.dart';
import 'l10n_ta.dart';

/// Tiny translation layer. English text is the key, so a missing entry
/// falls back to English instead of showing a blank.
class L {
  /// 'en', 'hi' or 'ta'.
  static String code = 'en';

  /// Each language under its own name, in its own script.
  static const languages = {'en': 'English', 'hi': 'हिन्दी', 'ta': 'தமிழ்'};

  static Map<String, String> get _table => switch (code) {
        'hi' => hindi,
        'ta' => tamil,
        _ => const {},
      };

  static String lookup(String s) => _table[s] ?? s;

  /// The short form used under a bottom tab, where there is room for one
  /// word on one line; the usual text when no short form is needed.
  static String tab(String s) => _table['$s (tab)'] ?? lookup(s);

  /// The wording for a count of exactly one, when it differs.
  static String? one(String s) => _table['$s#1'] ?? (code == 'en' ? englishOne[s] : null);
}

extension Tr on String {
  /// This text in the chosen language.
  String get tr => L.lookup(this);

  /// Translates, then fills `{name}` placeholders from [args]. When the
  /// count `n` is exactly 1 the singular wording is used, if there is one.
  String trp(Map<String, Object?> args) {
    var out = (args['n'] == 1 ? L.one(this) : null) ?? L.lookup(this);
    args.forEach((k, v) => out = out.replaceAll('{$k}', '$v'));
    return out;
  }
}

final _seen = RegExp(r'^Mandate notice, seen (\d+) times$');
final _charged = RegExp(r'^Known subscription, charged (\d+) times$');
final _same = RegExp(r'^Same amount (\d+) times, (.+)$');

/// The scan's reason for a find, in the chosen language. Reasons are saved
/// in English with the find, so they are translated when shown.
String localReason(String reason) {
  var m = _seen.firstMatch(reason);
  if (m != null) return 'Mandate notice, seen {n} times'.trp({'n': m[1]});
  m = _charged.firstMatch(reason);
  if (m != null) return 'Known subscription, charged {n} times'.trp({'n': m[1]});
  m = _same.firstMatch(reason);
  if (m != null) {
    final cycle = m[2]!;
    final label = '${cycle[0].toUpperCase()}${cycle.substring(1)}'.tr;
    return 'Same amount {n} times, {cycle}'.trp({'n': m[1], 'cycle': L.code == 'en' ? cycle : label});
  }
  return reason.tr;
}

/// A find's name; the stand-in for an unreadable merchant is translated.
String localName(String name) => name == 'Unknown merchant' ? name.tr : name;
