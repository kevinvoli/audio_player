import 'package:audio_player/utils/playback_logic.dart';
import 'package:just_audio/just_audio.dart';

/// Ordre aléatoire que l'appelant peut imposer. just_audio n'expose aucun moyen
/// de fixer l'ordre de lecture, et son `shuffle()` n'atteint pas ExoPlayer sur
/// Android (il vise une playlist d'id `''` que le natif ne connaît pas). L'ordre
/// ne part au natif qu'avec une insertion, un retrait ou un déplacement, qui
/// transmettent `indices` : [request] prépare donc l'ordre voulu, que le
/// prochain `insert` applique, par exemple celui de `moveAudioSource(i, i)`
/// (retrait puis insertion de la même source).
///
/// Sans demande, `insert` garde la position aléatoire de [DefaultShuffleOrder] :
/// le chargement initial d'une file reste aléatoire.
class QueueShuffleOrder extends DefaultShuffleOrder {
  QueueShuffleOrder({super.random});

  List<int>? _requested;

  /// Ordre appliqué au prochain [insert], une seule fois.
  void request(List<int> order) => _requested = List<int>.of(order);

  /// Oublie la demande si aucun [insert] ne l'a consommée.
  void cancelRequest() => _requested = null;

  @override
  void insert(int index, int count) {
    super.insert(index, count);
    final order = _requested;
    _requested = null;
    // Ordre complet : il remplace celui que l'insertion vient de produire.
    if (order != null && isPermutationOf(order, indices.length)) {
      indices
        ..clear()
        ..addAll(order);
    }
  }
}
