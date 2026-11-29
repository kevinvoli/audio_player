# 02 — Lecture en arrière-plan, permissions et release Android

## 1. Objectif
La musique doit continuer écran éteint et app en arrière-plan, sur Android comme sur iOS, avec une notification et des contrôles sur l'écran de verrouillage. Les permissions doivent être conformes au Play Store et l'app prête à être signée pour la distribution.

## 2. Problèmes traités
- **Plan 1.6, non fait, et audit 8** :
  - `just_audio_background` absent de `pubspec.yaml` ;
  - aucun `JustAudioBackground.init` dans `lib/main.dart` ;
  - `AudioSource.uri` sans `MediaItem` dans `lib/services/file_service.dart:53-55`, `lib/services/audio_service.dart:116-118`, `lib/pages/play_list_page.dart:136-138`, `lib/pages/playlists_page.dart:89` et `lib/pages/playlist_detail_page.dart:56` ;
  - `android/app/src/main/AndroidManifest.xml:4-6` sans service de premier plan ;
  - `ios/Runner/Info.plist` sans `UIBackgroundModes`.
- **Audit 9** :
  - `MANAGE_EXTERNAL_STORAGE` (motif de refus sur le Play Store) et `READ_MEDIA_AUDIO` absent : `lib/utils/permission.dart:5-16`, `AndroidManifest.xml:4-6` ;
  - `WRITE_EXTERNAL_STORAGE` et `requestLegacyExternalStorage` (`AndroidManifest.xml:11`) inutiles ;
  - `openAppSettings()` ouvert sans explication.
- **Audit 41** :
  - release signée avec la clé debug et `applicationId` `com.example.audio_player` : `android/app/build.gradle.kts:24` ;
  - libellé `audio_player` : `AndroidManifest.xml:8` ;
  - Impeller désactivé sans justification : `AndroidManifest.xml`, meta-data `EnableImpeller`.

## 3. Étapes
1. **Dépendance.** Ajouter `just_audio_background` à `pubspec.yaml`. Prendre la dernière version compatible avec just_audio 0.10, à vérifier sur pub.dev au moment de l'implémentation.
2. **Initialisation** (`lib/main.dart`) : appeler `JustAudioBackground.init(androidNotificationChannelId:, androidNotificationChannelName: 'Lecture audio', androidNotificationOngoing: true)` **avant** le premier appel à `AudioService()`. Le singleton crée son `AudioPlayer` dès l'initialisation de ses champs (`audio_service.dart:14`).
3. **MediaItem.** Enrichir la fonction unique `AudioSource toAudioSource(Song song)` créée dans 03 avec `tag: MediaItem(id: song.path, title:, artist:, album:, artUri:)`.
   - Pour `artUri`, créer `lib/services/artwork_cache.dart` avec `Future<Uri?> artworkFileUri(Song song)`. Elle écrit la pochette dans le dossier cache (`path_provider`, `getTemporaryDirectory()`) sous un nom haché du chemin, puis renvoie `Uri.file`.
   - Ce cache est partagé avec 05.
   - Si 03 n'est pas encore fait : modifier les 5 sites listés plus haut.
4. **Android natif** :
   - `MainActivity.kt` : hériter de `com.ryanheise.audioservice.AudioServiceActivity` au lieu de `FlutterActivity`, en gardant `configureFlutterEngine` et l'enregistrement d'`EqualizerPlugin` ;
   - `AndroidManifest.xml` : ajouter `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK` et `POST_NOTIFICATIONS` ;
   - déclarer le service `com.ryanheise.audioservice.AudioService` (`foregroundServiceType="mediaPlayback"`, `exported="true"`, intent-filter `android.media.browse.MediaBrowserService`) et le receiver `com.ryanheise.audioservice.MediaButtonReceiver` (intent-filter `MEDIA_BUTTON`) ;
   - attention : le nom de service proposé dans le plan 1.6 (`com.ryanheise.just_audio.AudioService`) est incorrect.
