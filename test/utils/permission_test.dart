import 'dart:io';

import 'package:audio_player/utils/permission.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('storagePermissionFor', () {
    test('API 33 et plus : Permission.audio', () {
      expect(storagePermissionFor(33), Permission.audio);
      expect(storagePermissionFor(34), Permission.audio);
      expect(storagePermissionFor(36), Permission.audio);
    });

    test('API 32 et moins : Permission.storage', () {
      expect(storagePermissionFor(32), Permission.storage);
      expect(storagePermissionFor(29), Permission.storage);
      expect(storagePermissionFor(21), Permission.storage);
    });
  });

  group('outcomeFromStatus', () {
    test('accordée ou limitée : granted', () {
      expect(
        outcomeFromStatus(PermissionStatus.granted),
        StoragePermissionOutcome.granted,
      );
      expect(
        outcomeFromStatus(PermissionStatus.limited),
        StoragePermissionOutcome.granted,
      );
    });

    test('refus définitif : permanentlyDenied', () {
      expect(
        outcomeFromStatus(PermissionStatus.permanentlyDenied),
        StoragePermissionOutcome.permanentlyDenied,
      );
    });

    test('refusée, restreinte, provisoire : denied', () {
      for (final status in [
        PermissionStatus.denied,
        PermissionStatus.restricted,
        PermissionStatus.provisional,
      ]) {
        expect(outcomeFromStatus(status), StoragePermissionOutcome.denied);
      }
    });

    test('tous les statuts sont couverts : un nouveau statut fait échouer', () {
      const expected = {
        PermissionStatus.granted: StoragePermissionOutcome.granted,
        PermissionStatus.limited: StoragePermissionOutcome.granted,
        PermissionStatus.permanentlyDenied:
            StoragePermissionOutcome.permanentlyDenied,
        PermissionStatus.denied: StoragePermissionOutcome.denied,
        PermissionStatus.restricted: StoragePermissionOutcome.denied,
        PermissionStatus.provisional: StoragePermissionOutcome.denied,
      };

      expect(expected.keys.toSet(), PermissionStatus.values.toSet());
      for (final entry in expected.entries) {
        expect(
          outcomeFromStatus(entry.key),
          entry.value,
          reason: '${entry.key}',
        );
      }
    });
  });

  group('requestAudioPermission (Android simulé)', () {
    Future<StoragePermissionOutcome> run({
      required int sdk,
      required List<Permission> asked,
      PermissionStatus status = PermissionStatus.granted,
    }) => requestAudioPermission(
      isAndroid: true,
      sdkInt: () async => sdk,
      request: (permission) async {
        asked.add(permission);
        return status;
      },
    );

    test('SDK 32 : demande Permission.storage', () async {
      final asked = <Permission>[];

      expect(
        await run(sdk: 32, asked: asked),
        StoragePermissionOutcome.granted,
      );
      expect(asked, [Permission.storage]);
    });

    test('SDK 33 : demande Permission.audio', () async {
      final asked = <Permission>[];

      await run(sdk: 33, asked: asked);

      expect(asked, [Permission.audio]);
    });

    test('statut refusé ou définitif : issue correspondante', () async {
      expect(
        await run(sdk: 34, asked: [], status: PermissionStatus.denied),
        StoragePermissionOutcome.denied,
      );
      expect(
        await run(
          sdk: 34,
          asked: [],
          status: PermissionStatus.permanentlyDenied,
        ),
        StoragePermissionOutcome.permanentlyDenied,
      );
    });

    test('hors Android : accordée sans rien demander', () async {
      final asked = <Permission>[];

      final outcome = await requestAudioPermission(
        isAndroid: false,
        sdkInt: () async => fail('SDK non lu hors Android'),
        request: (permission) async {
          asked.add(permission);
          return PermissionStatus.denied;
        },
      );

      expect(outcome, StoragePermissionOutcome.granted);
      expect(asked, isEmpty);
    });
  });

  group('requestNotificationPermissionOnce (Android simulé)', () {
    late List<Permission> asked;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      asked = [];
    });

    Future<void> run({
      int sdk = 34,
      Future<PermissionStatus> Function(Permission)? request,
    }) => requestNotificationPermissionOnce(
      isAndroid: true,
      sdkInt: () async => sdk,
      request:
          request ??
          (permission) async {
            asked.add(permission);
            return PermissionStatus.granted;
          },
    );

    Future<bool?> askedKey() async => (await SharedPreferences.getInstance())
        .getBool(notificationPermissionAskedKey);

    test('SDK 32 : aucune demande, rien persisté', () async {
      await run(sdk: 32);

      expect(asked, isEmpty);
      expect(await askedKey(), isNull);
    });

    test('1re demande : Permission.notification, clé posée', () async {
      await run();

      expect(asked, [Permission.notification]);
      expect(await askedKey(), isTrue);
    });

    test('2e appel : aucune nouvelle demande', () async {
      await run();
      await run();

      expect(asked, hasLength(1));
    });

    test(
      'request qui lève : pas d exception, clé posée, pas de redemande',
      () async {
        var calls = 0;
        Future<PermissionStatus> failing(Permission _) {
          calls++;
          throw StateError('plateforme indisponible');
        }

        await run(request: failing);
        await run(request: failing);

        expect(calls, 1);
        expect(await askedKey(), isTrue);
      },
    );

    test('hors Android : aucune demande, rien persisté', () async {
      await requestNotificationPermissionOnce(
        isAndroid: false,
        sdkInt: () async => 34,
        request: (permission) async {
          asked.add(permission);
          return PermissionStatus.granted;
        },
      );

      expect(asked, isEmpty);
      expect(await askedKey(), isNull);
    });
  });

  group(
    'hors Android (hôte de test)',
    () {
      setUp(() => SharedPreferences.setMockInitialValues({}));

      test('requestAudioPermission : accordée sans rien demander', () async {
        expect(
          await requestAudioPermission(),
          StoragePermissionOutcome.granted,
        );
      });

      test(
        'requestNotificationPermissionOnce : sans effet, rien persisté',
        () async {
          await requestNotificationPermissionOnce();
          await requestNotificationPermissionOnce();

          final prefs = await SharedPreferences.getInstance();
          expect(prefs.containsKey(notificationPermissionAskedKey), isFalse);
        },
      );

      test('clé de persistance : contrat stable', () {
        expect(notificationPermissionAskedKey, 'notification_permission_asked');
      });
    },
    skip: Platform.isAndroid
        ? 'hôte Android : le garde-fou ne s applique pas'
        : false,
  );
}
