import 'package:audio_player/utils/permission.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Explique pourquoi l'accès aux fichiers audio est nécessaire après un refus.
/// Le bouton des réglages n'apparaît que si le système ne redemandera plus.
Future<void> showStoragePermissionDialog(
  BuildContext context,
  StoragePermissionOutcome outcome,
) {
  final permanent = outcome == StoragePermissionOutcome.permanentlyDenied;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Accès aux fichiers audio'),
      content: Text(
        permanent
            ? "L'accès aux fichiers audio est nécessaire pour lire votre "
                  'musique. Il a été refusé définitivement : activez-le dans '
                  "les réglages de l'application."
            : "L'accès aux fichiers audio est nécessaire pour charger et "
                  'lire la musique de votre appareil. Sans lui, aucun dossier '
                  'ne peut être importé.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Fermer'),
        ),
        if (permanent)
          FilledButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await openAppSettings();
            },
            child: const Text('Ouvrir les réglages'),
          ),
      ],
    ),
  );
}
