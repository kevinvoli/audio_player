import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/utils/lru_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef CacheDirectoryProvider = Future<Directory> Function();

/// Pochette intégrée à un fichier audio.
typedef EmbeddedArtwork = ({Uint8List bytes, String mimetype});

/// Lit la pochette d'un fichier audio, de façon synchrone (appelée dans un
/// isolate) ; `null` s'il n'en a pas, exception si le fichier est illisible.
typedef ArtworkExtractor = EmbeddedArtwork? Function(String path);

/// Exécute un calcul hors de l'isolate courant ; `Isolate.run` en production.
typedef BackgroundRunner =
    Future<R> Function<R>(FutureOr<R> Function() computation);

Future<R> _runInIsolate<R>(FutureOr<R> Function() computation) =>
    Isolate.run(computation);

/// Première pochette non vide du fichier. Pur Dart : utilisable dans un isolate.
EmbeddedArtwork? readEmbeddedArtwork(String path) {
  final meta = readMetadata(File(path), getImage: true);
  for (final picture in meta.pictures) {
    if (picture.bytes.isNotEmpty) {
      return (bytes: picture.bytes, mimetype: picture.mimetype);
    }
  }
  return null;
}

typedef ArtworkBytesReader = Future<Uint8List?> Function(String path);

const _artworkExtensions = ['.jpg', '.png', '.webp'];
const _noArtworkMarker = '.none';

Future<Directory>? _temporaryDirectory;

/// `getTemporaryDirectory()` interroge la plateforme : le résultat est gardé,
/// sauf en cas d'échec.
Future<Directory> _cachedTemporaryDirectory() {
  final pending = _temporaryDirectory ??= getTemporaryDirectory();
  return pending.catchError((Object error, StackTrace stack) {
    _temporaryDirectory = null;
    Error.throwWithStackTrace(error, stack);
  });
}

/// Noms des fichiers du dossier `artwork/`, listé une seule fois puis tenu à
/// jour à chaque écriture : une résolution n'a plus à tester l'existence de
/// chaque fichier. Source unique pour [artworkFileUri] et [readArtworkBytes].
class _ArtworkIndex {
  static final Map<String, _ArtworkIndex> _instances = {};

  factory _ArtworkIndex.at(String directory) =>
      _instances.putIfAbsent(directory, () => _ArtworkIndex._(directory));

  _ArtworkIndex._(this.directory);

  final String directory;
  Future<Set<String>>? _names;

  Future<Set<String>> _load() => _names ??= _list();

  Future<Set<String>> _list() async {
    try {
      final dir = Directory(directory);
      if (!await dir.exists()) return <String>{};
      return {await for (final entry in dir.list()) p.basename(entry.path)};
    } on Object {
      return <String>{};
    }
  }

  /// Nom du fichier de pochette, ou du marqueur `.none`, de [hash] ; `null` si
  /// le morceau n'a jamais été résolu.
  Future<String?> lookup(String hash) async {
    final names = await _load();
    for (final extension in _artworkExtensions) {
      if (names.contains('$hash$extension')) return '$hash$extension';
    }
    final marker = '$hash$_noArtworkMarker';
    return names.contains(marker) ? marker : null;
  }

  Future<void> record(String name) async => (await _load()).add(name);

  String pathOf(String name) => p.join(directory, name);
}

Future<_ArtworkIndex> _indexIn(CacheDirectoryProvider cacheDirectory) async {
  final root = await cacheDirectory();
  return _ArtworkIndex.at(p.join(root.path, 'artwork'));
}

/// Octets de la pochette d'un morceau : fichier déjà écrit pour la
/// notification s'il existe (aucune relecture du morceau), `null` direct si le
/// marqueur `.none` est présent, sinon lecture du fichier audio dans un
/// isolate. Une erreur de lecture remonte à l'appelant.
///
/// [cacheDirectory], [extract] et [runInBackground] sont injectables pour les
/// tests.
Future<Uint8List?> readArtworkBytes(
  String path, {
  CacheDirectoryProvider cacheDirectory = _cachedTemporaryDirectory,
  ArtworkExtractor extract = readEmbeddedArtwork,
  BackgroundRunner runInBackground = _runInIsolate,
}) async {
  try {
    final index = await _indexIn(cacheDirectory);
    final name = await index.lookup(stablePathHash(path));
    if (name != null) {
      if (name.endsWith(_noArtworkMarker)) return null;
      return await File(index.pathOf(name)).readAsBytes();
    }
  } on Object {
    // Dossier ou fichier cache inutilisable : repli sur le fichier audio.
  }
  return runInBackground(() => extract(path)?.bytes);
}

/// Octets des pochettes, lus à la demande et gardés dans un cache LRU (les
/// morceaux sans pochette aussi). Les demandes concurrentes pour un même
/// chemin partagent une seule lecture ; au plus [concurrency] lectures
/// tournent en même temps et les demandes les plus récentes passent d'abord
/// (celles des lignes déjà sorties de l'écran attendent).
class ArtworkBytesCache {
  static const defaultCapacity = 50;
  static const defaultConcurrency = 3;

  static final ArtworkBytesCache _shared = ArtworkBytesCache();

  /// Remplace [shared] dans les tests de widgets (aucune lecture réelle).
  @visibleForTesting
  static ArtworkBytesCache? debugOverride;

  /// Instance de l'application.
  static ArtworkBytesCache get shared => debugOverride ?? _shared;

