# 06 — UX, UI et accessibilité

## 1. Objectif
Un thème teal cohérent, en clair comme en sombre, sans aucune couleur codée en dur. La lecture se fait dans un lecteur plein écran ouvert depuis le mini-player (animation Hero, fermeture par glissement), avec une disposition qui s'adapte à l'écran et à l'orientation. L'app doit être utilisable avec TalkBack et VoiceOver. Ce plan termine aussi les restes UX du plan initial.

## 2. Problèmes traités
- **Audit 14** : contrôles principaux sans nom.
  - `lib/widget/payer_controls.dart:31-46` ;
  - `lib/widget/mini_player_widget.dart:23` (`GestureDetector` nu) et `:115-137` ;
  - boutons A-B distingués par la seule couleur : `lib/widget/progress_bar_widget.dart:135-161` ;
  - Slider sans sémantique : `:62`.
- **Audit 15** : texte blanc, jusqu'à `white38`, sur un dégradé issu de la pochette. `lib/pages/home_page.dart:197-204,295-297,363-371`.
- **Audit 32** : Home trop dense et débordements.
  - trois rangées de contrôles, jaquette de 200 px fixe : `home_page.dart:308-381` ;
  - titre sans `maxLines` : `:363` ;
  - artiste vide : `lib/pages/play_list_page.dart:349`, `lib/pages/playlist_detail_page.dart:134`.
- **Audit 33** : navigation.
  - bouton « Thème » déguisé en onglet : `lib/widget/nav_bar_widget.dart:61-79` ;
  - Retour quitte l'app depuis n'importe quel onglet ;
  - le bouton flottant recouvre le mini-player.
- **Audit 34** : `purpleAccent`, `amberAccent`, `greenAccent`, `Colors.red`, `white*`, `black` et `deepPurple` codés en dur, alors que le thème est teal (`lib/main.dart:31-41`). La Home ignore le thème clair.
- **Audit 35** : accessibilité.
  - cibles tactiles sous 48 dp : `play_list_page.dart:358`, `mini_player_widget.dart:120-137` ;
  - favori sans état sémantique : `play_list_page.dart:356` ;
  - paroles accessibles uniquement par geste : `home_page.dart:316` ;
  - animations qui ignorent `disableAnimations` : `home_page.dart:61`, `lib/widget/pulsing_bars_widget.dart` ;
  - tailles fixes : `home_page.dart:286`, `lib/pages/equalizer_page.dart:143` ;
  - égaliseur : Switch sans libellé (`:95`) et `AbsorbPointer` (`:195`).
- **Restes du plan initial** :
  - 1.4 : bouton « Choisir un dossier » dans l'état vide (`play_list_page.dart:157-177`) ;
  - 2.5 : Retour qui vide la recherche ;
  - 2.6 : tri par album ;
  - 3.3 : bouton Paroles ;
  - 3.7 : `PageTransitionsTheme` et animation Hero.

## 3. Décisions prises

### D1. Couleur principale : teal
- Une seule source : `ColorScheme.fromSeed(seedColor: Colors.teal)`, en `Brightness.light` et en `Brightness.dark`.
- Toutes les couleurs codées en dur en sont dérivées :

| Usage actuel | Remplacement |
|---|---|
| `purpleAccent` (accent du lecteur, slider, aléatoire et répétition actifs, barres pulsantes) | `colorScheme.primary` |
| `amberAccent` (minuterie active) | `colorScheme.secondary` |
| `greenAccent` et rouge des marqueurs A-B | `colorScheme.tertiary` (A) et `colorScheme.onTertiaryContainer` (B ; `tertiaryContainer` donnait un contraste de 1:1 en thème clair), avec en plus les libellés « A » et « B » |
| `Colors.red` (fond de suppression, cœur de favori) | `colorScheme.error` / `onError`, `colorScheme.primary` pour le cœur |
| `white*` et `black` sur le dégradé | `onArtworkColor(bg)` (étape 3) |
| `grey.shade400` et `grey.shade600` | `colorScheme.onSurfaceVariant` / `outline` |
| `deepPurple`, couleur dominante de repli | `colorScheme.primaryContainer` |

### D2. Navigation : lecteur plein écran en route
- **Avant** : 4 destinations (Home = lecteur, Playlist, Playlists, faux onglet Thème).
- **Après** :
  - `NavigationBar` à **2 onglets** : « Bibliothèque » (ex-`play_list_page.dart` : morceaux, recherche, tri, favoris) et « Playlists » (ex-`playlists_page.dart`) ;
  - l'app démarre sur Bibliothèque, ce qui préserve l'intention du plan 1.2 ;
  - le thème passe dans l'AppBar (menu « ⋮ » : Clair / Sombre / Système).
