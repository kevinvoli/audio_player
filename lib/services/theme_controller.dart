import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _modeKey = 'theme_mode';
const _legacyDarkKey = 'theme_dark';

final themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.dark);

Future<void> loadThemeMode() async {
  final prefs = await SharedPreferences.getInstance();
  final stored = prefs.getString(_modeKey);
  final mode = ThemeMode.values.where((m) => m.name == stored).firstOrNull;
  if (mode != null) {
    themeModeNotifier.value = mode;
    return;
  }
  final legacyDark = prefs.getBool(_legacyDarkKey);
  if (legacyDark == null) return;
  themeModeNotifier.value = legacyDark ? ThemeMode.dark : ThemeMode.light;
  await prefs.setString(_modeKey, themeModeNotifier.value.name);
  await prefs.remove(_legacyDarkKey);
}

Future<void> setThemeMode(ThemeMode mode) async {
  themeModeNotifier.value = mode;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_modeKey, mode.name);
  await prefs.remove(_legacyDarkKey);
}