5. **iOS** : ajouter `UIBackgroundModes` avec la valeur `audio` dans `ios/Runner/Info.plist`.
6. **Permissions (Dart).** Réécrire `lib/utils/permission.dart` sans `BuildContext` :
   - `enum StoragePermissionOutcome { granted, denied, permanentlyDenied }` ;
   - `Future<StoragePermissionOutcome> requestAudioPermission()` : `Permission.audio` à partir de l'API 33, `Permission.storage` en dessous ;
   - déterminer la version d'API avec `device_info_plus`, sauf si permission_handler 13 gère seul le cas (à vérifier) ;
   - demander `Permission.notification` à part (Android 13+), au premier lancement de lecture.
7. **Permissions (manifeste)** :
   - ajouter `READ_MEDIA_AUDIO`, et `READ_EXTERNAL_STORAGE` avec `android:maxSdkVersion="32"` ;
   - retirer `WRITE_EXTERNAL_STORAGE` et `MANAGE_EXTERNAL_STORAGE` ;
   - conserver `android:requestLegacyExternalStorage="true"` sur `<application>` : nécessaire sur Android 10 (API 29) pour l'accès par chemin aux fichiers du stockage partagé, ignoré à partir d'Android 11 et sans incidence sur la validation du Play Store.
8. **Permissions (UI).** Dans `play_list_page.dart`, avant l'import :
   - si refusée : `AlertDialog` expliquant pourquoi l'accès aux fichiers audio est nécessaire ;
   - si `permanentlyDenied` : bouton « Ouvrir les réglages » qui appelle `openAppSettings()` ;
   - ne plus ouvrir les réglages automatiquement.
