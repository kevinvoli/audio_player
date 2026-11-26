# Plans d'implémentation — index

Source : audit et suivi de `docs/PLAN_IMPLEMENTATION.md` du 2026-11-26. Les numéros « audit n » renvoient à cet audit, les numéros « plan x.y » à `docs/PLAN_IMPLEMENTATION.md`.

## Liste des plans

| Fichier | Sujet | Taille |
|---|---|---|
| [01-stabilite-bugs-critiques.md](01-stabilite-bugs-critiques.md) | Plantages, perte d'état, logique du lecteur | L |
| [02-arriere-plan-permissions.md](02-arriere-plan-permissions.md) | Lecture en arrière-plan, notification, permissions, release Android | L |
| [03-architecture-etat.md](03-architecture-etat.md) | État observable, `loadQueue`, `SongLoader`, `PlaylistService`, widgets partagés | L |
| [04-persistance-base-de-donnees.md](04-persistance-base-de-donnees.md) | Instantané de session, égaliseur persistant, intégrité SQLite | M |
| [05-performance.md](05-performance.md) | Isolates, jaquettes paresseuses, rebuilds, fuites | M |
| [06-ux-ui-accessibilite.md](06-ux-ui-accessibilite.md) | Thème teal, contrastes, accessibilité, lecteur plein écran en route (Hero), navigation à 2 onglets | L (3 PR) |
| [07-qualite-tests-outillage.md](07-qualite-tests-outillage.md) | Lot A : SDK, dépendances, hygiène. Lot B : lint strict, tests | A : M, B : M |
| [08-nouvelles-fonctionnalites.md](08-nouvelles-fonctionnalites.md) | File d'attente, réordonnancement, notifications d'erreur, minuterie avancée | M par fonctionnalité |

## Ordre d'exécution conseillé

1. **07-A** : outillage et dépendances. Changer de SDK après coup obligerait à tout retester.
2. **01** : bugs critiques.
3. **03** : architecture. Elle passe avant 02 pour éviter de modifier deux fois les 5 copies du chargement de file.
4. **02** : arrière-plan et permissions. Il ne reste qu'à enrichir `toAudioSource` avec un `MediaItem`.
5. **04** : persistance et base de données.
6. **05** : performance.
7. **06** : UX, UI et accessibilité.
8. **07-B** : lint strict et tests. On peut commencer les tests dès que 03 est terminé.
9. **08** : nouvelles fonctionnalités.

Si la lecture en arrière-plan est urgente, 02 peut passer juste après 01. Il faudra alors ajouter le `MediaItem` dans les 5 copies du chargement, puis les fusionner dans 03. La partie permissions de 02 (étapes 6 à 8) est indépendante et peut se faire à tout moment.

## Dépendances

```
07-A ──> 01 ──> 03 ──> 02 ──> 04
                 │      └───> 05 (cache de jaquettes partagé avec l'artUri)
                 ├──> 05
                 ├──> 06 (widgets partagés)
                 ├──> 07-B (service injectable pour les tests)
                 └──> 08
04 ──> 08 (réordonnancement des playlists)
01 ──> 06 (minuterie et boucle A-B dans le service : indispensables, le lecteur devient une route détruite à chaque fermeture)
01 ──> 08 (minuterie centralisée)
05 ──> 06 (conseillé : même cache de jaquettes pour le vol Hero)
06 ──> 08 (menu « ⋮ » des morceaux, accès à la file depuis le lecteur plein écran)
06 ──> 07-B (tests de navigation et d'accessibilité)
```

## Ajustements par rapport au découpage demandé

- **07 est coupé en deux lots.** Le lot A (SDK stable, dépendances, hygiène du dépôt, suppression du test cassé) passe en premier. Le lot B (lint strict et tests) passe à la fin, car il dépend du service rendu injectable dans 03.
- **Audit 3 et 17 restent dans 01** : ce sont des bugs de restauration critiques. 04 ne garde de la suite du plan 2.1 que l'instantané de session unifié et les réglages de lecture.
- **Paroles perdues à la restauration (plan 3.3)** : réglé dans 03 par `SongLoader`, et non dans 06.
- **Audit 37** : le scan récursif part dans 08, car c'est un changement fonctionnel. Les marqueurs A-B restent dans 01, avec la refonte de la boucle.
- **`toAudioSource(Song)`** est créé dans 03 et enrichi du `MediaItem` dans 02.
- **Favoris (plan 3.2)** : on garde shared_preferences, sans migration vers SQLite. Le cache mémoire est traité dans 01.
- **Décisions prises pour 06** :
  - couleur principale teal ;
  - le lecteur plein écran devient une route ouverte depuis le mini-player (Hero, fermeture par glissement vers le bas) ;
  - la navigation passe à 2 onglets (Bibliothèque, Playlists) ;
  - la rotation de la jaquette est retirée (confirmé par l'utilisateur).
  Conséquences sur les autres plans :
  - 01 : l'`IndexedStack` est conservé, mais le `TickerMode` de la Home devient inutile ;
  - 03 : l'étape 11 vise `player_screen.dart` ;
  - 05 : l'étape 8 est sans objet ;
  - 08 : la file d'attente s'ouvre depuis le mini-player et le lecteur.
  Le détail est dans la section 3 de 06.

## Règles communes

- Une PR par plan, voire par lot d'étapes pour 03 et 06. Aucun commit sans demande explicite.
- Chaque plan se termine par `flutter analyze` sans erreur et un test manuel sur appareil Android réel (et iOS pour 02).