- **Mini-player** : affiché au-dessus de la `NavigationBar` sur **les deux onglets** dès que la file n'est pas vide. La condition de `nav_bar_widget.dart:28-29` devient `queue.isNotEmpty`. Un appui ou un glissement vers le haut ouvre le lecteur.
- **Lecteur plein écran** : `lib/pages/player_screen.dart` (`PlayerScreen`) reprend le contenu de `home_page.dart`. Il s'ouvre par `Navigator.push(PlayerRoute())`. On le ferme avec le bouton Retour, un bouton chevron « Fermer le lecteur » ou un glissement vers le bas.
- **Suppressions** :
  - `home_page.dart` et son état vide « Aller à la Playlist » disparaissent (c'est la Bibliothèque qui a un état vide) ;
  - le callback `onGoToPlaylist` (`nav_bar_widget.dart:20`) disparaît ;
  - `MiniPlayerWidget.onTap` ouvre la route au lieu de changer d'onglet (`nav_bar_widget.dart:42`).
- **Égaliseur** : ouvert depuis la feuille « Options » du lecteur.
- **Impact sur `nav_bar_widget.dart`** :
  - `_pages` passe à 2 entrées, la destination Thème est supprimée (`:61-79`) ainsi que le ternaire `:44` ;
  - un `PopScope` ramène à l'onglet 0 avant de quitter l'app ;
  - la marge basse du bouton flottant de la Bibliothèque est égale à la hauteur du mini-player.
- **Impact sur le plan 01** :
  - l'`IndexedStack` (étape 1) reste utile, car il conserve la recherche, le tri et le défilement de la Bibliothèque et des Playlists ;
  - le `TickerMode` / `isActive` prévu pour la Home devient inutile une fois 06 livré ;
  - les étapes 2 et 3 (minuterie et boucle A-B dans le service) deviennent **indispensables** : `PlayerScreen` est détruit à chaque fermeture de la route.

### D3. Disposition du lecteur plein écran
- **Portrait**, de haut en bas :
  1. en-tête : `[chevron Fermer · « En cours de lecture » · bouton Options]` ;
  2. jaquette carrée, de côté `min(largeur - 48, hauteur disponible × 0,45)` (`LayoutBuilder`) ;
  3. titre et artiste, chacun en `maxLines: 1` avec ellipse, et bouton favori ;
  4. barre de progression avec les temps et les marqueurs A-B ;
  5. **rangée principale** `[aléatoire · précédent · lecture/pause (72 dp) · suivant · répéter]` ;
  6. rangée secondaire légère `[Paroles]` (visible si des paroles existent ; la file d'attente de 08 viendra ici).
- **Paysage** : deux colonnes. À gauche, la jaquette (environ 40 % de la largeur), remplacée par les paroles quand elles sont affichées. À droite, les points 3 à 6.
- **Feuille « Options »** (`PlaybackOptionsSheet`), en 4 sections :
  - Vitesse : choix de 0,5× à 2× ;
  - Minuterie : durées, temps restant, annuler ;
  - Boucle A-B : boutons « A », « B », « Effacer », et le texte « A 01:23 – B 02:10 » ;
  - Égaliseur : ligne qui ouvre `EqualizerPage`, sur Android uniquement.
  Le bouton Options porte un badge quand une minuterie, une boucle ou une vitesse différente de 1× est active.
- **Paroles** : le bouton explicite s'ajoute au geste d'appui sur la jaquette, qui est conservé.
- **Rotation de la jaquette** : la rotation continue (`home_page.dart:43-61`) est **retirée**. Elle gêne le vol Hero et pose un problème d'accessibilité (inconfort vestibulaire). Choix confirmé par l'utilisateur.

### D4. Animations
- **Hero** : `Hero(tag: 'current-artwork')` sur la vignette du mini-player et sur la grande jaquette. Le tag est constant : il n'y a qu'un mini-player.
- **`PlayerRoute`** : `PageRouteBuilder` qui glisse de bas en haut (300 ms, `Curves.easeOutCubic`). Pendant un glissement vers le bas, l'écran suit le doigt et se ferme au-delà de 25 % de la hauteur ou au-delà d'une vitesse seuil.
- **Autres routes** (détail d'une playlist, égaliseur) : `PageTransitionsTheme` défini dans `AppTheme`, avec `ZoomPageTransitionsBuilder` sur Android (ou le builder par défaut du Flutter stable retenu dans 07-A) et `CupertinoPageTransitionsBuilder` sur iOS.
- **Animations réduites** : si `MediaQuery.disableAnimationsOf(context)`, la route s'ouvre sans glissement (Hero instantané) et les barres pulsantes restent statiques.

## 4. Étapes
Trois PR successives : thème (étapes 1 à 3), accessibilité (4 à 7), navigation et lecteur (8 à 13).

1. **Thème** : créer `lib/theme/app_theme.dart` avec :
   - `AppTheme.light()` et `AppTheme.dark()` (graine teal) ;
   - `ThemeExtension<PlayerColors>` (`loopStart`, `loopEnd`, `timerActive`), dérivée du `colorScheme` ;
   - le `pageTransitionsTheme` de D4.
   `main.dart` utilise `AppTheme`.
2. **Couleurs** : appliquer le tableau D1 dans tous les fichiers de `lib/widget/` et `lib/pages/`. La valeur par défaut `color = Colors.purpleAccent` de `PulsingBarsWidget` (`pulsing_bars_widget.dart:6`) est remplacée par une lecture du thème. Ensuite, `grep "Colors\."` ne doit plus rien trouver d'autre que `Colors.transparent` et `Colors.teal` (graine).
3. **Contraste sur pochette** :
   - `Color onArtworkColor(Color bg)`, basé sur `ThemeData.estimateBrightnessForColor` ;
   - dégradé de la couleur dominante (plan 2.3) mélangé à `colorScheme.surface`, avec un voile sous le texte ;
   - opacité d'au moins 0,7 et aucune police sous 12 px.
4. **Boutons accessibles** : utiliser partout le `PlayerIconButton` de 03, avec tooltip obligatoire et 48 dp minimum :
   - « Lecture » / « Pause » / « Rejouer », « Morceau précédent », « Morceau suivant », « Lecture aléatoire », « Répétition » ;
   - « Point A », « Point B », « Effacer la boucle » ;
   - favori avec `Semantics(toggled:)` ;
   - « Fermer le lecteur », « Options de lecture » ;
   - supprimer les `constraints` à 32, 36 et 40 px.
5. **Sémantique** :
   - mini-player : `Material` + `InkWell` + `Semantics(button: true, label: 'Ouvrir le lecteur : <titre>')` ;
   - Slider : `semanticFormatterCallback` qui annonce « 1:23 sur 3:45 » ;
   - `ArtworkThumbnail` : `excludeFromSemantics` dans les listes, `semanticLabel` dans le lecteur ;
   - icônes décoratives : `ExcludeSemantics` ;
   - égaliseur : `SwitchListTile`, sliders de bandes avec `label` et `semanticFormatterCallback`, suppression d'`AbsorbPointer` et d'`Opacity` (`equalizer_page.dart:195`) ;
   - ajouter `CustomSemanticsAction` « Fermer le lecteur » en alternative au glissement.
6. **Animations réduites** : appliquer D4 (dernier point) dans `PlayerRoute` et `PulsingBarsWidget`.
7. **Taille du texte** : remplacer les hauteurs et largeurs fixes (`home_page.dart:286`, `equalizer_page.dart:143` et ses `SizedBox(width: 52)`) par des `ConstrainedBox(minHeight:)`. Tester avec un facteur de texte de 2,0.
8. **Lecteur plein écran** : créer `lib/pages/player_screen.dart` à partir de `home_page.dart`, selon D3. Il réutilise `LyricsView` et `DominantColorController` (extraits dans 03), mais pas `RotatingArtwork`, qui est supprimé. Supprimer `home_page.dart`.
9. **Route et Hero** : créer `lib/widget/player_route.dart` (`PlayerRoute extends PageRouteBuilder`) avec la transition et la fermeture par glissement de D4. Ajouter le `Hero` dans `MiniPlayerWidget` et dans `PlayerScreen`.
10. **Feuille Options** : créer `lib/widget/playback_options_sheet.dart` (`PlaybackOptionsSheet`). Elle reprend `SpeedControlWidget`, `SleepTimerWidget` et les boutons A-B de `ProgressBar`, transformés en sections. Le badge s'appuie sur les notifiers du service (01).
11. **NavBar** (`nav_bar_widget.dart`) : appliquer D2 (2 onglets, mini-player sur les deux, `PopScope`, menu thème dans l'AppBar avec `ThemeMode.system` via le `theme_controller` de 03, marge du bouton flottant).
12. **Bibliothèque** (ex-`play_list_page.dart`) :
    - `EmptyState` avec l'action « Choisir un dossier » (1.4) ;
    - `PopScope` qui vide la recherche (2.5) ;
    - `SortMode.byAlbum` (2.6) ;
    - « Artiste inconnu » (`:349`, et `playlist_detail_page.dart:134`) ;
    - bouton « Effacer les filtres » dans l'état « Aucun résultat » ;
    - menu « ⋮ » par `SongTile` (Ajouter à une playlist, Favori, Retirer) comme alternative accessible au glissement et à l'appui long.
13. **Renommages** : renommer `play_list_page.dart` en `library_page.dart` (`LibraryPage`) dans un commit séparé.

## 5. Critères de validation
- **Navigation** :
  - au démarrage, l'onglet Bibliothèque s'affiche ;
  - le mini-player est visible sur les deux onglets dès qu'un morceau est chargé ;
  - un appui sur le mini-player ouvre le lecteur avec le vol Hero de la jaquette ;
  - Retour, le chevron et le glissement vers le bas ferment le lecteur ;
  - Retour depuis l'onglet Playlists ramène à Bibliothèque, puis quitte l'app.
- **État conservé** : minuterie et boucle A-B posées, lecteur fermé puis rouvert ; elles sont toujours actives et le badge Options est affiché.
- **Accessibilité** : TalkBack et VoiceOver sur un parcours complet (charger un dossier, ouvrir le lecteur, mettre en pause, poser A et B, ajouter aux favoris, ouvrir l'égaliseur, fermer le lecteur), sans aucun bouton « sans libellé ».
- **Tests de widgets** : `meetsGuideline(androidTapTargetGuideline)`, `labeledTapTargetGuideline` et `textContrastGuideline` sur le lecteur, la Bibliothèque et le mini-player (voir 07-B).
- **Mise en page** : écran de 360×640 en portrait et en paysage (deux colonnes), facteur de texte à 2,0 : aucun débordement.
- **Thème** :
  - thème clair et thème sombre, aucune trace de violet ou d'ambre ;
  - `grep "Colors\."` limité à `transparent` et `teal` ;
  - pochette blanche ou jaune : contraste du titre d'au moins 4,5:1.
- **Animations** : « Supprimer les animations » activé dans le système, la route s'ouvre sans animation et rien ne pulse.

## 6. Risques et points d'attention
- **Conflits de gestes dans le lecteur** :
  - glissement vertical (fermeture) contre défilement des paroles et Slider : n'activer la fermeture par glissement que sur l'en-tête et la jaquette, jamais sur `LyricsView` ni sur la barre de progression ;
  - le glissement horizontal sur la jaquette (changement de piste) reste compatible.
- **Hero et jaquette asynchrone** : si `ArtworkThumbnail` charge ses octets à la demande (05), les deux extrémités doivent lire le même cache, sinon le vol se fait sur le placeholder. Faire 05 avant 06, ou prévoir un `flightShuttleBuilder`.
- **Plans impactés par la navigation** :
  - 03 : l'étape 11 extrait `LyricsView` et `DominantColorController` pour `PlayerScreen`, et `RotatingArtwork` devient inutile ;
  - 05 : l'étape 8 (arrêter la rotation hors écran) est sans objet ;
  - 08 : `QueueSheet` s'ouvre depuis le mini-player et `PlayerScreen` ;
  - 07-B : le test de fumée de `NavBarWidget` porte sur 2 onglets et l'ouverture de la route.
- **Changement d'habitude pour l'utilisateur** : le lecteur n'est plus un onglet, d'où l'importance de la découvrabilité du mini-player (glissement vers le haut et appui).
- **Ordre de travail** : ne pas faire travailler designer et développeur frontend en parallèle sur `player_screen.dart`, `mini_player_widget.dart` et `nav_bar_widget.dart`. Les séquencer dans l'ordre des 3 PR.

## 7. Taille et dépendances
- **Taille : L**, en 3 PR.
- **Dépend de** :
  - 01 : étapes 2 et 3 indispensables, et `IndexedStack` ;
  - 03 : `PlayerIconButton`, `SongTile`, `EmptyState`, `ArtworkThumbnail`, `LyricsView`, `DominantColorController`, `theme_controller` ;
  - 05 : conseillé avant, pour le cache de jaquettes et le Hero.
- **Bloque** : 08 (menu « ⋮ », point d'entrée de `QueueSheet`) et les tests d'accessibilité et de navigation de 07-B.
