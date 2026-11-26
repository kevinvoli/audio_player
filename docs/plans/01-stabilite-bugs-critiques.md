# 01 — Stabilité et bugs critiques

## 1. Objectif
Supprimer les plantages et les pertes d'état visibles par l'utilisateur. L'app doit toujours démarrer, garder sa minuterie et sa boucle A-B en changeant d'onglet, restaurer la bonne piste et la bonne position, et réagir correctement en fin de file comme à la suppression d'un morceau.

## 2. Problèmes traités
- **Audit 1** : l'`AnimatedSwitcher` démonte la Home, ce qui annule la minuterie et efface la boucle A-B. `lib/widget/nav_bar_widget.dart:32-36`, `lib/widget/sleep_timer_widget.dart:41-43`, `lib/widget/progress_bar_widget.dart:33-35`.
- **Audit 2** : plantage avant `runApp`. `lib/main.dart:15`, `lib/services/audio_service.dart:110,120`, `lib/services/persistence_service.dart:18`.
- **Audit 3** : index restauré écrasé par 0, ou décalé quand des fichiers manquent. `audio_service.dart:85-90,120-124`.
- **Audit 4** : la suppression d'un morceau fait jouer le mauvais titre et remet la position à 0. `lib/pages/play_list_page.dart:122-149`.
- **Audit 5** : l'état `completed` n'est pas géré. `audio_service.dart:46-52`, `lib/widget/payer_controls.dart:36-44`.
- **Audit 6** : la valeur du Slider dépasse son maximum, et un seek part à chaque pixel. `progress_bar_widget.dart:65-69`.
- **Audit 7** : la boucle A-B n'est pas remise à zéro au changement de piste. `progress_bar_widget.dart:23-29`.
- **Audit 13** : l'import échoue silencieusement, et `musics.clear()` est appelé trop tôt. `lib/services/file_service.dart:29-34,61`. Spinner bloqué : `play_list_page.dart:89-93`.
- **Audit 17** : la position n'est pas sauvegardée pendant la lecture. `audio_service.dart:92-97`.
- **Audit 21** : `Dismissible` encore dans l'arbre après suppression. `lib/pages/playlist_detail_page.dart:44-47,117`.
- **Audit 37** :
  - favoris non protégés : `lib/services/favorites_service.dart:21-29` ;
  - marqueurs A-B mal placés : `progress_bar_widget.dart:121` ;
  - parseur LRC trop strict : `lib/utils/lrc_parser.dart:8` ;
  - le glissement sur la jaquette contourne le service : `lib/pages/home_page.dart:331-333`.
  - Le scan récursif est déplacé vers 08.

## 3. Étapes
1. **Conserver l'état des onglets.** Dans `nav_bar_widget.dart:32-36`, remplacer `AnimatedSwitcher` par `IndexedStack(index: currentPageIndex, children: _pages)`. Passer un booléen `isActive` à `HomePage` pour arrêter la rotation de la jaquette hors écran (ou envelopper chaque page dans `TickerMode(enabled: index == currentPageIndex)`). Ce point est provisoire : dans 06, le lecteur devient une route et la Home disparaît des onglets. L'`IndexedStack` reste, `isActive` devient inutile.
2. **Centraliser la minuterie.** Créer `lib/services/sleep_timer_controller.dart` :
   - `class SleepTimerController` exposant `ValueNotifier<DateTime?> deadline` ;
   - méthodes `start(Duration)` et `cancel()` ;
   - un `Timer` unique qui appelle `pause()`.
   L'instance est portée par `AudioService` (`sleepTimer`). `SleepTimerWidget` devient un `ValueListenableBuilder` ; il ne garde qu'un `Timer.periodic` local pour rafraîchir l'affichage du temps restant.
3. **Centraliser la boucle A-B.** Créer `lib/services/ab_loop_controller.dart` :
   - `class AbLoop { Duration start; Duration? end; }` ;
   - `ValueNotifier<AbLoop?> loop` ;
   - méthodes `setStart(Duration)`, `setEnd(Duration)`, `clear()`.
   Le contrôleur écoute `positionStream` et fait un seek vers `start` quand `position >= end`, avec un verrou `_seeking` pour éviter les seeks en rafale. Il appelle `clear()` sur chaque nouvel index de `currentIndexStream`. `ProgressBar` (`progress_bar_widget.dart:23-29`) ne fait plus que lire `loop` et appeler ces méthodes.
4. **Corriger le Slider** (`progress_bar_widget.dart:62-70`) :
   - travailler en millisecondes ;
   - poser `max = max(duration.inMilliseconds, 1)` et borner la valeur par `clamp(0, max)` ;
   - poser `onChanged: null` quand la durée vaut 0 ;
   - garder une valeur locale `_dragValue` pendant le geste, et ne faire le seek que dans `onChangeEnd`.
   Placer les marqueurs A-B (`:119-124`) avec un `LayoutBuilder` : `constraints.maxWidth - 2 * overlayRadius`.
5. **Démarrage robuste** (`main.dart:14-16`, `audio_service.dart:82-126`) :
   - découper `initialize()` en `initSession()` (attendu avant `runApp`) et `restoreSession()` (lancé après `runApp`, sans attendre) ;
   - exposer `ValueNotifier<bool> isRestoring` ;
   - try/catch autour de chaque `readMetadata`, et autour de `setAudioSources` (`PlayerException`) : en cas d'échec, vider la session persistée ;
   - dans `PersistenceService.loadPlaylist` (`persistence_service.dart:15-19`), faire un try/catch sur `jsonDecode` et renvoyer `[]`.