9. **Préparation de la release** (`android/app/build.gradle.kts`) :
   - `applicationId` définitif, choisi par l'équipe ;
   - `signingConfigs.release` lu depuis un `key.properties` non versionné (l'ajouter au `.gitignore`) ;
   - `android:label="v-lecteur"` ;
   - retirer la meta-data `EnableImpeller=false` après un test de rendu, ou documenter pourquoi on la garde.

## 4. Critères de validation
- Lecture lancée, app en arrière-plan puis écran verrouillé : la lecture continue au moins 30 min.
- Notification avec titre, artiste et pochette ; lecture, pause, suivant et précédent y fonctionnent ; idem sur l'écran de verrouillage et avec un casque Bluetooth.
- iOS : lecture continue en arrière-plan et contrôles du centre de contrôle opérationnels.
- Android 10, 12, 13 et 14 en installation neuve : la bonne permission est demandée. Un refus définitif affiche le dialogue et le bouton des réglages.
- Le manifeste fusionné (`build/app/intermediates/merged_manifests`) ne contient plus `MANAGE_EXTERNAL_STORAGE`.
- L'égaliseur fonctionne toujours (vérifier `androidAudioSessionId` avec just_audio_background).
- `flutter build appbundle --release` réussit avec la clé de release.

## 5. Risques et points d'attention
- **Fichiers `.lrc` sur Android 13+** : `READ_MEDIA_AUDIO` ne donne accès qu'aux fichiers audio, pas aux `.lrc`. Les paroles peuvent devenir illisibles. Il faudra peut-être passer par le Storage Access Framework (`file_picker` avec sélection de fichiers), à tester tôt.
- **Lecture de dossier** : `Directory.list` sur un chemin renvoyé par `getDirectoryPath` peut être limité par le stockage restreint selon les constructeurs. À tester sur plusieurs appareils.
- **Une seule instance** : just_audio_background n'accepte qu'un seul `AudioPlayer`. Le singleton est donc obligatoire, aucun autre `AudioPlayer` ne doit être créé.
- **Égaliseur** : le passage à `AudioServiceActivity` touche l'enregistrement d'`EqualizerPlugin`, à retester.
- **Conflit de nom** : la classe Dart `AudioService` porte le même nom que le package `audio_service`, dépendance transitive de just_audio_background. Il n'y a pas de conflit tant qu'on ne l'importe pas, mais le renommage est prévu dans 03.
- **Identifiant d'application** : changer l'`applicationId` désinstalle de fait l'ancienne app, et les données locales sont perdues. À faire avant toute distribution.

## 6. Taille et dépendances
- **Taille : L.**
- **Dépend de** : 07-A (permission_handler à jour) et 03 (`toAudioSource`), conseillés.
- **Indépendant** : les étapes 6 à 8 (permissions) peuvent se faire à tout moment.
- **Bloque** : 05, pour le cache de jaquettes partagé.

## 7. Solution retenue pour les .lrc

### Constat
- `READ_MEDIA_AUDIO` (API 33+) et `READ_EXTERNAL_STORAGE` (API ≤ 32) ne donnent accès qu'aux fichiers médias. Depuis Android 11 (stockage cloisonné, `targetSdk` 36 ici ; `requestLegacyExternalStorage`, conservé pour Android 10, n'y a plus d'effet), un fichier non média d'une autre application, comme un `.lrc` voisin du morceau, n'est lisible par chemin (`dart:io`) qu'avec `MANAGE_EXTERNAL_STORAGE`, refusée par le Play Store pour cet usage.
- `file_picker` 11.0.3 (`getDirectoryPath`) lance `ACTION_OPEN_DOCUMENT_TREE`, mais ne renvoie qu'une chaîne de chemin reconstruite depuis l'URI d'arbre (`FileUtils.kt`, `getFullPathFromTreeUri`) : il ne prend pas de permission d'URI persistante et la lecture se fait ensuite par chemin avec `Directory.list` / `File`. Le grant SAF n'est pas exploitable par `dart:io`.

### Solution
`SongLoader` (`lib/services/song_loader.dart`) lit les paroles dans cet ordre :
1. le `.lrc` voisin du fichier audio, si le chemin est lisible (Android ≤ 10, iOS, ou fichier accessible malgré tout) ;
2. sinon, les **paroles intégrées** au fichier audio (champ `lyrics` d'`audio_metadata_reader` : USLT en ID3v2, `©lyr` en MP4, `LYRICS` en Vorbis/APE), parsées avec `LrcParser` si elles sont au format LRC (lignes horodatées `[mm:ss.xx]`).

Les paroles intégrées sans horodatage sont ignorées : aucun affichage non synchronisé dans ce plan. L'échec de lecture du `.lrc` (absent, `PathAccessException`, contenu vide) est silencieux. Aucune permission supplémentaire n'est ajoutée, et `MANAGE_EXTERNAL_STORAGE` reste exclue.

### Limites
- Hypothèse à confirmer sur téléphone (Android 11, 13, 14, dossier choisi via `file_picker`) : le `.lrc` voisin n'est plus lisible par chemin dès Android 11, y compris pour un dossier choisi avec `file_picker`. Si le test montre qu'il l'est, l'étape 1 suffit sur cet appareil ; sinon seule l'étape 2 s'applique.
- Les utilisateurs dont les paroles sont dans des `.lrc` séparés les perdent sur Android 11+ tant qu'elles ne sont pas intégrées aux fichiers (outil de tag : MP3Tag, Kid3, etc.).
- Seules les paroles intégrées déjà au format LRC sont exploitées ; une lecture non synchronisée des paroles brutes est laissée à un plan ultérieur.
- `audio_metadata_reader` 1.8.1 ne lit ni les paroles synchronisées `SYLT` ni le champ `UNSYNCEDLYRICS` : seuls les champs listés plus haut sont exploitables.
- Alternative future sans permission sensible : `FilePicker.pickFiles(allowMultiple: true, type: FileType.any)`, filtrage des `.lrc` en Dart, association au morceau par nom de base, puis copie dans le dossier de l'application pour une lecture ultérieure sans nouveau choix.
- Solution complète : Storage Access Framework (URI d'arbre persistante et `DocumentFile`), ce qui demande un canal natif dédié et sort du périmètre de ce plan.
