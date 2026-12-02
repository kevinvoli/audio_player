import 'package:audio_player/learning/models/content_profile.dart';

const undefinedLevelLabel = 'Non défini';

const contentLanguageLabels = <String, String>{
  'en': 'Anglais',
  'es': 'Espagnol',
  'de': 'Allemand',
  'it': 'Italien',
};

String languageLabel(String code) => contentLanguageLabels[code] ?? code;

String levelLabel(CefrLevel? level) => level?.label ?? undefinedLevelLabel;

String kindLabel(ContentKind kind) => switch (kind) {
  ContentKind.speech => 'Parole',
  ContentKind.music => 'Musique',
};
