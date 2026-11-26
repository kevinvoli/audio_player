# 08 — Nouvelles fonctionnalités

## 1. Objectif
Ajouter les fonctionnalités manquantes les plus attendues d'un lecteur local : gérer la file d'attente, réordonner les playlists, informer l'utilisateur des interruptions et des fichiers illisibles, et une minuterie plus souple. Chaque fonctionnalité est indépendante et livrable seule.

## 2. Problèmes traités (audit 42, plus le scan récursif venu de l'audit 37)
- Pas de « Lire ensuite » ni d'« Ajouter à la file », et aucune vue de la file.
- Ordre des playlists non modifiable : `lib/pages/playlist_detail_page.dart`.
- Interruptions (appel, casque débranché) et fichiers illisibles passés sous silence. `lib/utils/session_helper.dart`, aucune gestion d'erreur sur `playbackEventStream`.
- Minuterie limitée à 4 durées fixes, sans « fin du morceau » ni fondu. `lib/widget/sleep_timer_widget.dart:16`.
- Le scan ignore les sous-dossiers. `lib/services/file_service.dart:23`.

## 3. Étapes

### F1. File d'attente (M)
1. Dans `PlayerService` (03), ajouter les méthodes de file :
   - `Future<void> playNext(Song)` : `player.insertAudioSource(currentIndex + 1, ...)` ;
   - `Future<void> addToQueue(Song)` : `addAudioSource` ;
   - `Future<void> moveInQueue(int from, int to)` : `moveAudioSource` ;
   - `removeAt` vient de 01.
   Chacune met à jour `queue` et persiste.
2. Ajouter les entrées « Lire ensuite » et « Ajouter à la file » au menu « ⋮ » de `SongTile` (06).
3. Créer `lib/widget/queue_sheet.dart` (`QueueSheet`) : feuille modale avec une `ReorderableListView` sur `queue`, morceau courant mis en avant, glisser pour retirer. Elle s'ouvre depuis le mini-player et depuis la rangée secondaire du lecteur plein écran (`PlayerScreen`, 06).

### F2. Réordonner une playlist (S)
4. `playlist_detail_page.dart` : utiliser une `ReorderableListView` ; `onReorder` met à jour la liste locale puis appelle `PlaylistService.reorder(playlistId, orderedPaths)`, qui s'appuie sur `PlaylistDao.reorderSongs` (04).

### F3. Messages de lecture (S)
5. Dans `PlayerService`, créer :
   - `sealed class PlaybackNotice` avec les variantes `Interrupted`, `Resumed`, `HeadphonesUnplugged` et `UnreadableFile(Song)` ;
   - un `Stream<PlaybackNotice> notices` alimenté par `AudioSession.interruptionEventStream`, `becomingNoisyEventStream` et le gestionnaire d'erreur de `playbackEventStream` (`PlayerException`).
6. Sur `UnreadableFile`, passer au morceau suivant et marquer le morceau, avec un `Set<String> unreadablePaths` affiché grisé dans `SongTile`.
7. `NavBarWidget` écoute `notices` et affiche un SnackBar court : « Lecture en pause (appel) », « Casque débranché », « Fichier illisible : <titre> ».

### F4. Minuterie avancée (S)
8. Dans le `SleepTimerController` (01), ajouter :
   - `startEndOfTrack()`, qui met en pause sur `ProcessingState.completed` ou au prochain changement d'index ;
   - `startCustom(Duration)` ;
   - un fondu : baisse progressive de `player.setVolume` sur les 30 dernières secondes, puis restauration du volume après la pause.
9. `SleepTimerWidget` : ajouter les options « Fin du morceau » et « Personnalisé » (sélecteur de minutes), et un SnackBar de confirmation au lancement.

### F5. Scan récursif (S)
10. `SongLoader.fromDirectory(String dirPath, {bool recursive = false})` (03 et 05) : interrupteur « Inclure les sous-dossiers » dans la page Playlist, mémorisé dans shared_preferences, et ordre stable (tri par chemin).

## 4. Critères de validation
- **F1** : « Lire ensuite » sur un morceau, suivant : c'est bien ce morceau qui joue. Réordonner la file change l'ordre de lecture. La file survit à un redémarrage.
- **F2** : réordonner une playlist, la quitter et la rouvrir : l'ordre est conservé. « Lire tout » respecte cet ordre.
- **F3** : appel entrant, message affiché puis reprise automatique. Casque débranché, message affiché. Fichier corrompu dans la file : message, passage au suivant, ligne grisée.
- **F4** : « Fin du morceau » met en pause exactement à la fin de la piste. Le fondu est audible et le volume revient à 100 % après la pause.
- **F5** : un dossier contenant des sous-dossiers importe tous les morceaux, dans un ordre stable.
- Tests unitaires de `PlayerService` (07-B) étendus à `playNext`, `moveInQueue` et `notices`.

## 5. Risques et points d'attention
- **Mode aléatoire** : `insertAudioSource` et `moveAudioSource` modifient l'ordre aléatoire. Vérifier le comportement de « Lire ensuite » quand l'aléatoire est actif.
- **Interruptions** : just_audio gère déjà les interruptions (`handleInterruptions`). F3 ne fait qu'**afficher** l'information, sans dupliquer la logique de pause et de reprise.
- **Fondu de la minuterie** : il ne doit pas entrer en conflit avec un réglage de volume utilisateur. Mémoriser le volume initial.
- **Scan récursif** : sur un dossier très gros, s'appuyer sur l'isolate de 05 et afficher la progression.
- **Périmètre** : ne pas ajouter d'autres fonctionnalités sans validation.

## 6. Taille et dépendances
- **Taille** : F1 **M** ; F2, F3, F4 et F5 **S** chacune.
- **Dépend de** :
  - F1 : 03 et 06 (menu « ⋮ ») ;
  - F2 : 04 (`reorderSongs`) ;
  - F3 : 03 ;
  - F4 : 01 (`SleepTimerController`) ;
  - F5 : 03 et 05.
- **Bloque** : rien.
