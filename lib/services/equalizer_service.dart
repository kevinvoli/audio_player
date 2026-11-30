import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_player/services/player_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EqualizerBand {
  final int index;
  final int centerFreqMilliHz;
  int levelMillibels;
  final int minLevel;
  final int maxLevel;

  EqualizerBand({
    required this.index,
    required this.centerFreqMilliHz,
    required this.levelMillibels,
    required this.minLevel,
    required this.maxLevel,
  });

  factory EqualizerBand.fromMap(Map<String, dynamic> m) => EqualizerBand(
    index: m['index'] as int,
    centerFreqMilliHz: m['centerFreq'] as int,
    levelMillibels: m['level'] as int,
    minLevel: m['minLevel'] as int,
    maxLevel: m['maxLevel'] as int,
  );

  String get freqLabel {
    final hz = centerFreqMilliHz / 1000;
    if (hz >= 1000) {
      final khz = hz / 1000;
      return '${khz == khz.truncateToDouble() ? khz.toInt() : khz.toStringAsFixed(1)} kHz';
    }
    return '${hz.toInt()} Hz';
  }

  double get levelDb => levelMillibels / 100.0;
  double get minLevelDb => minLevel / 100.0;
  double get maxLevelDb => maxLevel / 100.0;
}

class EqualizerSettings {
  final bool enabled;
  final int? presetIndex;
  final List<int> bandLevels;

  const EqualizerSettings({
    this.enabled = false,
    this.presetIndex,
    this.bandLevels = const [],
  });

  factory EqualizerSettings.fromJson(Map<String, dynamic> json) {
    final enabled = json['enabled'];
    final presetIndex = json['presetIndex'];
    final bandLevels = json['bandLevels'];
    return EqualizerSettings(
      enabled: enabled is bool ? enabled : false,
      presetIndex: presetIndex is int ? presetIndex : null,
      bandLevels: bandLevels is List
          ? bandLevels.whereType<num>().map((l) => l.toInt()).toList()
          : const [],
    );
  }

  EqualizerSettings copyWith({
    bool? enabled,
    int? presetIndex,
    bool clearPreset = false,
    List<int>? bandLevels,
  }) => EqualizerSettings(
    enabled: enabled ?? this.enabled,
    presetIndex: clearPreset ? null : (presetIndex ?? this.presetIndex),
    bandLevels: bandLevels ?? this.bandLevels,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'presetIndex': presetIndex,
    'bandLevels': bandLevels,
  };
}

class EqualizerService {
  static const String channelName = 'com.example.audio_player/equalizer';
  static const String settingsKey = 'equalizer_settings';

  static final EqualizerService instance = EqualizerService._();

  final MethodChannel _channel;
  final Stream<int?>? _sessionIdStream;
  final bool _isAndroid;

  @visibleForTesting
  EqualizerService.forTesting({
    MethodChannel? channel,
    Stream<int?>? sessionIdStream,
    bool isAndroid = true,
  }) : _channel = channel ?? const MethodChannel(channelName),
       _sessionIdStream = sessionIdStream,
       _isAndroid = isAndroid;

  EqualizerService._()
    : _channel = const MethodChannel(channelName),
      _sessionIdStream = null,
      _isAndroid = Platform.isAndroid;

  EqualizerSettings _settings = const EqualizerSettings();
  bool _started = false;
  bool _attached = false;
  StreamSubscription<void>? _subscription;

  EqualizerSettings get settings => _settings;
  bool get isAttached => _attached;
  bool get isAndroid => _isAndroid;

  Future<void> start() async {
    if (!_isAndroid || _started) return;
    _started = true;
    _settings = await _loadSettings();
    final Stream<int?> sessionIds =
        _sessionIdStream ?? PlayerService().player.androidAudioSessionIdStream;
    _subscription = sessionIds
        .where((id) => id != null)
        .distinct()
        .asyncMap((id) => _attach(id!))
        .listen((_) {});
  }

