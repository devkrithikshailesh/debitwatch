import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:debitwatch/l10n.dart';
import 'package:debitwatch/l10n_en.dart';
import 'package:debitwatch/l10n_hi.dart';
import 'package:debitwatch/l10n_ta.dart';

final _slot = RegExp(r'\{(\w+)\}');
Set<String> _slots(String s) => _slot.allMatches(s).map((m) => m[1]!).toSet();

final _devanagari = RegExp(r'[\u0900-\u097F]');
final _tamil = RegExp(r'[\u0B80-\u0BFF]');

/// Every piece of text the screens translate with `.tr` or `.trp`.
Set<String> _usedKeys() {
  final found = <String>{};
  final literal = RegExp(r"'((?:[^'\\$]|\\.)*)'\s*\.trp?\b");
  for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
    if (!f.path.endsWith('.dart') || f.path.contains('l10n')) continue;
    for (final m in literal.allMatches(f.readAsStringSync())) {
      found.add(m[1]!.replaceAll(r"\'", "'"));
    }
  }
  return found;
}

void main() {
  tearDown(() => L.code = 'en');
  tabLabelChecks();

  // Placeholder text in form fields that is the same in every language.
  const sameEverywhere = {'Netflix', 'UPI AutoPay of Rs 199.00 to ...'};

  for (final (name, table, own, other) in [
    ('Hindi', hindi, _devanagari, _tamil),
    ('Tamil', tamil, _tamil, _devanagari),
  ]) {
    test('$name has every text the screens show', () {
      final missing = _usedKeys().difference(sameEverywhere).where((k) => !table.containsKey(k)).toList();
      expect(missing, isEmpty);
    });

    test('$name keeps each placeholder of the English text', () {
      for (final e in table.entries) {
        final key = e.key.endsWith('#1') ? e.key.substring(0, e.key.length - 2) : e.key;
        final want = _slots(key);
        // The singular wording may write "1" in place of {n}.
        if (e.key.endsWith('#1')) want.remove('n');
        expect(_slots(e.value).difference({'n'}), want.difference({'n'}), reason: e.key);
        if (!e.key.endsWith('#1')) expect(_slots(e.value), _slots(key), reason: e.key);
      }
    });

    test('$name text is never empty and never in the wrong script', () {
      for (final e in table.entries) {
        expect(e.value.trim(), isNotEmpty, reason: e.key);
        expect(other.hasMatch(e.value), isFalse, reason: e.key);
      }
      // Names of products and standards stay in Latin letters; the rest of
      // the table must be in the language's own script.
      final latinOnly = table.entries.where((e) => !own.hasMatch(e.value)).map((e) => e.key).toSet();
      expect(latinOnly, {'UPI AutoPay', 'NACH', 'SMS'});
    });

    test('$name has both tables in step', () {
      expect(hindi.keys.toSet(), tamil.keys.toSet());
    });

    test('$name ends sentences the way the English does', () {
      for (final e in table.entries) {
        final english = e.key.replaceAll('#1', '');
        if (english.endsWith('?')) expect(e.value.endsWith('?'), isTrue, reason: e.key);
        if (english.endsWith('…')) expect(e.value.endsWith('…'), isTrue, reason: e.key);
      }
    });
  }

  test('each language is offered under its own name', () {
    expect(L.languages, {'en': 'English', 'hi': 'हिन्दी', 'ta': 'தமிழ்'});
  });

  test('a count of one gets singular wording in every language', () {
    L.code = 'en';
    expect('{n} debits'.trp({'n': 1}), '1 debit');
    expect('{n} debits'.trp({'n': 3}), '3 debits');
    expect('{n} payments restored.'.trp({'n': 1}), '1 payment restored.');
    L.code = 'hi';
    expect('{n} payments restored.'.trp({'n': 1}), '1 भुगतान वापस आ गया।');
    expect('{n} payments restored.'.trp({'n': 4}), '4 भुगतान वापस आ गए।');
    L.code = 'ta';
    expect('{n} debits'.trp({'n': 1}), '1 டெபிட்');
    expect('{n} debits'.trp({'n': 3}), '3 டெபிட்கள்');
  });

  test('every singular English wording also exists in Hindi and Tamil', () {
    for (final k in englishOne.keys) {
      expect(hindi.containsKey('$k#1'), isTrue, reason: k);
      expect(tamil.containsKey('$k#1'), isTrue, reason: k);
    }
  });

  test('scan reasons and unknown names are translated when shown', () {
    L.code = 'en';
    expect(localReason('Same amount 4 times, monthly'), 'Same amount 4 times, monthly');
    expect(localName('Unknown merchant'), 'Unknown merchant');
    L.code = 'hi';
    expect(localReason('Same amount 4 times, monthly'), 'एक ही रक़म 4 बार, हर महीने');
    expect(localReason('Mandate notice'), 'मैंडेट की सूचना');
    L.code = 'ta';
    expect(localReason('Same amount 4 times, every 3 months'), 'ஒரே தொகை 4 முறை, 3 மாதங்களுக்கு ஒருமுறை');
    expect(localReason('Known subscription, charged 6 times'), 'அறியப்பட்ட சந்தா, 6 முறை வசூலிக்கப்பட்டது');
    expect(localName('Unknown merchant'), 'பெயர் தெரியவில்லை');
    expect(localName('Netflix'), 'Netflix');
  });

  test('Hindi spells borrowed sounds the same way throughout', () {
    // One spelling per word: with the dot (nukta), as the rest of the text has it.
    for (final e in hindi.entries) {
      for (final plain in ['रकम', 'तरीका', 'तरीके', 'बाकी', 'खर्च', 'तारीख ', 'जरूर', 'ज्यादा', 'सिर्फ ', 'फोन', 'हफ्त']) {
        expect(e.value.contains(plain), isFalse, reason: '${e.key}: $plain');
      }
    }
  });
}

// Kept apart from main() above so the tab-label rule reads on its own.
void tabLabelChecks() {
  test('bottom tab labels are one short word in every language', () {
    for (final code in L.languages.keys) {
      L.code = code;
      for (final t in ['Home', 'Payments', 'Alerts', 'Add']) {
        final label = L.tab(t);
        expect(label.contains(' '), isFalse, reason: '$code $t');
        expect(label.runes.length <= 11, isTrue, reason: '$code $t: $label');
      }
    }
    L.code = 'en';
  });
}
