import 'dart:typed_data';

import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/artwork_cache.dart';
import 'package:flutter/material.dart';

class ArtworkThumbnail extends StatefulWidget {
  final Song? song;
  final double size;
  final double radius;

  /// Cache d'octets ; celui de l'application par défaut.
  final ArtworkBytesCache? cache;

  /// Texte alternatif ; sans lui, la pochette est décorative et exclue de la
  /// sémantique.
  final String? semanticLabel;

  const ArtworkThumbnail({
    super.key,
    this.song,
    this.size = 48,
    this.radius = 4,
    this.cache,
    this.semanticLabel,
  });

  @override
  State<ArtworkThumbnail> createState() => _ArtworkThumbnailState();
}

class _ArtworkThumbnailState extends State<ArtworkThumbnail> {
  Future<Uint8List?>? _bytes;

  ArtworkBytesCache get _cache => widget.cache ?? ArtworkBytesCache.shared;

  @override
  void initState() {
    super.initState();
    _bytes = _load();
  }

  @override
  void didUpdateWidget(ArtworkThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    final cacheChanged = widget.cache != oldWidget.cache;
    if (cacheChanged || widget.song?.path != oldWidget.song?.path) {
      _bytes = _load();
    }
  }

  Future<Uint8List?>? _load() {
    final path = widget.song?.path;
    return path == null ? null : _cache.bytesFor(path);
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.song?.path;
    final label = widget.semanticLabel;
    final thumbnail = ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: FutureBuilder<Uint8List?>(
        // FutureBuilder garde l'ancienne donnée quand le future change : sans
        // clé, la pochette du morceau précédent resterait affichée.
        key: ValueKey<String?>(path),
        future: _bytes,
        initialData: path == null ? null : _cache.peek(path),
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes == null) return _placeholder(context);
          final pixels = (widget.size * MediaQuery.devicePixelRatioOf(context))
              .round();
          // `fit` conserve les proportions : `exact` étirerait une pochette
          // non carrée avant le recadrage `cover`.
          return Image(
            image: ResizeImage(
              MemoryImage(bytes),
              width: pixels,
              height: pixels,
              policy: ResizeImagePolicy.fit,
            ),
            width: widget.size,
            height: widget.size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _placeholder(context),
          );
        },
      ),
    );
    return label == null
        ? ExcludeSemantics(child: thumbnail)
        : Semantics(
            image: true,
            label: label,
            excludeSemantics: true,
            child: thumbnail,
          );
  }

  Widget _placeholder(BuildContext context) => Container(
    width: widget.size,
    height: widget.size,
    color: Theme.of(context).colorScheme.primaryContainer,
    child: Icon(Icons.music_note, size: widget.size * 0.5),
  );
}