6. **Restaurer la bonne piste** :
   - ajouter `PersistenceService.saveCurrentPath(String)` et `loadCurrentPath()` ;
   - à la restauration, chercher l'index du chemin dans la liste filtrée (repli : index borné) ;
   - appeler `player.setAudioSources(sources, initialIndex:, initialPosition:)` au lieu de `setAudioSources` suivi de `seek` ;
   - brancher les écouteurs `currentIndexStream` et `positionStream` **après** la restauration.
7. **Sauvegarder la position pendant la lecture** (`audio_service.dart:92-97`) : remplacer le délai réarmé à chaque événement par un `Timer.periodic(5 s)` qui sauvegarde quand `player.playing`. Ajouter un `AppLifecycleListener(onPause:, onDetach:)` qui sauvegarde immédiatement.
8. **Gérer la fin de file** :
   - `AudioService.togglePlayPause()` (`audio_service.dart:46`) : si `processingState == completed`, faire `seek(Duration.zero, index: player.effectiveIndices.first)` puis `play()` ;
   - `PlayerControls` (`payer_controls.dart:36-44`) : afficher `Icons.replay` à l'état `completed`.
9. **Supprimer un morceau sans relancer la lecture.** Créer `AudioService.removeAt(int index)` :
   - appeler `player.removeAudioSourceAt(index)`, puis `musics.removeAt(index)` ;
   - persister les chemins et la piste courante ;
   - si la file devient vide : `stop()` puis `PersistenceService.clear()`.
   Créer aussi `AudioService.insertAt(int index, Song song)` pour l'annulation. Dans `play_list_page.dart:122-149`, appeler `removeAt`, afficher un SnackBar avec l'action « Annuler », et vérifier `mounted` avant `setState`.
10. **Rendre l'import fiable** (`file_service.dart:21-61`) :
    - construire la liste dans une variable locale, avec un try/catch par fichier ;
    - ne remplacer la file que si au moins un morceau est lu ;
    - renvoyer `ImportResult { int loaded; int skipped; }` ;
    - dans `play_list_page.dart`, afficher un SnackBar « N morceaux chargés, M ignorés », ou « Aucun fichier audio dans ce dossier » ;
    - mettre `_loadSongs` (`:89-93`) dans un `try/finally` pour que `_isLoading` repasse toujours à false.
11. **Corriger le `Dismissible` de playlist** (`playlist_detail_page.dart:44-47`) : retirer le morceau de `_songs` dans un `setState` synchrone, puis appeler le DAO, sans recharger toutes les métadonnées.
12. **Petits correctifs** :
    - `FavoritesService` : cache `Set<String>` chargé une fois, mise à jour optimiste, écritures enchaînées sur un même `Future` ;
    - `home_page.dart:331-333` : appeler `audioService.seekToNext()` et `seekToPrevious()` ;
    - `LrcParser.parse` (`lrc_parser.dart:8`) : accepter plusieurs horodatages par ligne, `[mm:ss]` sans centièmes et des minutes à plus de 2 chiffres.

## 4. Critères de validation
- Fichier corrompu dans la session sauvegardée : l'app démarre et affiche la Home. Le morceau est ignoré.
- Minuterie de 15 min lancée, changement d'onglet puis retour : le compte à rebours continue et la pause arrive à l'heure.
- Points A et B posés, changement d'onglet : la boucle est toujours active. Changement de piste : la boucle est effacée.
- Piste 5 à 1:30, app tuée pendant la lecture puis relancée : reprise sur la piste 5 vers 1:25-1:30. Même test après suppression d'un fichier situé avant la piste 5.
- Supprimer un morceau placé avant la piste en cours : la lecture continue sans coupure, sur le même titre. « Annuler » le remet à sa place.
- Fin de file en `LoopMode.off` : l'icône « rejouer » s'affiche et un appui relance depuis le premier morceau.
- Glisser le curseur : un seul seek. Aucune assertion du Slider au changement de piste (mode debug).
- Dossier avec un fichier corrompu : import réussi avec le message « 1 ignoré ». Dossier vide : message explicite.
- `flutter analyze` sans erreur.

## 5. Risques et points d'attention
- `IndexedStack` garde les 4 pages montées : abonnements et animations tournent en permanence. D'où `TickerMode` ou `isActive` à l'étape 1.
- `removeAudioSourceAt` sur la piste en cours : vérifier le comportement de just_audio 0.10 (passage au suivant, état `playing`) et en mode aléatoire.
- `initialIndex` de `setAudioSources` se rapporte à l'ordre de la liste, pas à l'ordre aléatoire.
- Lancer la restauration après `runApp` fait apparaître un état « vide » transitoire : utiliser `isRestoring` pour afficher un loader plutôt que l'état vide.
- 03 déplacera une partie de ce code dans `loadQueue` et `SongLoader`. Écrire ces correctifs dans `AudioService` pour faciliter cette fusion.

## 6. Taille et dépendances
- **Taille : L** (12 étapes, 9 fichiers).
- **Dépend de** : 07-A conseillé (SDK stable).
- **Bloque** : 03, 05, 06 et 08 (minuterie).
