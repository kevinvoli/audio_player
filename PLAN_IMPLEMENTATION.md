# Plan d'Implémentation — v-lecteur (Audio Player Flutter)

> Basé sur le rapport d'analyse du 2026-06-05  
> Durée totale estimée : ~3 mois  
> Méthodologie : implémentation par phases, chaque phase est livrable indépendamment

---

## Conventions de lecture

| Symbole | Signification |
|---|---|
| 🔴 Bloquant | Doit être fait avant les tâches suivantes de la même phase |
| 🟡 Dépendant | Dépend d'une autre tâche listée |
| 🟢 Indépendant | Peut être fait dans n'importe quel ordre |
| ⚡ Rapide | Moins d'une demi-journée |
| 📦 Package requis | Nécessite l'ajout d'une dépendance `pubspec.yaml` |

---

## Phase 1 — Stabilisation (Semaines 1–2)

> Objectif : corriger les bugs existants, nettoyer le code mort, activer les fonctionnalités déjà présentes dans les dépendances mais non utilisées.

---

### 1.1 Nettoyage du code mort ⚡ 🟢

**Pourquoi :** Fichiers vides et fonctions dupliquées qui polluent la base de code.

**Tâches :**

- [ ] Supprimer `lib/widget/son_item.dart` (vide)
- [ ] Supprimer `lib/widget/tile_widget.dart` (vide)
- [ ] Supprimer `lib/model/music.dart` (vide)
- [ ] Supprimer `lib/utils/helper.dart` (`togglePlayerPause` est un doublon de `AudioService.togglePlayPause`)
- [ ] Vérifier qu'aucun fichier n'importe ces modules supprimés

**Fichiers modifiés :** suppression uniquement  
**Effort estimé :** 30 minutes

---

### 1.2 Correction du bug de démarrage (onglet Home) ⚡ 🟢

**Pourquoi :** L'app démarre sur l'onglet Playlist (index 1) alors qu'il devrait démarrer sur Home (index 0).

**Tâches :**

- [ ] Dans `lib/widget/nav_bar_widget.dart` ligne 13, changer `currentPageIndex = 1` en `currentPageIndex = 0`
- [ ] Tester le démarrage : l'écran Home doit s'afficher en premier

**Fichiers modifiés :** `lib/widget/nav_bar_widget.dart`  
**Effort estimé :** 5 minutes

---

### 1.3 Correction du crash potentiel dans la boucle A-B ⚡ 🟢

**Pourquoi :** `_calcLoopMarker` divise par `total.inMilliseconds` qui peut être 0 si la durée n'est pas encore chargée, causant un affichage `NaN` ou une exception.

**Tâches :**

- [ ] Dans `lib/widget/progress_bar_widget.dart`, méthode `_calcLoopMarker` (ligne 119), ajouter une garde :
  ```dart
  if (total.inMilliseconds == 0) return 0;
  ```
- [ ] Tester avec un morceau très court et au démarrage avant chargement

**Fichiers modifiés :** `lib/widget/progress_bar_widget.dart`  
**Effort estimé :** 15 minutes

---

### 1.4 États vides (Home et Playlist) 🟢

**Pourquoi :** Quand aucun morceau n'est chargé, les deux pages sont vides sans indication à l'utilisateur.

**Tâches :**

**HomePage (`lib/pages/home_page.dart`) :**
- [ ] Si `audioService.musics.isEmpty`, afficher un widget centré avec une icône musicale, le texte "Aucune musique chargée" et un bouton "Aller à la Playlist" qui navigue vers l'onglet 1

**PlayListPage (`lib/pages/play_list_page.dart`) :**
- [ ] Remplacer le `Text("Aucune musique trouvée")` existant par un widget visuellement riche :
  - Grande icône `Icons.folder_open`
  - Texte "Aucun dossier chargé"
  - Sous-titre "Appuyez sur le bouton ci-dessous pour sélectionner un dossier"
  - Bouton `ElevatedButton` centré avec le texte "Choisir un dossier"
