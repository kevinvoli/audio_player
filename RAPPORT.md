# Rapport Complet — Application v-lecteur (Audio Player Flutter)

> Date : 2026-06-05  
> Auteur de l'analyse : Claude Code  
> Dépôt : `integration/audio_player` — branche `master`

---

## 1. État actuel de l'application

### 1.1 Description générale

**v-lecteur** est une application mobile Flutter de lecture audio locale. Elle permet à l'utilisateur de choisir un dossier sur son appareil, de charger automatiquement tous les fichiers audio qu'il contient (MP3, WAV, M4A), puis de les écouter via une interface en deux écrans : un écran de lecture en cours et une liste de lecture.

### 1.2 Architecture technique

| Couche | Fichier(s) | Rôle |
|---|---|---|
| Entrée de l'app | `lib/main.dart` | Initialisation de l'`AudioService`, lancement de `MyApp` |
| Navigation | `lib/widget/nav_bar_widget.dart` | `NavigationBar` avec 2 onglets (Home / Playlist) |
| Page lecture | `lib/pages/home_page.dart` | Affichage du morceau courant, jaquette animée, contrôles |
| Page playlist | `lib/pages/play_list_page.dart` | Liste des morceaux, sélection, chargement d'un dossier |
| Service audio | `lib/services/audio_service.dart` | Singleton `just_audio`, gestion de la file de lecture |
| Service fichiers | `lib/services/file_service.dart` | Sélection de dossier, lecture des métadonnées, chargement |
| Modèle | `lib/model/song.dart` | Entité `Song` (titre, artiste, album, image, durée, chemin) |
| Widgets | `lib/widget/payer_controls.dart` | Boutons précédent / play-pause / suivant |
| Widgets | `lib/widget/progress_bar_widget.dart` | Barre de progression + système de boucle A-B |
| Utilitaires | `lib/utils/permission.dart` | Demande de permission de stockage Android |
| Utilitaires | `lib/utils/session_helper.dart` | Configuration de l'`AudioSession` (casque, focus audio) |
| Utilitaires | `lib/utils/formatters.dart` | Formatage `MM:SS` d'une `Duration` |
| Utilitaires | `lib/utils/helper.dart` | Toggle play/pause (actuellement doublon de l'`AudioService`) |

**Dépendances clés :**

```
just_audio ^0.10.5          — moteur de lecture audio
audio_session ^0.1.18       — gestion du focus audio système
audio_metadata_reader ^1.4.2 — extraction des métadonnées ID3
file_picker ^8.0.2          — sélection de dossier natif
permission_handler ^11.0.1  — permissions Android/iOS
path_provider ^2.1.2        — accès aux chemins système
```

### 1.3 Fonctionnalités existantes

- [x] Chargement d'un dossier entier (MP3 / WAV / M4A)
- [x] Lecture séquentielle avec `just_audio` (file de morceaux)
- [x] Affichage des métadonnées : titre, artiste, jaquette (pochette)
- [x] Jaquette animée (rotation continue pendant la lecture)
- [x] Contrôles : lecture / pause, morceau suivant, morceau précédent
- [x] Barre de progression interactive (seek)
- [x] Affichage du temps écoulé et de la durée totale
- [x] Système de boucle A-B (définir un point A et un point B, rebouclage automatique)
- [x] Indicateurs visuels A/B sur la barre de progression (marqueurs vert / rouge)
- [x] Liste de lecture avec icône dynamique (play/pause par morceau)
- [x] Pause automatique quand le casque est retiré (via `AudioSession`)
- [x] Gestion de la permission de stockage externe Android
- [x] Navigation par onglet (Home / Playlist)

---

## 2. Points faibles actuels

### 2.1 Bugs et incohérences

| Problème | Localisation | Impact |
|---|---|---|
| `togglePlayerPause()` dans `helper.dart` duplique `togglePlayPause()` de l'`AudioService` | `utils/helper.dart` | Dead code, confusion |
| `son_item.dart`, `tile_widget.dart`, `model/music.dart` sont vides | Multiple | Fichiers fantômes, à supprimer ou compléter |
| La `HomePage` démarre sur l'onglet 1 (Playlist) au lieu du 0 (Home) | `nav_bar_widget.dart:13` | L'écran de lecture est ignoré au démarrage |
| La barre de progression peut afficher `NaN` si `duration` est zéro (division par zéro dans `_calcLoopMarker`) | `progress_bar_widget.dart:121` | Crash potentiel ou affichage incorrect |
| `AudioService.initialize()` est appelé dans `main()` mais le `player` n'a pas encore de sources — le listener `currentIndexStream` peut déclencher avec des données périmées | `audio_service.dart:76` | Comportement imprévisible au premier lancement |
| Les morceaux sont rechargés depuis zéro à chaque appel de `pickMultipleFiles` (pas d'ajout incrémental) | `file_service.dart:33` | Perte de la file en cours à chaque ajout |

### 2.2 Qualité du code

- Le singleton `AudioService` est instancié via `AudioService()` dans chaque widget, ce qui est fonctionnel mais fragile (pas d'injection de dépendances).
- Absence totale de gestion d'erreur lors de la lecture (fichier corrompu, format non supporté).
- Aucun test unitaire ou d'intégration.
- Le titre de l'`AppBar` de la Playlist affiche l'artiste du morceau courant plutôt qu'un titre fixe comme "Ma playlist".

---

## 3. Évolutions possibles — Fonctionnalités

### 3.1 Priorité haute (fondamentaux manquants)

#### 3.1.1 Persistance de la session
Actuellement, fermer l'application efface la file de lecture et la position de lecture. Il faudrait :
- Sauvegarder la liste des morceaux chargés (chemins) via `SharedPreferences` ou une base locale (`sqflite` / `Hive`).
- Restaurer le morceau courant et la position de lecture au relancement.
- Sauvegarder le volume et le mode de lecture (shuffle, repeat).

#### 3.1.2 Modes de lecture
- **Répétition** : répéter un morceau / répéter toute la liste / pas de répétition.
- **Lecture aléatoire (shuffle)** : mélanger la file.
- Ces contrôles sont absents de l'interface alors que `just_audio` les supporte nativement (`setShuffleMode`, `setLoopMode`).

#### 3.1.3 Gestion avancée de la playlist
- Réorganisation des morceaux par glisser-déposer (`ReorderableListView`).
- Suppression d'un morceau de la file sans recharger tout le dossier.
- Ajout incrémental d'un dossier supplémentaire à la file existante.
- Tri par titre, artiste, album, durée.

#### 3.1.4 Favoris
- Marquer des morceaux comme favoris (stockés localement).
- Filtrer la playlist pour n'afficher que les favoris.

#### 3.1.5 Gestion du volume et de la vitesse
- Slider de volume dans l'interface.
- Contrôle de la vitesse de lecture (0.5× — 2×) via `just_audio` (`setSpeed`).
- Particulièrement utile pour l'apprentissage des langues ou l'écoute de cours audio.

#### 3.1.6 Égaliseur / effets audio
- Intégration d'un égaliseur basique (basses, médiums, aigus).
- Possible via un plugin natif ou `just_audio` avec des `AudioEffect`.

### 3.2 Priorité moyenne (valeur ajoutée significative)

#### 3.2.1 Recherche dans la playlist
- Barre de recherche pour filtrer les morceaux par titre ou artiste en temps réel.

#### 3.2.2 Playlists multiples
- Permettre à l'utilisateur de créer plusieurs playlists nommées.
- Ajouter/retirer des morceaux d'une playlist.
- Sauvegarde locale des playlists.

#### 3.2.3 Notification système et contrôles dans le lock screen
- Affichage du morceau en cours dans la barre de notification Android/iOS avec les boutons de contrôle.
- `just_audio_background` est déjà dans les dépendances (`pubspec.yaml`) mais n'est pas encore activé.
- C'est une fonctionnalité critique pour un lecteur audio réel.

#### 3.2.4 Widget d'accueil (Android)
- Un widget sur l'écran d'accueil Android affichant le morceau courant et les boutons de contrôle.

#### 3.2.5 Minuterie de mise en veille
- Arrêter automatiquement la lecture après N minutes (utile pour l'endormissement).

#### 3.2.6 Gestion des paroles (lyrics)
- Affichage des paroles synchronisées (format LRC) si un fichier `.lrc` est présent dans le même dossier que le fichier audio.

#### 3.2.7 Support des formats supplémentaires
- Ajout du support FLAC, OGG, OPUS, AAC — tous supportés par `just_audio`.

### 3.3 Priorité basse (vision long terme)

#### 3.3.1 Streaming en ligne
- Lecture de flux radio en ligne (URLs HLS/DASH).
- Intégration d'un service de streaming (podcasts via RSS).

#### 3.3.2 Synchronisation cloud
- Sauvegarde des playlists sur un cloud personnel (Google Drive, Dropbox).

#### 3.3.3 Analyse audio
- Affichage d'un visualiseur audio en temps réel (spectre de fréquences, oscilloscope).

#### 3.3.4 Mode voiture
- Interface simplifiée avec très grands boutons, optimisée pour une utilisation mains-libres.

---

## 4. Évolutions possibles — UI & UX

### 4.1 Problèmes UX actuels

| Problème | Description | Solution recommandée |
|---|---|---|
| Démarrage sur la Playlist | L'onglet actif au lancement est la Playlist alors qu'il n'y a rien de chargé | Démarrer sur Home ou afficher un écran d'accueil vide avec un CTA "Charger un dossier" |
| Aucun état vide sur la HomePage | La page d'accueil est vide si aucun morceau n'est chargé, sans indication à l'utilisateur | Ajouter un état vide illustré ("Aucune musique — appuyez sur Playlist pour charger") |
| Bouton de chargement caché | Le bouton pour charger un dossier est un `IconButton` discret dans l'`AppBar` | Ajouter un bouton flottant ou une bannière bien visible sur l'écran Playlist vide |
| Pas de feedback de chargement | Aucun indicateur de progression lors du scan d'un dossier (peut être lent) | Afficher un `CircularProgressIndicator` ou une barre de chargement pendant le scan |
| Marqueurs A/B peu intuitifs | Les icônes `playlist_add_check_circle` / `playlist_add_circle` ne sont pas évidentes | Remplacer par des boutons libellés "A" et "B" avec un indicateur d'état actif |
| Titre "Lecture en cours" générique | Même quand aucun morceau n'est chargé | Masquer cet écran ou afficher un message contextuel |

### 4.2 Améliorations UI

#### 4.2.1 Thème et design

- **Mode sombre / clair adaptatif** : le fond de la `HomePage` est toujours noir. Proposer un thème clair alternatif ou laisser le système décider.
- **Couleur dynamique** : extraire la couleur dominante de la jaquette du morceau et l'utiliser comme couleur d'accent du gradient (comme Spotify). Réalisable avec le package `palette_generator`.
- **Animations de transition** : ajouter des transitions animées entre les onglets (`PageTransitionsTheme` ou `Hero` animation sur la jaquette).
- **Typographie** : utiliser une police personnalisée (ex. `Inter`, `Nunito`) pour renforcer l'identité visuelle.

#### 4.2.2 Page "Lecture en cours" (HomePage)

- **Mini-player** : afficher un bandeau persistant en bas de l'écran Playlist qui montre le morceau courant et un bouton play/pause, sans avoir à revenir sur Home.
- **Swipe pour changer de morceau** : swiper la jaquette à gauche/droite pour passer au suivant/précédent (geste naturel).
- **Animation de la barre de progression** : rendre la barre plus expressive (s'agrandit au survol/tap comme sur Apple Music).
- **Affichage de l'album** : ajouter le nom de l'album sous l'artiste.
- **Boutons supplémentaires** : ajouter les boutons shuffle et repeat directement sur cet écran.

#### 4.2.3 Page Playlist

- **Tri et filtrage** : ajouter un menu de tri dans l'`AppBar`.
- **Affichage en grille** : proposer une vue en grille (jaquettes) en plus de la liste.
- **Barre de recherche** : recherche en temps réel.
- **Indicateur de lecture** : une animation de barres audio pulsantes sur le morceau en cours de lecture (comme sur Spotify).
- **Swipe-to-delete** : supprimer un morceau de la file par glissement.
- **Pull-to-refresh** : recharger le dossier par un geste de tirage vers le bas.

#### 4.2.4 Accessibilité

- Ajouter des `Semantics` / `Tooltip` sur tous les boutons pour les lecteurs d'écran.
- Respecter les contrastes WCAG AA (le texte blanc sur fond noir est correct, mais certains textes gris `white.withOpacity(0.7)` peuvent être insuffisants).
- Support de la taille de texte dynamique (`textScaleFactor`).

#### 4.2.5 Onboarding

- Au premier lancement, afficher un écran d'onboarding en 2–3 étapes expliquant comment charger de la musique et utiliser la boucle A-B.

---

## 5. Roadmap suggérée

```
Phase 1 — Stabilisation (court terme, ~2 semaines)
  ├── Corriger les bugs listés en §2.1
  ├── Activer just_audio_background (notifications)
  ├── Ajouter les boutons Shuffle et Repeat
  ├── Afficher un état vide sur Home et Playlist
  └── Supprimer les fichiers vides (son_item, tile_widget, music.dart, helper.dart)

Phase 2 — Fonctionnalités clés (moyen terme, ~1 mois)
  ├── Persistance de la session (Hive ou SharedPreferences)
  ├── Gestion de la vitesse de lecture
  ├── Mini-player persistant
  ├── Recherche dans la playlist
  └── Couleur dynamique extraite de la jaquette

Phase 3 — Enrichissement (long terme, ~2-3 mois)
  ├── Playlists multiples
  ├── Favoris
  ├── Égaliseur basique
  ├── Support FLAC / OGG / OPUS
  ├── Affichage des paroles LRC
  └── Widget d'écran d'accueil Android
```

---

## 6. Résumé

L'application **v-lecteur** dispose d'une base solide avec les dépendances audio les plus adaptées (`just_audio`, `audio_metadata_reader`) et d'une fonctionnalité originale et bien implémentée (boucle A-B). L'architecture singleton est simple et fonctionnelle pour une application de cette taille.

Les lacunes principales sont l'absence de persistance de la session, l'absence de modes de lecture (shuffle/repeat) et le fait que `just_audio_background` (notifications système) est déclaré dans les dépendances mais pas encore utilisé — c'est la priorité numéro 1 pour rendre l'application réellement utilisable au quotidien.

Sur le plan UI/UX, le design actuel est cohérent mais peu distinctif. L'ajout d'une couleur dynamique extraite de la pochette et d'un mini-player persistant transformerait significativement l'expérience utilisateur.

---

*Rapport généré automatiquement par analyse statique du code source Flutter.*
