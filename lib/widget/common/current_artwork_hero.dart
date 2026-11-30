import 'dart:ui' show lerpDouble;

import 'package:audio_player/model/song.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:flutter/material.dart';

const currentArtworkHeroTag = 'current-artwork';

/// Jaquette du morceau courant partagée entre le mini-player et le lecteur.
///
/// Le vol utilise la petite image, déjà décodée : la grande n'est décodée qu'à
/// l'arrivée et le vol partirait d'une image vide.
class CurrentArtworkHero extends StatelessWidget {
  final Song? song;
  final double size;
  final double radius;
  final Widget child;

  const CurrentArtworkHero({
    super.key,
    required this.song,
    required this.size,
    required this.radius,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Hero(
    tag: currentArtworkHeroTag,
    flightShuttleBuilder: _shuttle,
    child: child,
  );

  static Widget _shuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final from = fromHeroContext
        .findAncestorWidgetOfExactType<CurrentArtworkHero>();
    final to = toHeroContext
        .findAncestorWidgetOfExactType<CurrentArtworkHero>();
    if (from == null || to == null) {
      return (toHeroContext.widget as Hero).child;
    }
    final (small, large) = from.size <= to.size ? (from, to) : (to, from);
    return AnimatedBuilder(
      animation: animation,
      builder: (_, _) => ArtworkThumbnail(
        song: to.song ?? from.song,
        size: small.size,
        radius: lerpDouble(small.radius, large.radius, animation.value)!,
      ),
    );
  }
}
