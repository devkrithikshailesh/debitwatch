import 'l10n.dart';

/// Shown in Settings so an install can be checked. Keep in step with pubspec.yaml.
const appVersion = '1.3.0';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Rupees with Indian digit grouping: 1234567 becomes ₹12,34,567.
/// Paise are shown only when the amount is not a whole rupee.
String rupees(num amount) {
  final negative = amount < 0;
  final paise = (amount.abs() * 100).round();
  final whole = (paise ~/ 100).toString();
  final fraction = paise % 100;
  String grouped;
  if (whole.length <= 3) {
    grouped = whole;
  } else {
    final head = whole.substring(0, whole.length - 3);
    final tail = whole.substring(whole.length - 3);
    final parts = <String>[];
    var i = head.length;
    while (i > 0) {
      parts.insert(0, head.substring(i - 2 < 0 ? 0 : i - 2, i));
      i -= 2;
    }
    grouped = '${parts.join(',')},$tail';
  }
  final dec = fraction == 0 ? '' : '.${fraction.toString().padLeft(2, '0')}';
  return '${negative ? '-' : ''}₹$grouped$dec';
}

String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1].tr}';

String longDate(DateTime d) => '${d.day} ${_months[d.month - 1].tr} ${d.year}';

String monthName(DateTime d) => _monthNames[d.month - 1].tr;

/// "Today", "Tomorrow" or a short date, relative to [today].
String relativeDate(DateTime d, DateTime today) {
  final days = DateTime(d.year, d.month, d.day)
      .difference(DateTime(today.year, today.month, today.day))
      .inDays;
  if (days == 0) return 'Today'.tr;
  if (days == 1) return 'Tomorrow'.tr;
  return shortDate(d);
}

/// "Today", "Tomorrow", "In 5 days" or a short date for anything further out.
String dueLabel(DateTime d, DateTime today) {
  final days = DateTime(d.year, d.month, d.day)
      .difference(DateTime(today.year, today.month, today.day))
      .inDays;
  if (days == 0) return 'Today'.tr;
  if (days == 1) return 'Tomorrow'.tr;
  if (days > 1 && days <= 14) return 'In {n} days'.trp({'n': days});
  return shortDate(d);
}
