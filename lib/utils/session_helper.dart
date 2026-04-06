import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart' show AudioPlayer;

Future<void> initAudioSession(AudioPlayer player) async {
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());

  // Pause quand le casque est retiré
  session.becomingNoisyEventStream.listen((_) {
    player.pause();
  });

}
