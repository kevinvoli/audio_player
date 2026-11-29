import 'package:audio_player/model/song.dart';
import 'package:just_audio/just_audio.dart';

AudioSource toAudioSource(Song song) => AudioSource.uri(Uri.file(song.path));
