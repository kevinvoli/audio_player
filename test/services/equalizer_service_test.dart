import 'dart:async';
import 'dart:convert';

import 'package:audio_player/services/equalizer_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('EqualizerSettings', () {
    test('toJson/fromJson aller-retour', () {
      const settings = EqualizerSettings(
        enabled: true,
        presetIndex: 2,
        bandLevels: [100, -200, 0],
      );
      final restored = EqualizerSettings.fromJson(
        jsonDecode(jsonEncode(settings.toJson())) as Map<String, dynamic>,
      );
      expect(restored.enabled, isTrue);
      expect(restored.presetIndex, 2);
      expect(restored.bandLevels, [100, -200, 0]);
    });

    test('fromJson tolérant', () {
      final empty = EqualizerSettings.fromJson(<String, dynamic>{});
      expect(empty.enabled, isFalse);
      expect(empty.presetIndex, isNull);
      expect(empty.bandLevels, isEmpty);

      final garbage = EqualizerSettings.fromJson(<String, dynamic>{
        'enabled': 'oui',
        'presetIndex': 'x',
        'bandLevels': [1, 'a', 2.0],
      });
      expect(garbage.enabled, isFalse);
      expect(garbage.presetIndex, isNull);
      expect(garbage.bandLevels, [1, 2]);
    });
  });

  group('EqualizerService', () {
    const channel = MethodChannel(EqualizerService.channelName);
    late List<MethodCall> calls;
    late List<int> levels;
    late EqualizerService service;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      calls = [];
      levels = [0, 0, 0];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            switch (call.method) {
              case 'getBandLevels':
                return levels;
              case 'setBandLevel':
                final args = call.arguments as Map<Object?, Object?>;
                levels[args['band']! as int] = args['level']! as int;
                return null;
              case 'usePreset':
                levels = [300, 0, -300];
                return null;
              default:
                return null;
            }
          });
      service = EqualizerService.forTesting(
        channel: channel,
        sessionIdStream: const Stream<int?>.empty(),
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    Future<EqualizerSettings> persisted() async {
      final prefs = await SharedPreferences.getInstance();
      return EqualizerSettings.fromJson(
        jsonDecode(prefs.getString(EqualizerService.settingsKey)!)
            as Map<String, dynamic>,
      );
    }

    test('setEnabled persiste', () async {
      await service.setEnabled(true);
      expect(service.settings.enabled, isTrue);
      expect((await persisted()).enabled, isTrue);
    });

    test(
      'setBandLevel met à jour sans persister, persist enregistre',
      () async {
        await service.usePreset(1);
        await service.setBandLevel(1, 500);
        expect(service.settings.presetIndex, isNull);
        expect(service.settings.bandLevels, [300, 500, -300]);
        expect((await persisted()).presetIndex, 1);
        await service.persist();
        final saved = await persisted();
        expect(saved.presetIndex, isNull);
        expect(saved.bandLevels, [300, 500, -300]);
      },
    );

    test('persist juste après un setBandLevel non attendu', () async {
      await service.usePreset(1);
      unawaited(service.setBandLevel(0, 700));
      await service.persist();
      expect((await persisted()).bandLevels, [700, 0, -300]);
    });

    test('usePreset relit les niveaux natifs', () async {
      await service.usePreset(1);
      final saved = await persisted();
      expect(saved.presetIndex, 1);
      expect(saved.bandLevels, [300, 0, -300]);
    });

    test('resetBands remet les bandes à zéro', () async {
      levels = [100, 200, 300];
      await service.resetBands();
      expect((await persisted()).bandLevels, [0, 0, 0]);
      expect(levels, [0, 0, 0]);
    });

    test('start réapplique les réglages à chaque nouvel identifiant', () async {
      SharedPreferences.setMockInitialValues({
        EqualizerService.settingsKey: jsonEncode(
          const EqualizerSettings(
            enabled: true,
            bandLevels: [10, 20, 30],
          ).toJson(),
        ),
      });
      final ids = StreamController<int?>();
      final attached = EqualizerService.forTesting(
        channel: channel,
        sessionIdStream: ids.stream,
      );
      await attached.start();
      await attached.start();
      ids
        ..add(null)
        ..add(7)
        ..add(7)
        ..add(8);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final inits = calls.where((c) => c.method == 'init').toList();
      expect(inits.map((c) => (c.arguments as Map)['sessionId']), [7, 8]);
      expect(attached.isAttached, isTrue);
      expect(levels, [10, 20, 30]);
      expect(calls.any((c) => c.method == 'setEnabled'), isTrue);
      expect(attached.settings.bandLevels, [10, 20, 30]);

      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.detached,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(attached.isAttached, isTrue);
      expect(calls.any((c) => c.method == 'release'), isFalse);

      await attached.release();
      expect(attached.isAttached, isFalse);
      expect(calls.last.method, 'release');
      await ids.close();
    });

    test('start sans effet hors Android', () async {
      final other = EqualizerService.forTesting(
        channel: channel,
        sessionIdStream: Stream<int?>.value(1),
        isAndroid: false,
      );
      await other.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(calls, isEmpty);
    });
  });
}
