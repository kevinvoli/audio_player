import 'package:audio_player/learning/data/content_profile_dao.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:flutter/foundation.dart';

/// Incrémenté après chaque écriture de profil : les vues qui listent les
/// profils se rechargent à ce signal.
final contentProfilesRevision = ValueNotifier<int>(0);

Future<void> saveContentProfile(ContentProfile profile) async {
  await ContentProfileDao.upsert(profile);
  contentProfilesRevision.value++;
}

Future<void> removeContentProfile(String songPath) async {
  await ContentProfileDao.delete(songPath);
  contentProfilesRevision.value++;
}
