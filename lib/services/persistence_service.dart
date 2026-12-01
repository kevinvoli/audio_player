import 'dart:convert';
import 'package:audio_player/utils/playback_logic.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SessionSnapshot {
  const SessionSnapshot({
    required this.paths,
    this.currentPath,
    this.currentIndex = 0,
    this.positionMs = 0,
    this.shuffle = false,
    this.loopMode = defaultLoopMode,
    this.speed = 1.0,
    this.shuffleOrder,
  });

  static const defaultLoopMode = 'off';
  static const _loopModes = {'off', 'all', 'one'};

  factory SessionSnapshot.fromJson(Map<String, dynamic> json) {
    final paths = json['paths'];
    final path = json['currentPath'];
    final index = json['currentIndex'];
    final position = json['positionMs'];
    final shuffle = json['shuffle'];
    final loopMode = json['loopMode'];
    final speed = json['speed'];
    final order = json['shuffleOrder'];
    final restoredPaths = paths is List
        ? paths.whereType<String>().toList()
        : const <String>[];
    final restoredOrder = order is List
        ? order.whereType<int>().toList()
        : null;
    return SessionSnapshot(
      paths: restoredPaths,
      currentPath: path is String ? path : null,
      currentIndex: index is int && index >= 0 ? index : 0,
      positionMs: position is int && position >= 0 ? position : 0,
      shuffle: shuffle is bool && shuffle,
      loopMode: loopMode is String && _loopModes.contains(loopMode)
          ? loopMode
          : defaultLoopMode,
      speed: speed is num && speed.isFinite && speed > 0
          ? speed.toDouble()
          : 1.0,
      shuffleOrder:
          restoredOrder != null &&
              isPermutationOf(restoredOrder, restoredPaths.length)
          ? restoredOrder
          : null,
    );
  }

  final List<String> paths;
  final String? currentPath;

  /// Repli de `resolveRestoreIndex` quand [currentPath] a disparu de la file.
  final int currentIndex;
  final int positionMs;
  final bool shuffle;

  /// `LoopMode.name` : `off`, `all` ou `one`.
  final String loopMode;
  final double speed;

  /// Ordre de lecture aléatoire (positions vers index de [paths]), absent hors
  /// mode aléatoire.
  final List<int>? shuffleOrder;

  Map<String, dynamic> toJson() => {
    'paths': paths,
    'currentPath': currentPath,
    'currentIndex': currentIndex,
    'positionMs': positionMs,
    'shuffle': shuffle,
    'loopMode': loopMode,
    'speed': speed,
    if (shuffleOrder != null) 'shuffleOrder': shuffleOrder,
  };
}

class PersistenceService {
  static const _keySession = 'session_v2';

  static const _legacyKeyPaths = 'playlist_paths';
  static const _legacyKeyIndex = 'current_index';
  static const _legacyKeyPosition = 'current_position_ms';
  static const _legacyKeyPath = 'current_path';
  static const _legacyKeys = [
    _legacyKeyPaths,
    _legacyKeyIndex,
    _legacyKeyPosition,
    _legacyKeyPath,
  ];

  static Future<void> saveSession(SessionSnapshot session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySession, jsonEncode(session.toJson()));
  }

  /// Renvoie `null` sans session, ou si `session_v2` est illisible. Sans
  /// `session_v2`, reprend l'ancien format éclaté. Les anciennes clés sont
  /// toujours supprimées.
  static Future<SessionSnapshot?> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keySession);
    if (raw == null) return _migrateLegacy(prefs);
    await _removeLegacy(prefs);
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return SessionSnapshot.fromJson(decoded);
    } on FormatException {
      return null;
    }
  }

  static Future<SessionSnapshot?> _migrateLegacy(
    SharedPreferences prefs,
  ) async {
    final session = SessionSnapshot.fromJson({
      'paths': _decodeLegacyPaths(prefs.get(_legacyKeyPaths)),
      'currentPath': prefs.get(_legacyKeyPath),
      'currentIndex': prefs.get(_legacyKeyIndex),
      'positionMs': prefs.get(_legacyKeyPosition),
    });
    if (session.paths.isNotEmpty) await saveSession(session);
    await _removeLegacy(prefs);
    return session.paths.isEmpty ? null : session;
  }

  static Object? _decodeLegacyPaths(Object? raw) {
    if (raw is! String) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  static Future<void> _removeLegacy(SharedPreferences prefs) async {
    for (final key in _legacyKeys) {
      await prefs.remove(key);
    }
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keySession);
    await _removeLegacy(prefs);
  }
}
