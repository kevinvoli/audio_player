import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FavoritesService {
  static const _key = 'favorites';

  static Set<String>? _cache;
  static Future<void> _writes = Future.value();
  static final _favorites = ValueNotifier<Set<String>>(const {});

  /// Chemins favoris, relus par les écrans : mis à jour après le chargement et
  /// après chaque [toggle], retour en arrière compris.
  static ValueListenable<Set<String>> get favorites => _favorites;

  static void _publish() => _favorites.value = Set.unmodifiable(_cache!);

  static Future<Set<String>> _load() async {
    if (_cache == null) {
      final prefs = await SharedPreferences.getInstance();
      if (_cache == null) {
        _cache = prefs.getStringList(_key)?.toSet() ?? {};
        _publish();
      }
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

  static Future<void> toggle(String path) async {
    final favs = await _load();
    final added = !favs.remove(path);
    if (added) favs.add(path);
    _publish();
    try {
      await _persist(favs);
    } on Object catch (e) {
      if (added) {
        favs.remove(path);
      } else {
        favs.add(path);
      }
      _publish();
      debugPrint('Favoris non persistés, modification annulée : $e');
    }
  }

  static Future<Set<String>> getAll() async => Set.of(await _load());

  /// Lance le chargement sans l'attendre : [favorites] se met à jour à son
  /// terme.
  static void preload() => unawaited(
    _load().then(
      (_) {},
      onError: (Object e) => debugPrint('Favoris illisibles : $e'),
    ),
  );

  @visibleForTesting
  static void resetCache() {
    _cache = null;
    _favorites.value = const {};
    _writes = Future.value();
  }
}