  final ArtworkBytesReader _read;
  final LruCache<String, Uint8List?> _cache;
  final int _concurrency;
  final Map<String, Completer<Uint8List?>> _inFlight = {};
  final List<String> _waiting = [];
  int _running = 0;

  ArtworkBytesCache({
    int capacity = defaultCapacity,
    int concurrency = defaultConcurrency,
    ArtworkBytesReader reader = readArtworkBytes,
  }) : _read = reader,
       _concurrency = concurrency,
       _cache = LruCache(capacity);

  /// Octets déjà en cache, sans lecture ; `null` si absents ou si le morceau
  /// n'a pas de pochette. Ne modifie pas l'ordre d'éviction.
  Uint8List? peek(String path) => _cache.peek(path);

  Future<Uint8List?> bytesFor(String path) {
    if (_cache.containsKey(path)) return Future.value(_cache.get(path));
    final pending = _inFlight[path];
    if (pending != null) {
      if (_waiting.remove(path)) _waiting.add(path);
      return pending.future;
    }
    final completer = _inFlight[path] = Completer<Uint8List?>();
    _waiting.add(path);
    _startWaiting();
    return completer.future;
  }

  void _startWaiting() {
    while (_running < _concurrency && _waiting.isNotEmpty) {
      _running++;
      unawaited(_load(_waiting.removeLast()));
    }
  }

  Future<void> _load(String path) async {
    Uint8List? bytes;
    try {
      bytes = await _read(path);
      _cache.put(path, bytes);
    } on Object {
      bytes = null;
    }
    _running--;
    _inFlight.remove(path)!.complete(bytes);
    _startWaiting();
  }
}

Future<Uint8List?> bytesFor(String path) =>
    ArtworkBytesCache.shared.bytesFor(path);

/// Écrit la pochette de [song] dans le dossier cache et renvoie son URI, ou
/// `null` si le morceau n'a pas de pochette ou si l'extraction échoue.
///
/// Le nom du fichier est dérivé du chemin du morceau : un fichier déjà présent
/// est réutilisé sans relire le morceau. Un morceau sans pochette laisse un
/// marqueur vide (`.none`) pour ne pas être relu au lancement suivant. La
/// lecture et l'écriture se font dans un isolate : les octets ne transitent
/// pas par l'isolate principal.
///
/// [cacheDirectory], [extract] et [runInBackground] sont injectables pour les
/// tests ; par défaut, `getTemporaryDirectory()` (mémorisé),
/// [readEmbeddedArtwork] et `Isolate.run`.
Future<Uri?> artworkFileUri(
  Song song, {
  CacheDirectoryProvider cacheDirectory = _cachedTemporaryDirectory,
  ArtworkExtractor extract = readEmbeddedArtwork,
  BackgroundRunner runInBackground = _runInIsolate,
}) async {
  try {
    final index = await _indexIn(cacheDirectory);
    final hash = stablePathHash(song.path);
    final known = await index.lookup(hash);
    if (known != null) {
      return known.endsWith(_noArtworkMarker)
          ? null
          : Uri.file(index.pathOf(known));
    }

    final songPath = song.path;
    final base = index.pathOf(hash);
    final written = await runInBackground(
      () => _extractToFile(base, songPath, extract),
    );
    await index.record(
      written == null ? '$hash$_noArtworkMarker' : p.basename(written),
    );
    return written == null ? null : Uri.file(written);
  } on Object {
    return null;
  }
}

/// Renvoie le chemin du fichier écrit, ou `null` (marqueur écrit) si le
/// morceau n'a pas de pochette.
String? _extractToFile(String base, String songPath, ArtworkExtractor extract) {
  final artwork = extract(songPath);
  final target = artwork == null
      ? File('$base$_noArtworkMarker')
      : File('$base${_extensionFor(artwork.mimetype)}');
  Directory(p.dirname(target.path)).createSync(recursive: true);
  _writeAtomicallySync(target, artwork?.bytes ?? const <int>[]);
  return artwork == null ? null : target.path;
}

final Random _random = Random();

/// Écriture puis renommage : un fichier tronqué ne serait jamais réécrit.
/// Le nom temporaire est unique (les isolates ne partagent aucun compteur) :
/// deux résolutions concurrentes du même chemin ne s'écrasent pas. Si le
/// renommage échoue mais que le fichier final existe (l'autre écriture a
/// gagné), il est réutilisé.
void _writeAtomicallySync(File file, List<int> bytes) {
  final partial = File('${file.path}.${pid}_${_random.nextInt(1 << 32)}.part');
  try {
    partial.writeAsBytesSync(bytes, flush: true);
    partial.renameSync(file.path);
  } on Object {
    if (!file.existsSync()) rethrow;
  } finally {
    try {
      if (partial.existsSync()) partial.deleteSync();
    } on Object {
      // best effort : le cache temporaire est purgeable par le système
    }
  }
}

/// Hash FNV-1a 64 bits du chemin, stable d'un lancement à l'autre
/// (`String.hashCode` ne l'est pas).
String stablePathHash(String path) {
  const prime = 0x100000001b3;
  var hash = 0xcbf29ce484222325;
  for (final byte in utf8.encode(path)) {
    hash = (hash ^ byte) * prime;
  }
  // Un int Dart est signé sur 64 bits : on affiche les deux moitiés non signées.
  String half(int value) =>
      (value & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return half(hash >> 32) + half(hash);
}

String _extensionFor(String mimetype) {
  final type = mimetype.toLowerCase();
  if (type.contains('png')) return '.png';
  if (type.contains('webp')) return '.webp';
  return '.jpg';
}
