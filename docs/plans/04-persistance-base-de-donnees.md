# 04 — Persistance et base de données

## 1. Objectif
Une session sauvegardée en une seule écriture cohérente, qui couvre aussi les réglages de lecture. Les réglages de l'égaliseur doivent être conservés, et la base SQLite des playlists doit être intègre (clés étrangères, positions sans doublon, transactions, migrations).

## 2. Problèmes traités
- **Suite du plan 2.1** (les bugs critiques sont traités dans 01) : la session est écrite en 3 clés séparées (`lib/services/persistence_service.dart:5-7`), donc une écriture partielle reste possible. Le mode aléatoire, la répétition et la vitesse ne sont pas conservés.
- **Audit 23** : égaliseur réinitialisé à chaque ouverture et état affiché faux.
  - `init` libère puis recrée l'égaliseur : `android/app/src/main/kotlin/com/example/audio_player/EqualizerPlugin.kt:30-32` ;
  - `_enabled = true` codé en dur : `lib/pages/equalizer_page.dart:17` ;
  - `EqualizerService.release` jamais appelé : `lib/services/equalizer_service.dart:69`.
- **Audit 27** : intégrité de la base.
  - pas de `PRAGMA foreign_keys`, ni d'index, ni d'`onUpgrade` : `lib/database/database_helper.dart:16-37` ;
  - requêtes N+1 : `lib/database/playlist_dao.dart:17-19` ;
  - positions calculées par `COUNT(*)`, sans transaction : `:55-73` ;
  - `deletePlaylist` non transactionnel : `:49-53`.

## 3. Étapes
1. **Instantané de session.** Dans `persistence_service.dart`, créer `class SessionSnapshot` :
   - champs : `List<String> paths`, `String? currentPath`, `int positionMs`, `bool shuffle`, `String loopMode`, `double speed` ;
   - méthodes `toJson()` / `fromJson()` ;
   - `PersistenceService` expose `saveSession(SessionSnapshot)`, `Future<SessionSnapshot?> loadSession()` et `clear()`, avec une seule clé `session_v2`.
2. **Migration des anciennes clés.** `loadSession` lit `playlist_paths`, `current_index` et `current_position_ms` si `session_v2` est absente, puis supprime ces clés.
3. **Intégration** dans `PlayerService` (issu de 03) :
   - sauvegarder l'instantané lors des changements de file, de piste, de mode aléatoire, de répétition et de vitesse, ainsi que dans le `Timer.periodic` de position (01) ;
   - restaurer `setShuffleModeEnabled`, `setLoopMode` et `setSpeed` dans `restoreSession`.
4. **Égaliseur côté natif** (`EqualizerPlugin.kt`) :
   - `init(sessionId)` devient idempotent : on ne recrée l'égaliseur que si l'identifiant de session change ;
   - ajouter `getEnabled` et `getBandLevels` pour relire l'état réel.
5. **Égaliseur côté Dart** (`equalizer_service.dart`) :
   - singleton initialisé une seule fois après `restoreSession` ;
   - `class EqualizerSettings { bool enabled; int? presetIndex; List<int> bandLevels; }` persistée dans shared_preferences et appliquée au démarrage ;
   - `release()` appelé dans `AppLifecycleListener.onDetach`.
6. **Page égaliseur** (`equalizer_page.dart:17,41`) : lire l'état depuis le service au lieu de `_enabled = true`, et ne plus appeler `init` à l'ouverture.
7. **Configuration de la base** (`database_helper.dart`) :
   - `onConfigure` : `PRAGMA foreign_keys = ON` ;
   - passer `version` à 2, avec `onUpgrade` versionné (un `switch` par version) ;
   - migration v1 vers v2 : supprimer les doublons `(playlist_id, song_path)`, renuméroter les positions (0..n-1), créer `idx_playlist_songs_playlist` sur `playlist_songs(playlist_id)` et l'index unique `ux_playlist_song` sur `(playlist_id, song_path)` ;
   - `onCreate` crée directement le schéma v2.
8. **DAO** (`playlist_dao.dart`) :
   - `addSong` : transaction, `INSERT OR IGNORE` avec `COALESCE(MAX(position), -1) + 1` ;
   - `removeSong` : transaction, suppression puis renumérotation des positions suivantes ;
   - `deletePlaylist` : transaction (ou la cascade, désormais active) ;
   - `getAllPlaylists` : une seule requête `playlist_songs WHERE playlist_id IN (...) ORDER BY playlist_id, position`, regroupée en Dart ;
   - ajouter `Future<List<PlaylistSummary>> getSummaries()` (`id`, `name`, `songCount` via `COUNT ... GROUP BY`) pour la liste des playlists et le menu « Ajouter à une playlist » ;
   - ajouter `reorderSongs(int playlistId, List<String> orderedPaths)` en transaction, utilisé par 08.
9. **`PlaylistService`** (03) appelle ces nouvelles méthodes. La page des playlists utilise `getSummaries()`.

## 4. Critères de validation
- Mode aléatoire, répétition du morceau et vitesse 1.5× activés, app tuée puis relancée : les trois réglages sont restaurés.
- Mise à jour depuis la version actuelle (anciennes clés) : la session est reprise sans perte, et les anciennes clés sont supprimées.
- Réglages d'égaliseur modifiés, page fermée et rouverte, app redémarrée : les réglages sont conservés et le switch reflète l'état réel.
- Base v1 contenant des doublons (copie d'une vraie base) : la migration passe, les positions sont contiguës et il n'y a plus de doublon.
- Supprimer une playlist supprime ses lignes `playlist_songs` (contrôle par `COUNT`).
- Ajouter deux fois le même morceau : une seule ligne en base.
- Tests unitaires du DAO et de la migration (voir 07-B) au vert.

## 5. Risques et points d'attention
- **Migration sur des données réelles** : créer l'index unique échoue s'il reste des doublons. Il faut les supprimer d'abord, dans la même transaction. Tester sur une copie de base v1.
- **Identifiant de session audio** : il peut changer après le passage à just_audio_background (02). L'égaliseur doit se réattacher sur `androidAudioSessionIdStream`.
- **Ordre de restauration** : appliquer la vitesse et les modes **après** `setAudioSources`.
- **Autres plateformes** : l'égaliseur reste Android uniquement, il faut garder la garde de plateforme (`equalizer_page.dart:24-31`).

## 6. Taille et dépendances
- **Taille : M.**
- **Dépend de** : 01 (restauration), 03 (`PlayerService`, `PlaylistService`) et 02 (identifiant de session avec just_audio_background).
- **Bloque** : 08 (`reorderSongs`).
