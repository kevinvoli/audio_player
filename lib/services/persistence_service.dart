import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class PersistenceService {
  static const _keyPaths = 'playlist_paths';
  static const _keyIndex = 'current_index';
  static const _keyPosition = 'current_position_ms';
  static const _keyPath = 'current_path';

  static Future<void> savePlaylist(List<String> paths) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPaths, jsonEncode(paths));
  }

  static Future<List<String>> loadPlaylist() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyPaths);
    if (raw == null) return [];
    try {
      return List<String>.from(jsonDecode(raw) as List);
    } on Object {
      return [];
    }
  }

  static Future<void> saveCurrentIndex(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyIndex, index);
  }

  static Future<int> loadCurrentIndex() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyIndex) ?? 0;
  }

  static Future<void> saveCurrentPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPath, path);
  }

  static Future<String?> loadCurrentPath() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyPath);
  }

  static Future<void> savePosition(Duration position) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyPosition, position.inMilliseconds);
  }

  static Future<Duration> loadPosition() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_keyPosition) ?? 0;
    return Duration(milliseconds: ms);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyPaths);
    await prefs.remove(_keyIndex);
    await prefs.remove(_keyPath);
    await prefs.remove(_keyPosition);
  }
}
