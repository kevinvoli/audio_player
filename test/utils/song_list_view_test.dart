import 'package:audio_player/model/song.dart';
import 'package:audio_player/utils/song_list_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../factories/song_factory.dart';

void main() {
  final bohemian = buildSong(
    path: '/b.mp3',
    title: 'Bohemian Rhapsody',
    artist: 'Queen',
  );
  final aqualung = buildSong(
    path: '/a.mp3',
    title: 'Aqualung',
    artist: 'Jethro Tull',
  );
  final zebra = buildSong(path: '/z.mp3', title: 'Zebra', artist: 'Adele');
  final untitled = buildSong(path: '/n.mp3');
  final library = [bohemian, aqualung, zebra, untitled];

  List<String> pathsOf(List<Song> songs) => songs.map((s) => s.path).toList();

  group('filterAndSortSongs', () {
    test('sans critère : même contenu et ordre, nouvelle liste', () {
      final result = filterAndSortSongs(library);
      expect(result, library);
      expect(result, isNot(same(library)));
    });

    test("ne modifie pas la liste d'entrée", () {
      final input = List<Song>.of(library);
      filterAndSortSongs(
        input,
        query: 'a',
        favoritesOnly: true,
        favorites: {'/a.mp3'},
        sortMode: SortMode.byTitle,
      );
      expect(input, library);
    });

    test('liste vide : liste vide', () {
      expect(filterAndSortSongs(const [], query: 'x'), isEmpty);
    });

    group('recherche', () {
      test('sur le titre, insensible à la casse', () {
        expect(filterAndSortSongs(library, query: 'BOHEMIAN'), [bohemian]);
      });

      test("sur l'artiste, insensible à la casse", () {
        expect(filterAndSortSongs(library, query: 'jethro'), [aqualung]);
      });

      test('correspondance partielle au milieu du mot', () {
        expect(filterAndSortSongs(library, query: 'hapso'), [bohemian]);
      });

      test('titre et artiste null : jamais retenu par une recherche', () {
        expect(
          filterAndSortSongs(library, query: 'a'),
          isNot(contains(untitled)),
        );
      });

      test('sans titre : trouvé par son nom de fichier', () {
        final song = buildSong(path: '/musique/Mon Fichier.mp3');
        expect(filterAndSortSongs([song, zebra], query: 'FICHIER'), [song]);
      });

      test("sans titre : l'extension n'est pas cherchée", () {
        final song = buildSong(path: '/musique/morceau.flac');
        expect(filterAndSortSongs([song], query: 'flac'), isEmpty);
      });

      test('aucun résultat : liste vide', () {
        expect(filterAndSortSongs(library, query: 'introuvable'), isEmpty);
      });

      test('requête vide : pas de filtre', () {
        expect(filterAndSortSongs(library, query: ''), library);
      });

      test('requête espace : seuls titres/artistes contenant un espace', () {
        expect(pathsOf(filterAndSortSongs(library, query: ' ')), [
          '/b.mp3',
          '/a.mp3',
        ]);
      });
    });

    group('favoris', () {
      test('ne garde que les chemins favoris', () {
        expect(
          filterAndSortSongs(
            library,
            favoritesOnly: true,
            favorites: {'/z.mp3', '/n.mp3'},
          ),
          [zebra, untitled],
        );
      });

      test('favoritesOnly sans favoris : liste vide', () {
        expect(filterAndSortSongs(library, favoritesOnly: true), isEmpty);
      });

      test('favoris ignorés si favoritesOnly est faux', () {
        expect(filterAndSortSongs(library, favorites: {'/z.mp3'}), library);
      });

      test('combiné à la recherche : intersection', () {
        expect(
          filterAndSortSongs(
            library,
            favoritesOnly: true,
            favorites: {'/b.mp3', '/a.mp3'},
            query: 'queen',
          ),
          [bohemian],
        );
      });
    });

    group('tri', () {
      test('byDefault : ordre conservé', () {
        expect(
          filterAndSortSongs(library, sortMode: SortMode.byDefault),
          library,
        );
      });

      test('byTitle : ordre alphabétique sur le titre affiché', () {
        expect(
          pathsOf(filterAndSortSongs(library, sortMode: SortMode.byTitle)),
          ['/a.mp3', '/b.mp3', '/z.mp3', '/n.mp3'],
        );
      });

      test(
        'byTitle : un morceau sans titre est trié selon son nom de fichier',
        () {
          final song = buildSong(path: '/musique/Baobab.mp3');
          expect(
            filterAndSortSongs([
              zebra,
              song,
              aqualung,
            ], sortMode: SortMode.byTitle),
            [aqualung, song, zebra],
          );
        },
      );

      test('byArtist : ordre alphabétique, sans artiste en premier', () {
        expect(
          pathsOf(filterAndSortSongs(library, sortMode: SortMode.byArtist)),
          ['/n.mp3', '/z.mp3', '/a.mp3', '/b.mp3'],
        );
      });

      test('tri appliqué après le filtre', () {
        expect(
          filterAndSortSongs(library, query: 'a', sortMode: SortMode.byTitle),
          [aqualung, bohemian, zebra],
        );
      });
    });

    test('idempotent : refiltrer le résultat ne change rien', () {
      final once = filterAndSortSongs(
        library,
        query: 'a',
        sortMode: SortMode.byArtist,
      );
      final twice = filterAndSortSongs(
        once,
        query: 'a',
        sortMode: SortMode.byArtist,
      );
      expect(twice, once);
    });
  });

  group('tri stable (nombreux ex-aequo)', () {
    final big = List<Song>.generate(
      240,
      (i) => buildSong(
        path: '/musique/t$i.mp3',
        title: i % 3 == 0 ? null : 'Titre ${i % 4}',
        artist: i % 5 == 0 ? null : 'Artiste ${i % 3}',
      ),
    );

    for (final mode in [SortMode.byTitle, SortMode.byArtist]) {
      group(mode.name, () {
        test("ex-aequo conservés dans leur ordre d'origine", () {
          final sorted = filterAndSortSongs(big, sortMode: mode);
          String key(Song s) =>
              mode == SortMode.byTitle ? s.displayTitle : (s.artist ?? '');
          final position = {for (var i = 0; i < big.length; i++) big[i]: i};
          for (var i = 1; i < sorted.length; i++) {
            final cmp = key(sorted[i - 1]).compareTo(key(sorted[i]));
            expect(cmp <= 0, isTrue);
            if (cmp == 0) {
              expect(position[sorted[i - 1]]! < position[sorted[i]]!, isTrue);
            }
          }
        });

        test("trier une liste déjà triée ne change pas l'ordre", () {
          final once = filterAndSortSongs(big, sortMode: mode);
          final twice = filterAndSortSongs(once, sortMode: mode);
          expect(sameSongOrder(twice, once), isTrue);
        });

        test('resolvePlayAction sur une file déjà triée : SeekTo', () {
          final queue = filterAndSortSongs(big, sortMode: mode);
          final tapped = queue[137];
          final action = resolvePlayAction(
            queue: queue,
            tapped: tapped,
            sortMode: mode,
          );
          expect(action, isA<SeekTo>());
          expect((action as SeekTo).queueIndex, 137);
        });

        test('liste affichée et liste chargée : même ordre relatif', () {
          final displayed = filterAndSortSongs(
            big,
            query: 'titre',
            sortMode: mode,
          );
          final loaded =
              (resolvePlayAction(
                        queue: big,
                        tapped: displayed.first,
                        sortMode: mode,
                      )
                      as LoadOrdered)
                  .songs;
          final displayedSet = displayed.toSet();
          expect(
            sameSongOrder(
              loaded.where(displayedSet.contains).toList(),
              displayed,
            ),
            isTrue,
          );
        });
      });
    }
  });

  group('byAlbum', () {
    Song track(String id, {String? album, int? track, String? title}) =>
        buildSong(
          path: '/$id.mp3',
          title: title ?? id,
          album: album,
          trackNumber: track,
        );

    List<String> sorted(List<Song> songs) => pathsOf(
      filterAndSortSongs(songs, sortMode: SortMode.byAlbum),
    ).map((p) => p.substring(1, p.length - 4)).toList();

    test('albums par ordre alphabétique, casse ignorée', () {
      final songs = [
        track('z', album: 'Zèbre'),
        track('b', album: 'bleu'),
        track('a', album: 'Abbey'),
      ];
      expect(sorted(songs), ['a', 'b', 'z']);
    });

    test('albums absents (null, vide ou blanc) en dernier', () {
      final songs = [
        track('none'),
        track('empty', album: ''),
        track('x', album: 'Zulu'),
        track('blank', album: '   '),
        track('a', album: 'Alpha'),
      ];
      expect(sorted(songs), ['a', 'x', 'blank', 'empty', 'none']);
    });

    test('dans un album : numéro de piste, piste inconnue en dernier', () {
      final songs = [
        track('t3', album: 'A', track: 3),
        track('none', album: 'A'),
        track('t1', album: 'A', track: 1),
        track('t2', album: 'A', track: 2),
      ];
      expect(sorted(songs), ['t1', 't2', 't3', 'none']);
    });

    test('même album et même piste : titre', () {
      final songs = [
        track('b', album: 'A', track: 1, title: 'Beta'),
        track('a', album: 'A', track: 1, title: 'alpha'),
      ];
      expect(sorted(songs), ['a', 'b']);
    });

    test('sans album : numéro de piste ignoré, tri par titre', () {
      final songs = [
        track('b', track: 1, title: 'Beta'),
        track('a', track: 9, title: 'Alpha'),
      ];
      expect(sorted(songs), ['a', 'b']);
    });

    test("ex-aequo complets : ordre d'origine conservé", () {
      final songs = [
        for (var i = 0; i < 50; i++)
          track('s$i', album: 'A', track: 1, title: 'Même titre'),
      ];
      expect(sorted(songs), [for (var i = 0; i < 50; i++) 's$i']);
    });

    test('idempotent', () {
      final songs = [
        track('t2', album: 'B', track: 2),
        track('t1', album: 'B', track: 1),
        track('n'),
        track('a', album: 'A'),
      ];
      final once = filterAndSortSongs(songs, sortMode: SortMode.byAlbum);
      expect(filterAndSortSongs(once, sortMode: SortMode.byAlbum), once);
    });

    test("resolvePlayAction : file rechargée dans l'ordre des albums", () {
      final songs = [
        track('t2', album: 'B', track: 2),
        track('t1', album: 'B', track: 1),
        track('a', album: 'A'),
      ];
      final action = resolvePlayAction(
        queue: songs,
        tapped: songs[0],
        sortMode: SortMode.byAlbum,
      );
      final load = action as LoadOrdered;
      expect(pathsOf(load.songs), ['/a.mp3', '/t1.mp3', '/t2.mp3']);
      expect(load.songs[load.initialIndex], songs[0]);
    });

    test('resolvePlayAction : file déjà dans cet ordre, SeekTo', () {
      final queue = [
        track('a', album: 'A'),
        track('t1', album: 'B', track: 1),
        track('t2', album: 'B', track: 2),
      ];
      final action = resolvePlayAction(
        queue: queue,
        tapped: queue[2],
        sortMode: SortMode.byAlbum,
      );
      expect((action as SeekTo).queueIndex, 2);
    });
  });

  group('sameSongOrder', () {
    test('mêmes instances, même ordre : true', () {
      expect(sameSongOrder([bohemian, aqualung], [bohemian, aqualung]), isTrue);
    });

    test('deux listes vides : true', () {
      expect(sameSongOrder(const [], const []), isTrue);
    });

    test('ordre différent : false', () {
      expect(
        sameSongOrder([aqualung, bohemian], [bohemian, aqualung]),
        isFalse,
      );
    });

    test('longueurs différentes : false', () {
      expect(sameSongOrder([bohemian], [bohemian, aqualung]), isFalse);
      expect(sameSongOrder([bohemian, aqualung], [bohemian]), isFalse);
    });

    test('même contenu mais instances distinctes : false (identité)', () {
      final copy = buildSong(
        path: bohemian.path,
        title: bohemian.title,
        artist: bohemian.artist,
      );
      expect(sameSongOrder([copy], [bohemian]), isFalse);
    });

    test('résultat de filterAndSortSongs sans critère : true', () {
      expect(sameSongOrder(filterAndSortSongs(library), library), isTrue);
    });

    test('résultat filtré : false', () {
      expect(
        sameSongOrder(filterAndSortSongs(library, query: 'queen'), library),
        isFalse,
      );
    });
  });

  group('queueIndexByPath', () {
    test('file vide : table vide', () {
      expect(queueIndexByPath(const []), isEmpty);
    });

    test("associe chaque chemin à son index d'origine", () {
      expect(queueIndexByPath(library), {
        '/b.mp3': 0,
        '/a.mp3': 1,
        '/z.mp3': 2,
        '/n.mp3': 3,
      });
    });

    test('chemin dupliqué : première occurrence indexée', () {
      final copy = buildSong(path: '/a.mp3', title: 'Aqualung bis');
      expect(queueIndexByPath([bohemian, aqualung, copy, aqualung]), {
        '/b.mp3': 0,
        '/a.mp3': 1,
      });
    });
  });

  group('indexInQueue', () {
    test('instance présente : index lu dans la table', () {
      expect(indexInQueue(library, queueIndexByPath(library), zebra), 2);
    });

    test('chemin absent : -1', () {
      final stranger = buildSong(path: '/inconnu.mp3');
      expect(indexInQueue(library, queueIndexByPath(library), stranger), -1);
    });

    test('instance distincte au chemin dupliqué : son propre index', () {
      final copy = buildSong(path: '/a.mp3');
      final queue = [bohemian, aqualung, copy];
      final table = queueIndexByPath(queue);
      expect(indexInQueue(queue, table, aqualung), 1);
      expect(indexInQueue(queue, table, copy), 2);
    });

    test("même chemin mais autre instance que celles de la file : -1", () {
      final other = buildSong(path: '/a.mp3');
      expect(indexInQueue(library, queueIndexByPath(library), other), -1);
    });
  });

  group('indexOfSongOrPath', () {
    final first = buildSong(path: '/x.mp3', title: 'X1');
    final second = buildSong(path: '/x.mp3', title: 'X2');
    final other = buildSong(path: '/y.mp3', title: 'Y');

    test('instance présente : son index', () {
      expect(indexOfSongOrPath([other, first, second], first), 1);
    });

    test('chemin dupliqué : la seconde instance garde son propre index', () {
      expect(indexOfSongOrPath([first, second], second), 1);
    });

    test('autre instance du même chemin : première occurrence', () {
      final reloaded = buildSong(path: '/x.mp3', title: 'X rechargé');

      expect(indexOfSongOrPath([other, first, second], reloaded), 1);
    });

    test("l'identité l'emporte sur une occurrence antérieure du chemin", () {
      expect(indexOfSongOrPath([first, other, second], second), 2);
    });

    test('absent ou liste vide : -1', () {
      expect(indexOfSongOrPath([first, second], other), -1);
      expect(indexOfSongOrPath(const [], first), -1);
    });
  });

  group('QueueIndexCache', () {
    test('même liste : table réutilisée', () {
      final cache = QueueIndexCache();
      expect(cache.of(library), same(cache.of(library)));
    });

    test('nouvelle liste de même contenu : table recalculée', () {
      final cache = QueueIndexCache();
      final first = cache.of(library);
      expect(cache.of(List<Song>.unmodifiable(library)), isNot(same(first)));
    });

    test('file modifiée : index à jour', () {
      final cache = QueueIndexCache();
      cache.of(library);
      final shorter = List<Song>.unmodifiable([aqualung, zebra]);
      expect(cache.of(shorter), {'/a.mp3': 0, '/z.mp3': 1});
    });
  });

  group('resolvePlayAction', () {
    test('table fournie : même résultat que sans table', () {
      final action = resolvePlayAction(
        queue: library,
        tapped: untitled,
        sortMode: SortMode.byDefault,
        queueIndex: queueIndexByPath(library),
      );
      expect((action as SeekTo).queueIndex, 3);
    });

    test('chemin dupliqué dans la file : SeekTo sur la bonne occurrence', () {
      final copy = buildSong(path: '/b.mp3', title: 'Bohemian Rhapsody');
      final queue = [bohemian, aqualung, copy];
      final action = resolvePlayAction(
        queue: queue,
        tapped: copy,
        sortMode: SortMode.byDefault,
        queueIndex: queueIndexByPath(queue),
      );
      expect((action as SeekTo).queueIndex, 2);
    });

    test("ordre par défaut : SeekTo sur l'index dans la file", () {
      final action = resolvePlayAction(
        queue: library,
        tapped: zebra,
        sortMode: SortMode.byDefault,
      );
      expect(action, isA<SeekTo>());
      expect((action as SeekTo).queueIndex, 2);
    });

    test('tri par titre : LoadOrdered de toute la bibliothèque triée', () {
      final action = resolvePlayAction(
        queue: library,
        tapped: zebra,
        sortMode: SortMode.byTitle,
      );
      expect(action, isA<LoadOrdered>());
      final load = action as LoadOrdered;
      expect(pathsOf(load.songs), ['/a.mp3', '/b.mp3', '/z.mp3', '/n.mp3']);
      expect(load.songs, hasLength(library.length));
      expect(load.songs[load.initialIndex], zebra);
    });

    test('tri déjà conforme à la file : SeekTo', () {
      final sorted = filterAndSortSongs(library, sortMode: SortMode.byTitle);
      final action = resolvePlayAction(
        queue: sorted,
        tapped: bohemian,
        sortMode: SortMode.byTitle,
      );
      expect(action, isA<SeekTo>());
      expect((action as SeekTo).queueIndex, sorted.indexOf(bohemian));
    });

    test('un morceau affiché par un filtre ne réduit jamais la file', () {
      final shown = filterAndSortSongs(library, query: 'queen');
      expect(shown, [bohemian]);

      final action = resolvePlayAction(
        queue: library,
        tapped: shown.single,
        sortMode: SortMode.byDefault,
      );

      expect(action, isA<SeekTo>());
      expect((action as SeekTo).queueIndex, 0);
    });

    test('filtre favoris + tri : toute la file est rechargée', () {
      final shown = filterAndSortSongs(
        library,
        favoritesOnly: true,
        favorites: {'/z.mp3'},
        sortMode: SortMode.byArtist,
      );
      expect(shown, [zebra]);

      final action = resolvePlayAction(
        queue: library,
        tapped: shown.single,
        sortMode: SortMode.byArtist,
      );

      final load = action as LoadOrdered;
      expect(load.songs, hasLength(library.length));
      expect(load.songs.toSet(), library.toSet());
      expect(load.songs[load.initialIndex], zebra);
    });
  });
}
