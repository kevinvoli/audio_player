import 'package:audio_player/services/equalizer_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Égaliseur natif simulé : 5 bandes (60 Hz, 240 Hz, 540 Hz, 960 Hz, 1,5 kHz) à
/// -6, -3, 0, +3 et +6 dB, sur une plage de ±15 dB, et 5 préréglages.
class EqualizerFixture {
  static const channel = MethodChannel(EqualizerService.channelName);

  bool enabled = true;

  late EqualizerService service;

  /// À appeler dans `setUp` ; `tearDown` libère le canal.
  Future<void> setUp() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, _handle);
    service = EqualizerService.forTesting(sessionIdStream: Stream.value(1));
    await service.start();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    // Le démarrage a appliqué les réglages par défaut (égaliseur coupé).
    enabled = true;
  }

  void tearDown() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  }

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'getBands':
        return [
          for (var i = 0; i < 5; i++)
            {
              'index': i,
              'centerFreq': 60000 * (i + 1) * (i + 1),
              'level': 300 * (i - 2),
              'minLevel': -1500,
              'maxLevel': 1500,
            },
        ];
      case 'getPresets':
        return [
          {'name': 'Normal'},
          {'name': 'Classique'},
          {'name': 'Danse'},
          {'name': 'Rock'},
          {'name': 'Musique de film'},
        ];
      case 'getBandLevels':
        return [-600, -300, 0, 300, 600];
      case 'getEnabled':
        return enabled;
      case 'setEnabled':
        enabled = (call.arguments as Map)['enabled'] as bool;
    }
    return null;
  }

  /// Laisse le chargement initial de la page (appels de canal) se terminer.
  Future<void> settlePage(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
}
