import 'dart:async';

import 'package:audio_player/services/queue_shuffle_order.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

import 'player_harness.dart';

/// Fait tenir au `AudioPlayer` mocké du [PlayerHarness] le rôle de just_audio en
/// mode aléatoire : l'ordre est porté par le [QueueShuffleOrder] reçu à
/// `setAudioSources`, mis à jour à chaque insertion / retrait / déplacement
/// (insertion à une position aléatoire, comme `DefaultShuffleOrder`, sauf
/// demande d'ordre du service). `moveAudioSource` retire puis réinsère l'entrée
/// de l'ordre, comme just_audio : `moveAudioSource(i, i)` applique donc l'ordre
/// demandé. `shuffle()` n'est pas simulé : le service ne l'appelle pas.
class ShuffleSimulator {
  ShuffleSimulator(this._harness, {bool enabled = false}) : _enabled = enabled {
    _stub();
  }

  final PlayerHarness _harness;
  bool _enabled;
  QueueShuffleOrder? _order;

  /// Ordre appliqué au prochain `setAudioSources` (aléatoire si `null`).
  List<int>? nextOrder;

  /// Si renseignée, `insertAudioSource` insère côté simulateur puis lève cette
  /// erreur, comme just_audio avant l'appel plateforme.
  Object? insertError;

  /// Si renseignée, `insertAudioSource` insère côté simulateur puis attend sa
  /// complétion avant de rendre la main.
  Completer<void>? insertGate;

  /// Ordre de lecture porté par le « player » (positions vers index de file).
  List<int> get indices => List<int>.of(_order?.indices ?? const <int>[]);

  /// Vrai si un rechargement de la file (`clear` puis `insert`) appliquerait
  /// [requested] : une demande d'ordre est restée pendante. Vide l'ordre. Fiable pour une file d'au moins 8
  /// morceaux (un tirage aléatoire retombe sur [requested] avec une chance sur
  /// 40 320).
  bool hasStaleRequest(List<int> requested) {
    final order = _order;
    if (order == null || order.indices.isEmpty) return false;
    final length = order.indices.length;
    order
      ..clear()
      ..insert(0, length);
    return listEquals(order.indices, requested);
  }

  void _stub() {
    final player = _harness.player;
    when(() => player.shuffleModeEnabled).thenAnswer((_) => _enabled);
    when(() => player.shuffleIndices).thenAnswer((_) => indices);
    when(() => player.setShuffleModeEnabled(any())).thenAnswer((call) async {
      _enabled = call.positionalArguments.first as bool;
    });
    when(
      () => player.setAudioSources(
        any(),
        initialIndex: any(named: 'initialIndex'),
        initialPosition: any(named: 'initialPosition'),
        shuffleOrder: any(named: 'shuffleOrder'),
      ),
    ).thenAnswer(_load);
    when(
      () => player.setAudioSources(
        any(),
        shuffleOrder: any(named: 'shuffleOrder'),
      ),
    ).thenAnswer(_load);
    when(() => player.insertAudioSource(any(), any())).thenAnswer((call) async {
      _order!.insert(call.positionalArguments.first as int, 1);
      await insertGate?.future;
      final error = insertError;
      if (error != null) throw error;
    });
    when(() => player.removeAudioSourceAt(any())).thenAnswer((call) async {
      final index = call.positionalArguments.first as int;
      _order!.removeRange(index, index + 1);
    });
    when(() => player.moveAudioSource(any(), any())).thenAnswer((call) async {
      final from = call.positionalArguments[0] as int;
      final to = call.positionalArguments[1] as int;
      _order!
        ..removeRange(from, from + 1)
        ..insert(to, 1);
    });
  }

  Future<Duration?> _load(Invocation call) async {
    final sources = call.positionalArguments.first as List<AudioSource>;
    final order =
        call.namedArguments[#shuffleOrder] as QueueShuffleOrder? ?? _order!;
    _order = order;
    final requested = nextOrder;
    nextOrder = null;
    order.clear();
    if (requested != null) order.request(requested);
    order.insert(0, sources.length);
    return null;
  }
}
