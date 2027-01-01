import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Who is using the app. There are no accounts: the person gives a name,
/// it is kept on the phone, and every feature is open to them.
class Auth extends ChangeNotifier {
  static const _nameKey = 'debitwatch.name';

  /// Set by builds that had a "continue as guest" button; still honoured so
  /// those installs do not see the welcome screen again.
  static const _legacyGuestKey = 'debitwatch.guest';

  String? _name;
  bool _started = false;

  /// True once the welcome screen has been completed.
  bool get signedIn => _started;

  /// The name given at the start; empty for installs that predate it.
  String get name => _name ?? '';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _name = prefs.getString(_nameKey);
    _started = _name != null || (prefs.getBool(_legacyGuestKey) ?? false);
    notifyListeners();
  }

  /// Saves the name and opens the app. Also used to change the name later.
  Future<void> start(String name) async {
    _name = name.trim();
    _started = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, _name!);
    notifyListeners();
  }

  /// Forgets the name, so the welcome screen shows again.
  Future<void> reset() async {
    _name = null;
    _started = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_nameKey);
    await prefs.remove(_legacyGuestKey);
    notifyListeners();
  }
}
