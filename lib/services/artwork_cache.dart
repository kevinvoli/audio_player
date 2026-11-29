import 'dart:convert';
import 'dart:io';

import 'package:audio_player/model/song.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef CacheDirectoryProvider = Future<Directory> Function();

/// Écrit la pochette de [song] dans le dossier cache et renvoie son URI, ou
/// `null` si le morceau n'a pas de pochette ou si l'écriture échoue.
///
/// Le nom du fichier est dérivé du chemin du morceau : un fichier déjà présent
/// est réutilisé tel quel. [cacheDirectory] est injectable pour les tests ;
/// par défaut, `getTemporaryDirectory()`.
Future<Uri?> artworkFileUri(
  Song song, {
  CacheDirectoryProvider cacheDirectory = getTemporaryDirectory,
}) async {
  final picture = song.picture;
  if (picture == null || picture.bytes.isEmpty) return null;
  try {
    final root = await cacheDirectory();
    final file = File(
      p.join(
        root.path,
        'artwork',
        '${stablePathHash(song.path)}${_extensionFor(picture.mimetype)}',
      ),
    );
    if (!await file.exists()) {
      await file.parent.create(recursive: true);
      await _writeAtomically(file, picture.bytes);
    }
    return Uri.file(file.path);
  } on Object {
    return null;
  }
}

int _partCounter = 0;

/// Écriture puis renommage : un fichier tronqué ne serait jamais réécrit.
/// Le nom temporaire est unique : deux résolutions concurrentes du même chemin
/// ne s'écrasent pas. Si le renommage échoue mais que le fichier final existe
/// (l'autre écriture a gagné), il est réutilisé.
Future<void> _writeAtomically(File file, List<int> bytes) async {
  final partial = File('${file.path}.${pid}_${_partCounter++}.part');
  try {
    await partial.writeAsBytes(bytes, flush: true);
    await partial.rename(file.path);
  } on Object {
    if (!await file.exists()) rethrow;
  } finally {
    try {
      if (await partial.exists()) await partial.delete();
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
