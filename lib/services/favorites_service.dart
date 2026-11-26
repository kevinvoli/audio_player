import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FavoritesService {
  static const _key = 'favorites';

  static Set<String>? _cache;
  static Future<void> _writes = Future.value();

  static Future<Set<String>> _load() async {
    if (_cache == null) {
      final prefs = await SharedPreferences.getInstance();
      _cache ??= prefs.getStringList(_key)?.toSet() ?? {};
    }
    return _cache!;
  }

  static Future<void> _persist(Set<String> favs) {
    final snapshot = favs.toList();
    final write = _writes.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setStringList(_key, snapshot)) {
        throw StateError('Écriture des favoris refusée');
      }
    });
    _writes = write.catchError((Object _) {});
    return write;
  }

  static Future<bool> isFavorite(String path) async {
    final favs = await _load();
    return favs.contains(path);
  }

  static Future<void> toggle(String path) async {
    final favs = await _load();
    final added = !favs.remove(path);
    if (added) favs.add(path);
    try {
      await _persist(favs);
    } on Object catch (e) {
      if (added) {
        favs.remove(path);
      } else {
        favs.add(path);
      }
      debugPrint('Favoris non persistés, modification annulée : $e');
    }
  }

  static Future<Set<String>> getAll() async => Set.of(await _load());

  @visibleForTesting
  static void resetCache() {
    _cache = null;
    _writes = Future.value();
  }
}
