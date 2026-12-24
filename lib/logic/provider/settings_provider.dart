import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider extends ChangeNotifier {
  final SharedPreferences? prefs;
  bool _notificationEnabled = true;
  bool _isLoaded = false;
  late final Future<void> initialized;
  static const String _kNotificationsKey = "notifications_enabled";

  bool get notificationEnabled => _notificationEnabled;
  bool get isLoaded => _isLoaded;

  SettingsProvider({this.prefs}) {
    initialized = _loadSettings();
  }

  Future<void> _loadSettings() async {
    _notificationEnabled = prefs?.getBool(_kNotificationsKey) ?? true;
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> toggleNotifications(bool newValue) async {
    _notificationEnabled = newValue;
    await prefs?.setBool(_kNotificationsKey, newValue);
    notifyListeners();
  }
}