- [ ] Ajouter un `FloatingActionButton` sur la Playlist pour un accès rapide au chargement (en remplacement ou complément du bouton dans l'AppBar)

**Fichiers modifiés :** `lib/pages/home_page.dart`, `lib/pages/play_list_page.dart`  
**Effort estimé :** 2 heures

---

### 1.5 Indicateur de chargement lors du scan 🟢

**Pourquoi :** Le scan d'un dossier peut être lent (dossier avec beaucoup de fichiers). Aucun feedback visuel n'existe.

**Tâches :**

- [ ] Dans `PlayListPageState`, ajouter un état `bool _isLoading = false`
- [ ] Dans `_loadSongs()`, passer `_isLoading = true` avant le scan et `false` après
- [ ] Afficher un `CircularProgressIndicator` centré pendant le chargement (via `if (_isLoading)`)
- [ ] Griser le bouton de chargement pendant l'opération pour éviter les doubles clics

**Fichiers modifiés :** `lib/pages/play_list_page.dart`  
**Effort estimé :** 1 heure

---

### 1.6 Activation de just_audio_background (notifications système) 🔴

**Pourquoi :** C'est la fonctionnalité la plus impactante pour l'expérience utilisateur. Le package est déjà déclaré dans `pubspec.yaml` mais n'est pas utilisé. Sans elle, la lecture s'arrête en arrière-plan sur la plupart des appareils Android.

**Tâches :**

**Configuration Android (`android/app/src/main/AndroidManifest.xml`) :**
- [ ] Ajouter les permissions requises :
  ```xml
  <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
  <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>
  ```
- [ ] Déclarer le service en arrière-plan dans `<application>` :
  ```xml
  <service android:name="com.ryanheise.just_audio.AudioService"
      android:foregroundServiceType="mediaPlayback"
      android:exported="false"/>
  ```

**Configuration `lib/main.dart` :**
- [ ] Remplacer `import 'package:just_audio/just_audio.dart'` par le background wrapper
- [ ] Envelopper `runApp` avec `JustAudioBackground.init(...)` :
  ```dart
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.example.audio_player.channel.audio',
    androidNotificationChannelName: 'Lecture audio',
    androidNotificationOngoing: true,
  );
  ```

**`lib/services/file_service.dart` :**
- [ ] Remplacer `AudioSource.uri(Uri.file(song.path))` par `AudioSource.uri(Uri.file(song.path), tag: MediaItem(id: song.path, title: song.title ?? 'Sans titre', artist: song.artist, artUri: ...))`

**Tests :**
- [ ] Vérifier que la notification apparaît avec le titre et l'artiste
- [ ] Vérifier que les boutons play/pause/suivant fonctionnent depuis la notification
- [ ] Vérifier la lecture continue en arrière-plan quand l'app est minimisée

**Fichiers modifiés :** `android/app/src/main/AndroidManifest.xml`, `lib/main.dart`, `lib/services/file_service.dart`  
**Effort estimé :** 3 heures

---

### 1.7 Ajout des boutons Shuffle et Repeat 🟡 (après 1.6)

**Pourquoi :** Fonctionnalités attendues dans tout lecteur audio. `just_audio` les supporte nativement.

**Tâches :**

- [ ] Créer `lib/widget/shuffle_repeat_widget.dart` :
  - `StreamBuilder` sur `player.shuffleModeEnabledStream` pour l'icône shuffle
  - `StreamBuilder` sur `player.loopModeStream` pour l'icône repeat (off / one / all)
  - Bouton shuffle : appelle `player.setShuffleModeEnabled(!current)`
  - Bouton repeat : cycle entre `LoopMode.off → LoopMode.all → LoopMode.one`
- [ ] Intégrer ce widget dans `lib/pages/home_page.dart` sous les contrôles de lecture
- [ ] Utiliser des couleurs distinctives : icône active en `Colors.purpleAccent`, inactive en gris

**Fichiers créés :** `lib/widget/shuffle_repeat_widget.dart`  
**Fichiers modifiés :** `lib/pages/home_page.dart`  
**Effort estimé :** 2 heures

---

### Livrable Phase 1

À l'issue de la Phase 1, l'application doit :
- Démarrer sur l'écran Home
- Ne plus crasher avec la boucle A-B
- Afficher des états vides clairs
- Montrer un loader pendant le scan de dossier
- Continuer la lecture en arrière-plan avec notification système
- Proposer shuffle et répétition

---

## Phase 2 — Fonctionnalités clés (Semaines 3–6)

> Objectif : ajouter les fonctionnalités qui différencient l'application et améliorent significativement l'UX.

---

### 2.1 Persistance de la session 🔴 📦

**Package à ajouter :** `hive: ^2.2.3` + `hive_flutter: ^1.1.0`  
*(alternative légère : `shared_preferences ^2.2.2` si la structure de données reste simple)*

**Pourquoi :** L'utilisateur perd sa playlist et sa position à chaque fermeture d'application.

**Tâches :**

**Modèle :**
- [ ] Annoter `Song` avec `@HiveType` pour la sérialisation, ou créer un `SongDto` simple avec les champs `path`, `title`, `artist`, `album`
- [ ] Générer l'adaptateur Hive : `flutter packages pub run build_runner build`

**Service de persistance (`lib/services/persistence_service.dart`) :**
- [ ] Créer `PersistenceService` avec les méthodes :
  - `savePlaylist(List<Song> songs)` — sauvegarde les chemins
  - `loadPlaylist() → Future<List<Song>>` — restaure et relit les métadonnées
  - `saveCurrentIndex(int index)`
  - `loadCurrentIndex() → int`
  - `savePosition(Duration position)`
  - `loadPosition() → Duration`

**Intégration :**
- [ ] Dans `AudioService.initialize()`, appeler `PersistenceService.loadPlaylist()` et restaurer la file
- [ ] Écouter `player.currentIndexStream` pour sauvegarder l'index automatiquement
- [ ] Écouter `player.positionStream` (avec debounce de 5 secondes) pour sauvegarder la position
- [ ] Au chargement d'un nouveau dossier (`FileService`), mettre à jour la persistance

**Fichiers créés :** `lib/services/persistence_service.dart`  
**Fichiers modifiés :** `lib/services/audio_service.dart`, `lib/services/file_service.dart`, `lib/main.dart`, `pubspec.yaml`  
**Effort estimé :** 1 jour

---

### 2.2 Mini-player persistant 🟡 (après 2.1)

**Pourquoi :** L'utilisateur doit revenir sur l'onglet Home pour voir ce qui joue. Un mini-player visible en permanence sur l'onglet Playlist est un standard du genre.

**Tâches :**

- [ ] Créer `lib/widget/mini_player_widget.dart` :
  - Affiche jaquette (petite), titre, artiste
  - Bouton play/pause
  - Barre de progression fine (non interactive, juste indicative)
  - Cliquable → navigue vers l'onglet Home
- [ ] Intégrer dans `NavBarWidget` comme widget persistant au-dessus de la `NavigationBar`
- [ ] Le mini-player doit être invisible si aucun morceau n'est chargé (`audioService.musics.isEmpty`)

**Fichiers créés :** `lib/widget/mini_player_widget.dart`  
**Fichiers modifiés :** `lib/widget/nav_bar_widget.dart`  
**Effort estimé :** 4 heures

---

### 2.3 Couleur dynamique extraite de la jaquette 📦

**Package à ajouter :** `palette_generator: ^0.3.3`

**Pourquoi :** Adapter le gradient de la HomePage à la couleur dominante de l'album en cours donne une identité visuelle forte (effet Spotify/Apple Music).

**Tâches :**

- [ ] Dans `HomePageState`, créer une méthode `_extractColor(Song song) → Future<Color>` qui utilise `PaletteGenerator.fromImageProvider(MemoryImage(song.picture.bytes))`
- [ ] Stocker la couleur extraite dans un état `Color _dominantColor = Colors.deepPurple`
- [ ] Mettre à jour la couleur à chaque changement de morceau (dans le listener `_indexSubscription`)
- [ ] Animer la transition de couleur avec `AnimatedContainer` (durée 600ms)
- [ ] Utiliser `_dominantColor` comme première couleur du `LinearGradient`
- [ ] Si pas de jaquette, fallback sur `Colors.deepPurple`

**Fichiers modifiés :** `lib/pages/home_page.dart`, `pubspec.yaml`  
**Effort estimé :** 3 heures

---

### 2.4 Contrôle de la vitesse de lecture 🟢

**Pourquoi :** Fonctionnalité utile pour l'apprentissage audio, podcasts, cours. `just_audio` le supporte nativement via `player.setSpeed(double)`.

**Tâches :**

- [ ] Créer `lib/widget/speed_control_widget.dart` :
  - Bouton qui ouvre un `BottomSheet` ou un `PopupMenu`
  - Options : 0.5×, 0.75×, 1×, 1.25×, 1.5×, 2×
  - Affiche la vitesse actuelle sur le bouton (ex : "1×")
- [ ] Écouter `player.speedStream` pour l'état actuel
- [ ] Appeler `audioService.player.setSpeed(value)` sur sélection
- [ ] Intégrer sous les contrôles dans `lib/pages/home_page.dart`

**Fichiers créés :** `lib/widget/speed_control_widget.dart`  
**Fichiers modifiés :** `lib/pages/home_page.dart`  
**Effort estimé :** 2 heures

---

### 2.5 Recherche dans la Playlist 🟢

**Pourquoi :** Indispensable dès que la playlist dépasse une dizaine de morceaux.

**Tâches :**

- [ ] Dans `PlayListPageState`, ajouter :
  - `String _searchQuery = ''`
  - `List<Song> get _filteredMusics` qui filtre `audioService.musics` par titre ou artiste (insensible à la casse)
- [ ] Ajouter une `SearchBar` (Material 3) ou un `TextField` dans l'`AppBar` de la Playlist
- [ ] Icône loupe dans l'AppBar qui bascule l'affichage entre titre et champ de recherche
- [ ] La `ListView` utilise `_filteredMusics` au lieu de `musics` directement
- [ ] Vider la recherche quand l'utilisateur appuie sur Retour

**Fichiers modifiés :** `lib/pages/play_list_page.dart`  
**Effort estimé :** 2 heures

---

### 2.6 Tri de la Playlist 🟡 (après 2.5)

**Tâches :**

- [ ] Ajouter un `enum SortMode { byTitle, byArtist, byAlbum, byDefault }` dans `play_list_page.dart`
- [ ] Ajouter un `SortMode _sortMode = SortMode.byDefault`
- [ ] Ajouter un menu déroulant (`PopupMenuButton`) dans l'AppBar avec les options de tri
- [ ] Trier `_filteredMusics` selon le mode actif avant affichage

**Fichiers modifiés :** `lib/pages/play_list_page.dart`  
**Effort estimé :** 1 heure

---

### 2.7 Swipe-to-delete dans la Playlist 🟢

**Pourquoi :** Permettre de retirer un morceau de la file sans recharger tout le dossier.

**Tâches :**

- [ ] Envelopper chaque `ListTile` dans un `Dismissible` avec direction `DismissDirection.endToStart`
- [ ] Background rouge avec icône poubelle
- [ ] `onDismissed` : retirer le morceau de `audioService.musics` et reconstruire la playlist `just_audio` avec `player.setAudioSources`
- [ ] Si le morceau supprimé est le morceau courant, passer au suivant automatiquement

**Fichiers modifiés :** `lib/pages/play_list_page.dart`, `lib/services/audio_service.dart`  
**Effort estimé :** 2 heures

---

### Livrable Phase 2

À l'issue de la Phase 2, l'application doit :
- Restaurer automatiquement la session à chaque ouverture
- Afficher un mini-player persistant sur la Playlist
- Adapter visuellement l'interface à la couleur de la pochette
- Permettre de régler la vitesse de lecture
- Permettre la recherche et le tri dans la playlist
- Permettre de supprimer des morceaux par glissement

---

## Phase 3 — Enrichissement (Semaines 7–12)

> Objectif : élever l'application au niveau d'un produit complet avec des fonctionnalités avancées.

---

### 3.1 Playlists multiples 🔴 📦

**Package à ajouter :** `sqflite: ^2.3.2` + `path: ^1.9.1` (déjà présent)

**Pourquoi :** Permettre plusieurs listes nommées et indépendantes.

**Tâches :**

**Base de données (`lib/database/`) :**
- [ ] Créer `lib/database/database_helper.dart` : initialisation SQLite, tables `playlists` (id, name, created_at) et `playlist_songs` (playlist_id, song_path, position)
- [ ] Créer `lib/database/playlist_dao.dart` : CRUD playlists + morceaux

**Modèle :**
- [ ] Créer `lib/model/playlist.dart` : `Playlist(id, name, List<Song> songs)`

**Service :**
- [ ] Créer `lib/services/playlist_service.dart` : orchestration entre `PlaylistDao` et `AudioService`

**UI :**
- [ ] Créer `lib/pages/playlists_page.dart` : liste des playlists, création/suppression/renommage
- [ ] Créer `lib/pages/playlist_detail_page.dart` : contenu d'une playlist, bouton "Lire tout"
- [ ] Ajouter un 3ème onglet "Playlists" dans `NavBarWidget`
- [ ] Dans la playlist principale, ajout d'un menu contextuel (appui long) pour "Ajouter à une playlist"

**Fichiers créés :** `lib/database/`, `lib/model/playlist.dart`, `lib/services/playlist_service.dart`, `lib/pages/playlists_page.dart`, `lib/pages/playlist_detail_page.dart`  
**Fichiers modifiés :** `lib/widget/nav_bar_widget.dart`, `lib/pages/play_list_page.dart`, `pubspec.yaml`  
**Effort estimé :** 3 jours

---

### 3.2 Système de favoris 🟡 (après 3.1)

**Pourquoi :** Accès rapide aux morceaux préférés sans naviguer dans toute la bibliothèque.

**Tâches :**

- [ ] Ajouter une table `favorites (song_path TEXT PRIMARY KEY)` dans la base SQLite
- [ ] Créer `lib/services/favorites_service.dart` : `addFavorite`, `removeFavorite`, `isFavorite`, `getAllFavorites`
- [ ] Dans chaque `ListTile` de la playlist, ajouter un `IconButton` cœur (rempli si favori, vide sinon)
- [ ] Créer un filtre "Favoris uniquement" dans la Playlist (toggle bouton dans l'AppBar)

**Fichiers créés :** `lib/services/favorites_service.dart`  
**Fichiers modifiés :** `lib/pages/play_list_page.dart`, `lib/database/database_helper.dart`  
**Effort estimé :** 1 jour

---

### 3.3 Affichage des paroles LRC 🟢

**Pourquoi :** Les paroles synchronisées augmentent significativement l'engagement, notamment pour l'apprentissage.

**Tâches :**

- [ ] Créer `lib/utils/lrc_parser.dart` : parser le format LRC (`[mm:ss.xx] parole`)
  - Retourne `List<LrcLine>` avec `timestamp` et `text`
- [ ] Dans `FileService`, détecter si un fichier `.lrc` du même nom existe à côté du fichier audio
- [ ] Stocker les paroles dans `Song` (champ optionnel `List<LrcLine>? lyrics`)
- [ ] Sur la `HomePage`, si `song.lyrics != null`, afficher un `ListView` scrollable des paroles
  - La ligne active (la plus proche de la position courante) est mise en évidence
  - Auto-scroll vers la ligne active via un `ScrollController`

**Fichiers créés :** `lib/utils/lrc_parser.dart`  
**Fichiers modifiés :** `lib/model/song.dart`, `lib/services/file_service.dart`, `lib/pages/home_page.dart`  
**Effort estimé :** 1 jour

---

### 3.4 Minuterie de mise en veille 🟢

**Pourquoi :** Fonctionnalité attendue pour une écoute nocturne.

**Tâches :**

- [ ] Créer `lib/widget/sleep_timer_widget.dart` :
  - Bouton avec icône `Icons.bedtime`
  - `BottomSheet` avec options : 15 min, 30 min, 45 min, 60 min, Annuler
- [ ] Utiliser un `Timer` Dart qui appelle `player.pause()` à l'échéance
- [ ] Afficher le temps restant sur le bouton quand le timer est actif
- [ ] Permettre l'annulation

**Fichiers créés :** `lib/widget/sleep_timer_widget.dart`  
**Fichiers modifiés :** `lib/pages/home_page.dart`  
**Effort estimé :** 3 heures

---

### 3.5 Support des formats supplémentaires 🟢

**Pourquoi :** FLAC et OGG sont courants dans les bibliothèques musicales des audiophiles.

**Tâches :**

- [ ] Dans `lib/services/file_service.dart`, étendre le filtre d'extensions :
  ```dart
  .where((f) =>
    f.path.endsWith('.mp3') ||
    f.path.endsWith('.wav') ||
    f.path.endsWith('.m4a') ||
    f.path.endsWith('.flac') ||
    f.path.endsWith('.ogg') ||
    f.path.endsWith('.opus') ||
    f.path.endsWith('.aac')
  )
  ```
- [ ] Vérifier que `audio_metadata_reader` supporte ces formats (oui pour FLAC, vérifier OGG)
- [ ] Tester la lecture de chaque format sur un appareil physique

**Fichiers modifiés :** `lib/services/file_service.dart`  
**Effort estimé :** 1 heure

---

### 3.6 Égaliseur basique 📦

**Package à ajouter :** À évaluer selon la plateforme cible (plugin natif Android uniquement possible)

**Pourquoi :** Différencie l'application sur le marché.

**Tâches :**

- [ ] Évaluer la faisabilité : `flutter_equalizer` ou intégration native Android via `MethodChannel`
- [ ] Si faisable, créer `lib/pages/equalizer_page.dart` avec 5 bandes de fréquences (`Slider`)
- [ ] Ajouter un onglet ou un bouton d'accès depuis la HomePage

**Effort estimé :** 2 jours (variable selon les contraintes de la plateforme)

---

### 3.7 Améliorations UI finales 🟢

**Tâches groupées :**

- [ ] **Animation de transition entre onglets** : ajouter un `PageTransitionsTheme` fluide
- [ ] **Hero animation sur la jaquette** : la jaquette du mini-player "vole" vers la grande jaquette de la HomePage lors de la navigation
- [ ] **Swipe sur la jaquette** : swiper gauche/droite pour changer de morceau (`GestureDetector`)
- [ ] **Indicateur audio pulsant** : sur le morceau en cours dans la Playlist, remplacer l'icône statique par une animation de 3 barres pulsantes (lecture en cours uniquement)
- [ ] **Thème dynamique** : choisir entre thème sombre (actuel) et thème clair dans les paramètres

**Effort estimé :** 2 jours

---

## Récapitulatif global

| Phase | Durée | Fonctionnalités livrées |
|---|---|---|
| **Phase 1** | 2 semaines | Stabilisation, notifications, shuffle/repeat, états vides |
| **Phase 2** | 4 semaines | Persistance, mini-player, couleur dynamique, vitesse, recherche |
| **Phase 3** | 6 semaines | Playlists, favoris, paroles LRC, minuterie, formats étendus |

---

## Ordre de priorité absolu (top 5)

1. **Activer `just_audio_background`** (tâche 1.6) — sans cela l'app n'est pas utilisable en conditions réelles
2. **Corriger le démarrage sur l'onglet Home** (tâche 1.2) — bug UX immédiat
3. **Persistance de la session** (tâche 2.1) — perte de données à chaque fermeture
4. **Mini-player persistant** (tâche 2.2) — standard du genre attendu par tout utilisateur
5. **Couleur dynamique** (tâche 2.3) — impact visuel fort, différenciateur immédiat

---

## Notes techniques importantes

- **just_audio_background** nécessite une configuration native Android (AndroidManifest + service déclaré). Sur iOS, une configuration dans `Info.plist` et les entitlements audio en arrière-plan sont également nécessaires.
- **Hive** génère du code avec `build_runner`. Après avoir annoté les modèles, toujours exécuter `flutter pub run build_runner build --delete-conflicting-outputs`.
- **palette_generator** fonctionne uniquement avec des images déjà décodées en mémoire. Prévoir un timeout et un fallback si la pochette est très grande.
- **SQLite** (Phase 3) nécessite une stratégie de migration si le schéma évolue. Utiliser le paramètre `version` de `openDatabase` et le callback `onUpgrade`.

---

*Plan généré sur la base du rapport d'analyse du 2026-06-05.*
