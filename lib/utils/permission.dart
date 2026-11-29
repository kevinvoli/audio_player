import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum StoragePermissionOutcome { granted, denied, permanentlyDenied }

/// API 33 (Android 13) : `READ_MEDIA_AUDIO` et `POST_NOTIFICATIONS` apparaissent.
/// En dessous, permission_handler ne mappe `Permission.audio` sur aucune
/// permission système (statut toujours refusé) et `Permission.storage` est le
/// seul choix.
const _tiramisuSdk = 33;

Permission storagePermissionFor(int androidSdkInt) =>
    androidSdkInt >= _tiramisuSdk ? Permission.audio : Permission.storage;

StoragePermissionOutcome outcomeFromStatus(PermissionStatus status) {
  if (status.isGranted || status.isLimited) {
    return StoragePermissionOutcome.granted;
  }
  if (status.isPermanentlyDenied) {
    return StoragePermissionOutcome.permanentlyDenied;
  }
  return StoragePermissionOutcome.denied;
}

int? _cachedSdkInt;

Future<int> _defaultSdkInt() async =>
    _cachedSdkInt ??= (await DeviceInfoPlugin().androidInfo).version.sdkInt;

Future<PermissionStatus> _defaultRequest(Permission permission) =>
    permission.request();

/// Demande l'accès aux fichiers audio. Sur les autres plateformes que Android,
/// le sélecteur de dossier du système suffit : aucune permission à demander.
///
/// [isAndroid], [sdkInt] et [request] sont injectables pour les tests ; par
/// défaut : la plateforme courante, `device_info_plus` (mis en cache) et
/// `Permission.request` (qui renvoie « accordée » sans afficher de
/// dialogue si la permission l'est déjà).
Future<StoragePermissionOutcome> requestAudioPermission({
  bool? isAndroid,
  Future<int> Function()? sdkInt,
  Future<PermissionStatus> Function(Permission permission)? request,
}) async {
  if (!(isAndroid ?? Platform.isAndroid)) {
    return StoragePermissionOutcome.granted;
  }
  final permission = storagePermissionFor(await (sdkInt ?? _defaultSdkInt)());
  return outcomeFromStatus(await (request ?? _defaultRequest)(permission));
}

const notificationPermissionAskedKey = 'notification_permission_asked';

/// Demande `POST_NOTIFICATIONS` (Android 13+) une seule fois, au premier
/// lancement de lecture. Un refus n'empêche ni la lecture ni la notification de
/// la media session, exemptée de `POST_NOTIFICATIONS`.
///
/// La clé est posée avant la demande : jamais de redemande, même si
/// `request()` lève (l'erreur est journalisée, pas relancée). Mêmes paramètres
/// injectables que [requestAudioPermission].
Future<void> requestNotificationPermissionOnce({
  bool? isAndroid,
  Future<int> Function()? sdkInt,
  Future<PermissionStatus> Function(Permission permission)? request,
}) async {
  if (!(isAndroid ?? Platform.isAndroid)) return;
  if (await (sdkInt ?? _defaultSdkInt)() < _tiramisuSdk) return;
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(notificationPermissionAskedKey) ?? false) return;
  await prefs.setBool(notificationPermissionAskedKey, true);
  try {
    await (request ?? _defaultRequest)(Permission.notification);
  } on Object catch (e) {
    debugPrint('Demande de notification impossible : $e');
  }
}
