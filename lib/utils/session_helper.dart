import 'package:audio_session/audio_session.dart';

// La pause au débranchement du casque (becomingNoisy) est déjà gérée par
// just_audio : `AudioPlayer` est construit avec `handleInterruptions` à true.
Future<void> initAudioSession() async {
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());
}
