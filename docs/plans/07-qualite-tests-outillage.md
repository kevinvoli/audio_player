# 07 — Qualité, tests et outillage

## 1. Objectif
Travailler sur un SDK Flutter stable et des dépendances à jour, dans un dépôt propre (lot A, à faire en premier). Puis verrouiller la qualité avec un lint strict et des tests automatisés sur la logique critique (lot B, en fin de parcours).

## 2. Problèmes traités
- **Audit 29** : SDK du canal master (3.33-pre, Dart 3.9.0-172.0.dev), installé dans un dossier `C:\flutter_windows_3.16.0-stable` au nom trompeur. `pubspec.yaml` exige `sdk: ^3.9.0-172.0.dev`.
- **Audit 28** : dépendances.
  - `palette_generator` abandonné (retiré dans 05) ;
  - versions en retard : file_picker 8.3.7 (13.x disponible), permission_handler 11.4 (13.x), audio_session 0.1.25 (0.2.x), audio_metadata_reader 1.4.2 (1.8.1), just_audio 0.10.5 (0.10.6), flutter_lints 5 (6) ;
  - `cupertino_icons` inutilisé.
- **Audit 40** : `.claude/settings.local.json` versionné ; dossier vide `libdatabase/` à la racine.
- **Audit 16** : le seul test (`test/widget_test.dart:14-29`) est celui du compteur par défaut, et il échoue.
- **Audit 38** : `analysis_options.yaml` limité à `flutter_lints`. Types `dynamic` implicites : `lib/pages/home_page.dart:255,308-309`.

## 3. Étapes

### Lot A, avant 01
1. **SDK stable** :
   - installer Flutter stable dans un dossier correctement nommé, ou utiliser FVM avec un `.fvmrc` versionné ;
   - `pubspec.yaml` : `sdk: ^3.x.0`, aligné sur le Dart du stable ;
   - `flutter clean` puis `flutter pub get` ;
   - vérifier `flutter build apk` et `flutter build ios --no-codesign` (versions d'AGP, de Kotlin et de Gradle).
2. **Dépendances, une par commit, avec un test manuel rapide à chaque fois** :
   - audio_metadata_reader 1.8.x et just_audio 0.10.6 : mise à jour du lock uniquement ;
   - audio_session 0.2.x : relire le changelog de `AudioSessionConfiguration` ;
   - permission_handler 13 : `compileSdk` requis, nouvelles permissions ;
   - file_picker : dernière version compatible, vérifier que `getDirectoryPath` existe toujours ;
   - flutter_lints 6 ;
   - retirer `cupertino_icons`.
3. **Hygiène du dépôt** :
   - ajouter `.claude/settings.local.json` au `.gitignore` puis `git rm --cached .claude/settings.local.json` (à exécuter sur instruction explicite) ;
   - supprimer `libdatabase/` ;
   - déplacer `PLAN_IMPLEMENTATION.md` et `RAPPORT.md` dans `docs/` ;
   - mettre à jour `README.md` (version de Flutter, commandes).
4. **Test cassé** : supprimer `test/widget_test.dart`, qui sera remplacé dans le lot B.

### Lot B, après 03 (les tests peuvent commencer dès que 03 est terminé)
5. **Lint strict** (`analysis_options.yaml`) :
   - `analyzer.language` : `strict-casts`, `strict-inference`, `strict-raw-types` ;
   - règles : `unawaited_futures`, `discarded_futures`, `cancel_subscriptions`, `close_sinks`, `avoid_dynamic_calls`, `always_declare_return_types`, `prefer_const_constructors`, `prefer_final_locals`, `use_build_context_synchronously` ;
   - corriger toutes les alertes, notamment le typage `Song?` dans `home_page.dart:255,308-309`.
6. **Outillage de test** : ajouter `mocktail` et `sqflite_common_ffi` en `dev_dependencies`.
7. **Tests unitaires** :
   - `test/utils/lrc_parser_test.dart` : formats `[mm:ss.xx]`, `[mm:ss]`, horodatages multiples, lignes invalides ;
   - `test/utils/formatters_test.dart` : moins d'une minute, plus d'une heure ;
   - `test/services/persistence_service_test.dart` : `SharedPreferences.setMockInitialValues`, migration des anciennes clés, JSON corrompu ;
   - `test/database/playlist_dao_test.dart` : base en mémoire via ffi ; ajout sans doublon, positions contiguës après suppression, cascade, migration v1 vers v2 ;
   - `test/services/player_service_test.dart` : `AudioPlayer` simulé et injecté ; `loadQueue` persiste, `removeAt` avant ou sur la piste courante, état `completed`, restauration par chemin avec fichiers manquants, boucle A-B remise à zéro au changement de piste.
8. **Tests de widgets** :
   - `SongTile`, `EmptyState`, `PlayerControls` (icônes lecture, pause et rejouer) ;
   - test de fumée de `NavBarWidget` avec un service simulé ;
   - règles d'accessibilité (`androidTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline`) sur la Home et la Playlist.
9. **CI (optionnel)** : `.github/workflows/ci.yml` avec `flutter analyze` et `flutter test --coverage` sur chaque PR, si un dépôt distant GitHub est utilisé.

## 4. Critères de validation
- **Lot A** :
  - `flutter --version` indique le canal stable ;
  - `flutter pub outdated` ne montre plus de retard majeur non justifié ;
  - l'app se compile et se lance sur Android et iOS ;
  - `git ls-files .claude` ne contient ni `settings.local.json` ni `worktrees/` (seul `agent-memory/` peut être versionné).
- **Lot B** :
  - `flutter analyze` sans aucune alerte avec le lint strict ;
  - `flutter test` au vert ;
  - couverture d'au moins 70 % sur `lib/utils`, `lib/database` et `lib/services`.

## 5. Risques et points d'attention
- **Changement de SDK** : passer du canal master au stable peut faire reculer la version de Dart. Vérifier que le code n'utilise pas de fonctionnalité réservée au master. Mettre à jour Gradle, AGP et Kotlin si nécessaire.
- **file_picker** : passer de 8 à 13 implique plusieurs versions majeures. Lire les changelogs et retester la sélection de dossier sur Android 13+ (lien avec les risques de 02).
- **permission_handler 13** : le code de permissions est réécrit dans 02. Si 02 n'est pas encore fait, ne corriger ici que la compilation.
- **Lint strict** : il produit beaucoup d'alertes. Le faire après 03 pour ne pas corriger du code qui sera réécrit.
- **Tests de `PlayerService`** : ils exigent un service injectable, prévu dans 03.

## 6. Taille et dépendances
- **Taille** : lot A **M**, lot B **M**.
- **Lot A** : aucune dépendance ; bloque 01 (conseillé) et 02 (permission_handler).
- **Lot B** : dépend de 03, puis de 04 et 06 pour les tests correspondants.
