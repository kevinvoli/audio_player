# 05 — Performance

## 1. Objectif
Démarrage rapide et scan de dossier sans gel, même avec plusieurs centaines de morceaux. Mémoire maîtrisée (jaquettes chargées à la demande), rebuilds limités au strict nécessaire, et plus aucune fuite de contrôleur.

## 2. Problèmes traités
- **Audit 12** : métadonnées et images lues de façon synchrone sur le thread UI. `lib/services/file_service.dart:23` (`listSync`) et `:34`, `lib/services/audio_service.dart:110`, `lib/pages/playlists_page.dart:80`, `lib/pages/playlist_detail_page.dart:38`.
- **Audit 20** (et audit 28 pour l'abandon du package) :
  - couleur dominante obsolète en changement rapide de piste : `lib/pages/home_page.dart:134-141` ;
  - `palette_generator` (package abandonné) travaille sur l'image pleine taille : `:134`.
- **Audit 24** : 2 `StreamBuilder` et un `indexOf` par ligne. `lib/pages/play_list_page.dart:302,315-320`.
- **Audit 26** : `AnimatedBuilder` sans `child`, donc tout le lecteur est reconstruit à chaque image. `home_page.dart:192-211`. Le `StreamBuilder` de `progress_bar_widget.dart:40` est trop large.
- **Audit 36** :
  - `TextEditingController` jamais libéré : `playlists_page.dart:100-122` ;
  - `CurvedAnimation` recréée : `home_page.dart:53,151` ;
  - double abonnement à `positionStream` : `progress_bar_widget.dart:23-41`.
- **Audit 25** : toutes les jaquettes restent en RAM et sont décodées en pleine résolution. `lib/model/song.dart:12,39` ; `play_list_page.dart:331`, `lib/widget/mini_player_widget.dart:69`.
- **Bonus** : écouteur `becomingNoisy` en double avec `handleInterruptions` de just_audio. `lib/utils/session_helper.dart:9`.

## 3. Étapes
1. **Scan en arrière-plan.** Dans `SongLoader` (03), faire la lecture des métadonnées dans `Isolate.run(...)` avec `getImage: false`, et lister le dossier avec `Directory.list()` (asynchrone). L'isolate renvoie des `Song` sans pochette.
2. **Jaquettes à la demande.**
   - Retirer `picture` de `Song` (`song.dart:12,39`) et le remplacer par un booléen `hasArtwork` si le lecteur de métadonnées le permet sans charger l'image.
   - Compléter `lib/services/artwork_cache.dart` (créé dans 02) avec `Future<Uint8List?> bytesFor(String path)` : lecture dans un isolate, cache LRU d'environ 50 entrées.
   - `ArtworkThumbnail` (03) devient asynchrone, avec un `FutureBuilder` et le placeholder par défaut.
3. **Décodage à la taille d'affichage.** Dans `ArtworkThumbnail`, passer `cacheWidth` et `cacheHeight` à `size * MediaQuery.devicePixelRatioOf(context)`.
4. **Couleur dominante** (`DominantColorController`, 03) :
   - jeton = chemin de la piste demandée ; un résultat dont le jeton n'est plus le courant est ignoré ;
   - délai maximal de 2 s ;
   - image réduite à 64 px ;
   - remplacer `palette_generator` par une fonction maison `Future<Color?> extractDominantColor(Uint8List bytes)` (décodage réduit puis histogramme simple dans `compute`), et retirer le package de `pubspec.yaml`.
5. **Liste de lecture** (`play_list_page.dart:296-386`) :
   - un seul `StreamBuilder` au-dessus de la liste, qui combine l'index courant et l'état de lecture ;
   - une table `Map<String, int>` chemin vers index, recalculée à chaque changement de `queue` ;
   - `SongTile` reçoit `isCurrent` et `isPlaying` en paramètres ;
   - `ListView.builder` avec `itemExtent` fixe.
6. **Rebuilds de la Home** :
   - `home_page.dart:192-211` : passer le sous-arbre statique (contrôles, barre de progression) via le paramètre `child` de l'`AnimatedBuilder` ;
   - `ProgressBar` : séparer `_PositionSlider` (seul abonné à `positionStream`) des boutons A-B (abonnés à la boucle A-B de 01).
7. **Fuites** :
   - `playlists_page.dart:100-122` : faire du dialogue de nom un `StatefulWidget` qui libère son contrôleur ;
   - `home_page.dart:53,151` : une seule `CurvedAnimation`, créée dans `initState` et libérée dans `dispose` ;
   - supprimer l'écouteur `positionStream` de `ProgressBar`, déjà déplacé dans le service en 01 ;
   - `session_helper.dart:9` : supprimer l'écouteur `becomingNoisy` redondant.
8. **Rotation hors écran** : sans objet si 06 est livré, car la rotation est retirée et le lecteur devient une route. Sinon, vérifier que la rotation est arrêtée quand la Home n'est pas visible (`TickerMode`, 01).

## 4. Critères de validation
- Dossier de 500 morceaux : interface fluide pendant le scan (DevTools Performance, aucune image au-delà de 32 ms sur le thread UI) et barre de progression animée.
- Session de 500 morceaux sauvegardée : première image en moins d'1 s (`flutter run --profile`, timeline).
- Mémoire : moins de 50 % de la consommation actuelle sur la même bibliothèque (DevTools Memory).
- Avancer 10 fois de suite rapidement : la couleur finale correspond à la pochette affichée.
- « Track widget rebuilds » : pendant la lecture, seuls le slider, le temps et la ligne courante sont reconstruits.
- `palette_generator` absent de `pubspec.yaml`. `flutter analyze` sans erreur.

## 5. Risques et points d'attention
- **Isolates** : un isolate n'a pas accès aux plugins de plateforme. audio_metadata_reader est en pur Dart, ça doit fonctionner, mais à valider sur appareil.
- **Retrait de `Song.picture`** : il touche tous les widgets de jaquette. D'où la nécessité de faire 03 (`ArtworkThumbnail`) avant.
- **Qualité de la couleur** : la couleur maison peut être moins flatteuse que celle de palette_generator. Prévoir de saturer ou d'assombrir le résultat et de le valider visuellement (lien avec 06, contrastes).
- **Notification (02)** : l'`artUri` doit rester un fichier sur disque. Le cache doit donc servir à la fois les octets et les fichiers.

## 6. Taille et dépendances
- **Taille : M** (L si l'on remplace palette_generator dans le même lot).
- **Dépend de** : 01 (boucle A-B dans le service, `TickerMode`), 03 (`SongLoader`, `ArtworkThumbnail`, `SongTile`, `DominantColorController`) et 02 (`artwork_cache.dart`).
- **Bloque** : rien.
