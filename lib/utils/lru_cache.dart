import 'dart:collection';

/// Cache à capacité bornée : au-delà, l'entrée la moins récemment utilisée est
/// évincée. Une valeur `null` est une entrée à part entière (voir
/// [containsKey]).
class LruCache<K, V> {
  final int capacity;
  final LinkedHashMap<K, V> _entries = LinkedHashMap<K, V>();

  LruCache(this.capacity) : assert(capacity > 0);

  int get length => _entries.length;

  /// Sans effet sur l'ordre d'éviction.
  bool containsKey(K key) => _entries.containsKey(key);

  /// Consulte sans rafraîchir : l'entrée garde son rang d'éviction.
  V? peek(K key) => _entries[key];

  /// Rafraîchit l'entrée : elle devient la plus récemment utilisée.
  V? get(K key) {
    if (!_entries.containsKey(key)) return null;
    final value = _entries.remove(key) as V;
    _entries[key] = value;
    return value;
  }

  void put(K key, V value) {
    _entries.remove(key);
    _entries[key] = value;
    if (_entries.length > capacity) _entries.remove(_entries.keys.first);
  }

  void clear() => _entries.clear();
}
