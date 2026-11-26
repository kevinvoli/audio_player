# 03 — Architecture et gestion d'état

## 1. Objectif
Un seul point d'entrée pour piloter la lecture et une liste de lecture observable : les pages ne modifient plus `musics` et ne pilotent plus le player directement. Il faut aussi supprimer les 5 copies du chargement de file, factoriser les widgets dupliqués et alléger les pages trop longues.

## 2. Problèmes traités
- **Audit 10** : chargement de la file dupliqué 5 fois, avec des copies qui divergent. `lib/services/audio_service.dart:115-125`, `lib/services/file_service.dart:31-60`, `lib/pages/play_list_page.dart:136-147`, `lib/pages/playlists_page.dart:85-91`, `lib/pages/playlist_detail_page.dart:52-59`.
- **Audit 11** : état modifiable et non observable (`musics` modifié depuis 4 fichiers). Mini-player non rafraîchi : `lib/widget/nav_bar_widget.dart:28`.
- **Audit 18** : méthodes `void async`. `audio_service.dart:46,61,71`. Branche `seek(index: 0)` fausse : `:67`.
- **Audit 19** : la lecture d'une playlist n'est pas persistée. `playlists_page.dart:85-91`, `playlist_detail_page.dart:52-59`.
- **Audit 22** : le tri ne change que l'affichage. `play_list_page.dart:110-117`.
- **Audit 30** : duplications.
  - Jaquette : `home_page.dart:248`, `play_list_page.dart:151`, `playlist_detail_page.dart:62`, `mini_player_widget.dart:10`.
  - Ligne de morceau : `play_list_page.dart:325-386`, `playlist_detail_page.dart:118-137`.
  - Boutons de lecture : `payer_controls.dart`, `mini_player_widget.dart:113-140`.
  - États vides : 4 copies.
  - Formatage des durées : `progress_bar_widget.dart:126`, `sleep_timer_widget.dart:81`, `utils/formatters.dart`.
- **Audit 31** : pages trop chargées (`home_page.dart` 388 lignes, `play_list_page.dart` 393 lignes) ; `FileService.pickMultipleFiles` reçoit un `BuildContext`.
- **Audit 39** : code mort et nommage (`audio_service.dart:20-30,58,128-130`, `nav_bar_widget.dart:44`, `payer_controls.dart`, import circulaire `main.dart` ↔ `nav_bar_widget.dart`).
- **Plan 3.1** : `lib/services/playlist_service.dart` absent.
- **Plan 3.3** : paroles non rechargées à la restauration (`audio_service.dart:111`).

## 3. Étapes
1. **Choix de la gestion d'état** : garder le singleton et passer par des `ValueNotifier`, sans ajouter de package. Provider ou Riverpod seraient une abstraction prématurée pour cette taille d'app.
2. **Rendre la file observable.** Dans `audio_service.dart` :
   - remplacer `List<Song> musics` par `ValueNotifier<List<Song>> queue`, alimenté par des listes non modifiables ;
   - garder le getter `Song? currentSong` ;
   - supprimer `setMusics`, `addSongs` et `setCurrentIndex`.
   Le player reste lisible pour les streams, mais toute action passe par une méthode du service.