  Future<void> _attach(int sessionId) async {
    try {
      await _channel.invokeMethod<void>('init', {'sessionId': sessionId});
      _attached = true;
    } catch (e) {
      _attached = false;
      debugPrint('Égaliseur : attachement impossible ($e)');
      return;
    }
    try {
      await _applySettings();
    } catch (e) {
      debugPrint('Égaliseur : réglages non appliqués ($e)');
    }
  }

  Future<void> _applySettings() async {
    final preset = _settings.presetIndex;
    if (preset != null) {
      await _channel.invokeMethod<void>('usePreset', {'preset': preset});
    } else {
      final bandCount = (await _nativeBandLevels()).length;
      final levels = _settings.bandLevels;
      for (var i = 0; i < levels.length && i < bandCount; i++) {
        await _channel.invokeMethod<void>('setBandLevel', {
          'band': i,
          'level': levels[i],
        });
      }
    }
    await _channel.invokeMethod<void>('setEnabled', {
      'enabled': _settings.enabled,
    });
    _settings = _settings.copyWith(bandLevels: await _nativeBandLevels());
  }

  Future<EqualizerSettings> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(settingsKey);
      if (raw == null) return const EqualizerSettings();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return EqualizerSettings.fromJson(decoded);
      }
    } catch (e) {
      debugPrint('Égaliseur : réglages illisibles ($e)');
    }
    return const EqualizerSettings();
  }

  Future<List<int>> _nativeBandLevels() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('getBandLevels');
    return (raw ?? const <dynamic>[]).map((l) => l as int).toList();
  }

  Future<List<EqualizerBand>> getBands() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('getBands');
    return (raw ?? const <dynamic>[])
        .map((b) => EqualizerBand.fromMap(Map<String, dynamic>.from(b as Map)))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getPresets() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('getPresets');
    return (raw ?? const <dynamic>[])
        .map((p) => Map<String, dynamic>.from(p as Map))
        .toList();
  }

  Future<bool> getEnabled() async =>
      await _channel.invokeMethod<bool>('getEnabled') ?? false;

  Future<void> setEnabled(bool enabled) async {
    await _channel.invokeMethod<void>('setEnabled', {'enabled': enabled});
    _settings = _settings.copyWith(enabled: enabled);
    await persist();
  }

  Future<void> setBandLevel(int band, int levelMb) async {
    final known = _settings.bandLevels;
    final isKnown = band < known.length;
    if (isKnown) {
      _settings = _settings.copyWith(
        bandLevels: List<int>.of(known)..[band] = levelMb,
        clearPreset: true,
      );
    }
    await _channel.invokeMethod<void>('setBandLevel', {
      'band': band,
      'level': levelMb,
    });
    if (!isKnown) {
      _settings = _settings.copyWith(
        bandLevels: await _nativeBandLevels(),
        clearPreset: true,
      );
    }
  }

  Future<void> persist() async {
    final settings = _settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(settingsKey, jsonEncode(settings.toJson()));
  }

  Future<void> usePreset(int preset) async {
    await _channel.invokeMethod<void>('usePreset', {'preset': preset});
    final levels = await _nativeBandLevels();
    _settings = _settings.copyWith(presetIndex: preset, bandLevels: levels);
    await persist();
  }

  Future<void> resetBands() async {
    final count = (await _nativeBandLevels()).length;
    for (var i = 0; i < count; i++) {
      await _channel.invokeMethod<void>('setBandLevel', {
        'band': i,
        'level': 0,
      });
    }
    _settings = _settings.copyWith(
      bandLevels: List<int>.filled(count, 0),
      clearPreset: true,
    );
    await persist();
  }

  Future<void> release() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    _attached = false;
    try {
      await _channel.invokeMethod<void>('release');
    } catch (e) {
      debugPrint('Égaliseur : libération impossible ($e)');
    }
  }
}
