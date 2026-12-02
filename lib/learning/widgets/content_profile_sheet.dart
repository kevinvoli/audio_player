import 'package:audio_player/learning/data/content_profile_changes.dart';
import 'package:audio_player/learning/data/content_profile_dao.dart';
import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:audio_player/learning/widgets/content_profile_labels.dart';
import 'package:audio_player/model/song.dart';
import 'package:flutter/material.dart';

Future<void> showContentProfileSheet(BuildContext context, Song song) async {
  final ContentProfile? existing;
  try {
    existing = await ContentProfileDao.get(song.path);
  } on Object catch (e) {
    debugPrint('Lecture du profil impossible : $e');
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text("Profil d'apprentissage indisponible")),
        );
    }
    return;
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    enableDrag: false,
    builder: (_) => ContentProfileSheet(song: song, initial: existing),
  );
}

class ContentProfileSheet extends StatefulWidget {
  const ContentProfileSheet({super.key, required this.song, this.initial});

  final Song song;
  final ContentProfile? initial;

  @override
  State<ContentProfileSheet> createState() => _ContentProfileSheetState();
}

class _ContentProfileSheetState extends State<ContentProfileSheet> {
  late String _language = widget.initial?.language ?? learningTargetLang.value;
  late CefrLevel? _level = widget.initial?.level;
  late ContentKind _kind = widget.initial?.kind ?? ContentKind.music;
  bool _busy = false;
  String? _error;

  bool get _isCurrent => ModalRoute.isCurrentOf(context) ?? false;

  Future<void> _run(
    Future<void> Function() action,
    String done,
    String failed,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on Object catch (e) {
      debugPrint('$failed : $e');
      // Feuille fermée par sa poignée (qui ignore PopScope) : message en
      // snackbar, l'erreur dans la feuille en cours de sortie serait perdue.
      if (mounted && _isCurrent) {
        setState(() {
          _busy = false;
          _error = failed;
        });
      } else {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(failed)));
      }
      return;
    }
    if (mounted && _isCurrent) Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(done)));
  }

  Future<void> _save() => _run(
    () => saveContentProfile(
      ContentProfile(
        songPath: widget.song.path,
        language: _language,
        level: _level,
        kind: _kind,
      ),
    ),
    'Profil enregistré',
    'Enregistrement impossible',
  );

  Future<void> _delete() => _run(
    () => removeContentProfile(widget.song.path),
    'Profil supprimé',
    'Suppression impossible',
  );

  @override
  Widget build(BuildContext context) {
    final languages = {...contentLanguageLabels.keys, _language};
    final error = _error;
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_busy,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: const Text(
                "Profil d'apprentissage",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.song.displayTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: _language,
              decoration: const InputDecoration(
                labelText: 'Langue',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final code in languages)
                  DropdownMenuItem(
                    value: code,
                    child: Text(languageLabel(code)),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _language = value ?? _language),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<CefrLevel?>(
              isExpanded: true,
              value: _level,
              decoration: const InputDecoration(
                labelText: 'Niveau',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<CefrLevel?>(
                  value: null,
                  child: Text(undefinedLevelLabel),
                ),
                for (final level in CefrLevel.values)
                  DropdownMenuItem<CefrLevel?>(
                    value: level,
                    child: Text(level.label),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _level = value),
            ),
            const SizedBox(height: 16),
            Semantics(
              container: true,
              explicitChildNodes: true,
              label: 'Type',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExcludeSemantics(
                    child: Text('Type', style: theme.textTheme.labelLarge),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final kind in ContentKind.values)
                        ChoiceChip(
                          label: Text(kindLabel(kind)),
                          selected: _kind == kind,
                          onSelected: _busy
                              ? null
                              : (_) => setState(() => _kind = kind),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Enregistrer'),
            ),
            if (widget.initial != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : _delete,
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                child: const Text('Supprimer le profil'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