3. **Méthode unique de chargement** : `Future<void> loadQueue(List<Song> songs, {int initialIndex = 0, Duration initialPosition = Duration.zero, bool autoplay = false})`.
   - Elle construit les sources via `AudioSource toAudioSource(Song)`, à placer dans `lib/services/audio_source_factory.dart` (02 y ajoutera le `MediaItem`).
   - Elle appelle `setAudioSources(..., initialIndex:, initialPosition:)`, met à jour `queue` et persiste **toujours** la session (ce qui règle l'audit 19).
   - Elle remplace les 5 sites dupliqués. La restauration de 01 l'appelle aussi.
4. **Chargement des morceaux.** Créer `lib/services/song_loader.dart` :
   - `static Future<List<Song>> fromPaths(List<String> paths)` : ignore les fichiers absents ou illisibles et charge le `.lrc` voisin ;
   - `static Future<ImportResult> fromDirectory(String dirPath)`.
   `FileService` (`file_service.dart:33-49`), `_restoreSession` (`audio_service.dart:106-112`), `playlists_page.dart:76-82` et `playlist_detail_page.dart:34-40` l'utilisent. Les paroles sont donc restaurées partout.
5. **`FileService` sans UI** : il ne garde que `Future<String?> pickDirectory()`. La page enchaîne permission (02), `pickDirectory`, `SongLoader.fromDirectory`, puis `audioService.loadQueue` et le SnackBar.
6. **Créer `lib/services/playlist_service.dart`** (plan 3.1) :
   - `Future<List<Playlist>> getAll()`, `create(String name)`, `rename(int id, String name)`, `delete(int id)` ;
   - `addSong(int playlistId, Song song)`, `removeSong(int playlistId, String path)` ;
   - `Future<void> play(Playlist p, {int startIndex = 0})`, qui passe par `SongLoader.fromPaths` puis `loadQueue`.
   Les pages `playlists_page.dart`, `playlist_detail_page.dart` et `play_list_page.dart:47-87` n'appellent plus `PlaylistDao` directement.
7. **Signatures asynchrones** :
   - `togglePlayPause`, `seekToPrevious` et `seekToIndex` renvoient `Future<void>` ;
   - `seekToPrevious` : si la position dépasse 3 s, revenir au début de la piste, sinon passer au morceau précédent. Supprimer la branche `seek(index: 0)` (`:67`).
8. **Tri** (audit 22) : le tri reste une vue, mais un appui sur un morceau dans une vue triée ou filtrée appelle `loadQueue(listeAffichée, initialIndex: i)`. Suivant et précédent suivent alors l'ordre affiché. Indiquer ce choix dans le menu de tri.
9. **Widgets partagés**, dans `lib/widget/common/` :
   - `ArtworkThumbnail({Song? song, double size, double radius})` : jaquette, placeholder et `errorBuilder` ;
   - `SongTile({required Song song, bool isCurrent, bool isPlaying, VoidCallback? onTap, VoidCallback? onLongPress, Widget? trailing})` ;
   - `EmptyState({IconData icon, String title, String? subtitle, Widget? action})` ;
   - `PlayerIconButton({required IconData icon, required String tooltip, VoidCallback? onPressed, double size})` ;
   - `PlayerControls` paramétré par une taille et réutilisé dans le mini-player.
10. **Formatage des durées** : un seul `String formatDuration(Duration d)` dans `lib/utils/formatters.dart`, qui affiche les heures au-delà de 60 min. Supprimer les `_format` locaux (`progress_bar_widget.dart:126`, `sleep_timer_widget.dart:81`).
11. **Alléger les pages** :
    - `home_page.dart` : extraire `lib/widget/player/lyrics_view.dart` (`LyricsView`) et `lib/widget/player/dominant_color_controller.dart` (`DominantColorController`, `ValueNotifier<Color>`). La page sera transformée en `player_screen.dart` dans 06. Ne pas extraire `RotatingArtwork`, la rotation est retirée dans 06 ;
    - `play_list_page.dart` : extraire `SortMenuButton` et utiliser `SongTile`.
12. **Code mort et nommage** :
    - supprimer le commentaire « itile » et les lignes commentées (`audio_service.dart:20-30,58,128-130`), `Playlist.toMap` s'il n'est pas utilisé, et le ternaire sans effet `nav_bar_widget.dart:44` ;
    - renommer `payer_controls.dart` en `player_controls.dart`, et la classe `AudioService` en `PlayerService` (conflit avec le package `audio_service`) ;
    - déplacer `themeModeNotifier` et `toggleTheme` (`main.dart:6,49-54`) vers `lib/services/theme_controller.dart`, ce qui casse l'import circulaire.

## 4. Critères de validation
- `grep` : `setAudioSources` et `AudioSource.uri` n'apparaissent que dans `PlayerService` et `audio_source_factory.dart`. Aucune modification de `queue` hors du service.
- Le mini-player apparaît dès la fin de l'import d'un dossier, sans changer d'onglet.
- Lancer une playlist, tuer l'app, relancer : la playlist est restaurée.
- Paroles affichées après redémarrage et après lecture depuis une playlist.
- Vue triée par titre, appui sur un morceau : suivant joue le titre affiché en dessous.
- Piste de 65 min : affichée « 1:05:00 ».
- `home_page.dart` et `play_list_page.dart` font moins de 200 lignes chacun. `flutter analyze` sans erreur.

## 5. Risques et points d'attention
- Ce refactoring touche presque tous les fichiers : à découper en PR successives (service et `loadQueue`, puis `SongLoader` et `PlaylistService`, puis widgets partagés, puis renommages) et à valider à la main à chaque étape.
- Le renommage `AudioService` vers `PlayerService` génère un gros diff : le faire seul, dans un commit dédié.
- À faire **avant** 06 et 05, qui s'appuient sur `ArtworkThumbnail`, `SongTile` et `PlayerIconButton`.
- Rendre le service injectable (paramètre `AudioPlayer` optionnel) pour les tests de 07-B.

## 6. Taille et dépendances
- **Taille : L.**
- **Dépend de** : 01.
- **Bloque** : 02 (`toAudioSource`), 04, 05, 06, 07-B et 08.
