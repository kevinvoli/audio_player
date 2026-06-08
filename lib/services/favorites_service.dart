import 'package:shared_preferences/shared_preferences.dart';

class FavoritesService {
  static const _key = 'favorites';

  static Future<Set<String>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_key)?.toSet() ?? {};
  }

  static Future<void> _save(Set<String> paths) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, paths.toList());
  }

  static Future<bool> isFavorite(String path) async {
    final favs = await _load();
    return favs.contains(path);
  }

  static Future<void> toggle(String path) async {
    final favs = await _load();
    if (favs.contains(path)) {
      favs.remove(path);
    } else {
      favs.add(path);
    }
    await _save(favs);
  }

  static Future<Set<String>> getAll() => _load();
}
