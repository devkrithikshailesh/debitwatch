import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Phone features reached through a small native Android handler (see
/// MainActivity.kt): files the user picks, the unlock prompt and the
/// home-screen widget. None of them is available on the web build.
class Device {
  static const _channel = MethodChannel('debitwatch/device');

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// True while the system file picker is open, so the app lock does not
  /// treat that as the user leaving the app.
  static bool busy = false;

  /// Lets the user choose where to save [text]. False when they cancel.
  static Future<bool> saveFile(String name, String mime, String text) async {
    if (!supported) return false;
    busy = true;
    try {
      return await _channel.invokeMethod<bool>(
              'saveFile', {'name': name, 'mime': mime, 'text': text}) ??
          false;
    } finally {
      // The app's "resumed" signal can arrive just after the picker's answer.
      Future.delayed(const Duration(seconds: 1), () => busy = false);
    }
  }

  /// Lets the user pick a file and returns its text, or null on cancel.
  static Future<String?> openFile() async {
    if (!supported) return null;
    busy = true;
    try {
      return await _channel.invokeMethod<String>('openFile');
    } finally {
      // The app's "resumed" signal can arrive just after the picker's answer.
      Future.delayed(const Duration(seconds: 1), () => busy = false);
    }
  }

  /// Whether the phone has a screen lock to check against.
  static Future<bool> canLock() async {
    if (!supported) return false;
    return await _channel.invokeMethod<bool>('canLock') ?? false;
  }

  /// Shows the fingerprint, face or PIN prompt. True when the user passes.
  static Future<bool> unlock(String title) async {
    if (!supported) return true;
    try {
      return await _channel.invokeMethod<bool>('unlock', {'title': title}) ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// Keeps screenshots and the Android app switcher from showing payment
  /// figures while app lock is enabled.
  static Future<void> setSecure(bool secure) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>('setSecure', {'secure': secure});
    } on PlatformException {
      // Non-fatal; app lock prompt still guards access.
    }
  }

  /// Saves the three lines the home-screen widget shows, then redraws it.
  static Future<void> updateWidget({
    required String label,
    required String total,
    required String next,
  }) async {
    if (!supported) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('debitwatch.widget.label', label);
    await prefs.setString('debitwatch.widget.total', total);
    await prefs.setString('debitwatch.widget.next', next);
    try {
      await _channel.invokeMethod<void>('updateWidget');
    } on PlatformException {
      // The widget is a convenience; failing to redraw it is not an error.
    }
  }
}
