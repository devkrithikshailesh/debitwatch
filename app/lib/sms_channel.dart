import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'models.dart';

/// Reads the SMS inbox through a small native Android handler (see
/// MainActivity.kt). Messages are parsed on the phone and never uploaded.
class SmsChannel {
  static const _channel = MethodChannel('debitwatch/sms');

  /// SMS can only be read on Android.
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> requestPermission() async {
    if (!supported) return false;
    return await _channel.invokeMethod<bool>('requestPermission') ?? false;
  }

  /// True when SMS access was already granted; never shows a prompt.
  static Future<bool> hasPermission() async {
    if (!supported) return false;
    return await _channel.invokeMethod<bool>('hasPermission') ?? false;
  }

  /// Opens this app's page in Android Settings, where permissions live.
  static Future<void> openAppSettings() async {
    if (!supported) return;
    await _channel.invokeMethod<void>('openAppSettings');
  }

  /// Messages received in the last [days] days.
  static Future<List<RawSms>> readInbox({int days = 400}) async {
    if (!supported) return const [];
    final since = DateTime.now()
        .subtract(Duration(days: days))
        .millisecondsSinceEpoch;
    final rows =
        await _channel.invokeListMethod<Map>('readInbox', {'since': since}) ??
            const [];
    return [
      for (final r in rows)
        RawSms(
          (r['address'] as String?) ?? '',
          (r['body'] as String?) ?? '',
          DateTime.fromMillisecondsSinceEpoch((r['date'] as num?)?.toInt() ?? 0),
        ),
    ];
  }
}
