import 'package:flutter/services.dart';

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

class EqualizerService {
  static const _channel = MethodChannel('com.example.audio_player/equalizer');

  static Future<void> init(int sessionId) =>
      _channel.invokeMethod('init', {'sessionId': sessionId});

  static Future<List<EqualizerBand>> getBands() async {
    final raw = await _channel.invokeMethod<List>('getBands');
    return raw!
        .map((b) => EqualizerBand.fromMap(Map<String, dynamic>.from(b as Map)))
        .toList();
  }

  static Future<void> setBandLevel(int band, int levelMb) =>
      _channel.invokeMethod('setBandLevel', {'band': band, 'level': levelMb});

  static Future<void> setEnabled(bool enabled) =>
      _channel.invokeMethod('setEnabled', {'enabled': enabled});

  static Future<List<Map<String, dynamic>>> getPresets() async {
    final raw = await _channel.invokeMethod<List>('getPresets');
    return raw!
        .map((p) => Map<String, dynamic>.from(p as Map))
        .toList();
  }

  static Future<void> usePreset(int preset) =>
      _channel.invokeMethod('usePreset', {'preset': preset});

  static Future<void> release() => _channel.invokeMethod('release');
}
