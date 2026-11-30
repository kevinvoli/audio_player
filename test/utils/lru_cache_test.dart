import 'package:audio_player/utils/lru_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stocke et relit les valeurs', () {
    final cache = LruCache<String, int>(3)..put('a', 1);

    expect(cache.get('a'), 1);
    expect(cache.get('b'), isNull);
    expect(cache.length, 1);
  });

  test('capacité dépassée : le moins récemment utilisé est évincé', () {
    final cache = LruCache<String, int>(2)
      ..put('a', 1)
      ..put('b', 2)
      ..put('c', 3);

    expect(cache.length, 2);
    expect(cache.containsKey('a'), isFalse);
    expect(cache.containsKey('b'), isTrue);
    expect(cache.containsKey('c'), isTrue);
  });

  test('get rafraîchit : l\'entrée consultée survit', () {
    final cache = LruCache<String, int>(2)
      ..put('a', 1)
      ..put('b', 2);

    cache.get('a');
    cache.put('c', 3);

    expect(cache.containsKey('a'), isTrue);
    expect(cache.containsKey('b'), isFalse);
  });

  test('peek et containsKey ne rafraîchissent pas', () {
    final cache = LruCache<String, int>(2)
      ..put('a', 1)
      ..put('b', 2);

    expect(cache.peek('a'), 1);
    expect(cache.containsKey('a'), isTrue);
    cache.put('c', 3);

    expect(cache.containsKey('a'), isFalse);
  });

  test('put sur une clé existante : remplace et rafraîchit', () {
    final cache = LruCache<String, int>(2)
      ..put('a', 1)
      ..put('b', 2)
      ..put('a', 10)
      ..put('c', 3);

    expect(cache.length, 2);
    expect(cache.peek('a'), 10);
    expect(cache.containsKey('b'), isFalse);
  });

  test('null est une valeur valide, distincte d\'une clé absente', () {
    final cache = LruCache<String, int?>(2)..put('a', null);

    expect(cache.containsKey('a'), isTrue);
    expect(cache.get('a'), isNull);
    expect(cache.containsKey('z'), isFalse);
  });

  test('une entrée null consultée est rafraîchie', () {
    final cache = LruCache<String, int?>(2)
      ..put('a', null)
      ..put('b', 2);

    cache.get('a');
    cache.put('c', 3);

    expect(cache.containsKey('a'), isTrue);
    expect(cache.containsKey('b'), isFalse);
  });

  test('clear vide le cache', () {
    final cache = LruCache<String, int>(2)
      ..put('a', 1)
      ..clear();

    expect(cache.length, 0);
    expect(cache.containsKey('a'), isFalse);
  });
}
