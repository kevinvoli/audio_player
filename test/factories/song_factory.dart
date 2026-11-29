import 'package:audio_player/model/song.dart';

Song buildSong({
  String path = '/musique/a.mp3',
  String? title,
  String? artist,
}) => Song(path: path, title: title, artist: artist);

/// Morceaux `/musique/s0.mp3`, `/musique/s1.mp3`… avec titre `Titre i`.
List<Song> buildSongs(int count) => List.generate(
  count,
  (i) => buildSong(path: '/musique/s$i.mp3', title: 'Titre $i'),
);
