import 'dart:async';
import 'dart:io';

import 'package:audio_player/learning/data/content_profile_changes.dart';
import 'package:audio_player/learning/data/content_profile_dao.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:audio_player/learning/pages/study_page.dart';
import 'package:audio_player/learning/widgets/content_profile_labels.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/utils/song_list_view.dart';
import 'package:audio_player/widget/common/empty_state.dart';
import 'package:audio_player/widget/common/playback_error.dart';
import 'package:audio_player/widget/common/theme_menu_button.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;

class LearnPage extends StatefulWidget {
  const LearnPage({super.key});

  @override
  State<LearnPage> createState() => _LearnPageState();
}

class _LearnPageState extends State<LearnPage> {
  final PlayerService _service = PlayerService();
  final QueueIndexCache _queueIndex = QueueIndexCache();
  List<ContentProfile>? _profiles;
  Map<String, bool> _fileExists = const {};
  bool _failed = false;
  int _loadId = 0;
  bool _opening = false;
  CefrLevel? _levelFilter;
  bool _undefinedFilter = false;

  @override
  void initState() {
    super.initState();
    contentProfilesRevision.addListener(_reload);
    unawaited(_reload());
  }

  @override
  void dispose() {
    contentProfilesRevision.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final id = ++_loadId;
    try {
      final profiles = await ContentProfileDao.listAll();
      final present = await Future.wait([
        for (final profile in profiles) File(profile.songPath).exists(),
      ]);
      if (!mounted || id != _loadId) return;
      setState(() {
        _profiles = profiles;
        _fileExists = {
          for (var i = 0; i < profiles.length; i++)
            profiles[i].songPath: present[i],
        };
        _failed = false;
      });
    } on Object catch (e) {
      debugPrint('Lecture des profils impossible : $e');
      if (!mounted || id != _loadId) return;
      if (_profiles == null) {
        setState(() => _failed = true);
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Actualisation des profils impossible'),
            ),
          );
      }
    }
  }

  List<ContentProfile> _filtered(List<ContentProfile> profiles) {
    if (_undefinedFilter) return [...profiles.where((c) => c.level == null)];
    final level = _levelFilter;
    if (level == null) return profiles;
    return [...profiles.where((c) => c.level == level)];
  }

  void _selectFilter(CefrLevel? level, {bool undefined = false}) =>
      setState(() {
        _levelFilter = level;
        _undefinedFilter = undefined;
      });

  Future<void> _study(List<Song> queue, int index) async {
    if (_opening) return;
    _opening = true;
    try {
      await _service.loadQueue(queue, initialIndex: index, autoplay: true);
      if (!mounted) return;
      unawaited(
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const StudyPage())),
      );
    } on PlayerException {
      if (mounted) showPlaybackError(context);
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Apprendre'),
        actions: const [ThemeMenuButton()],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final profiles = _profiles;
    if (profiles == null) {
      return _failed
          ? EmptyState(
              icon: Icons.error_outline,
              title: 'Profils indisponibles',
              subtitle: 'Impossible de lire vos contenus à étudier',
              action: FilledButton(
                onPressed: _reload,
                child: const Text('Réessayer'),
              ),
            )
          : const SizedBox.shrink();
    }
    if (profiles.isEmpty) {
      return const EmptyState(
        icon: Icons.school_outlined,
        title: 'Aucun contenu à étudier',
        subtitle:
            "Dans la Bibliothèque, ouvrez le menu Options d'un morceau "
            "(les trois points), puis choisissez « Profil d'apprentissage… » "
            "pour l'ajouter ici",
      );
    }
    final shown = _filtered(profiles);
    return Column(
      children: [
        _LevelFilterBar(
          level: _levelFilter,
          undefined: _undefinedFilter,
          onSelected: _selectFilter,
        ),
        Expanded(
          child: shown.isEmpty
              ? const EmptyState(
                  icon: Icons.filter_list_off,
                  title: 'Aucun contenu pour ce niveau',
                )
              : ListenableBuilder(
                  listenable: _service.queueState,
                  builder: (context, _) => _buildList(shown),
                ),
        ),
      ],
    );
  }

  Widget _buildList(List<ContentProfile> shown) {
    if (_service.isRestoring.value) {
      return const Center(
        child: CircularProgressIndicator(
          semanticsLabel: 'Chargement de la bibliothèque',
        ),
      );
    }
    final queue = _service.queue.value;
    final table = _queueIndex.of(queue);
    return ListView.builder(
      itemCount: shown.length,
      itemBuilder: (_, i) {
        final profile = shown[i];
        final index = table[profile.songPath];
        final available =
            index != null && (_fileExists[profile.songPath] ?? false);
        return _ProfileTile(
          profile: profile,
          song: index == null ? null : queue[index],
          available: available,
          onStudy: available ? () => _study(queue, index) : null,
        );
      },
    );
  }
}

class _LevelFilterBar extends StatelessWidget {
  const _LevelFilterBar({
    required this.level,
    required this.undefined,
    required this.onSelected,
  });

  final CefrLevel? level;
  final bool undefined;
  final void Function(CefrLevel? level, {bool undefined}) onSelected;

  @override
  Widget build(BuildContext context) {
    final all = level == null && !undefined;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('Tous'),
            selected: all,
            onSelected: (_) => onSelected(null),
          ),
          for (final value in CefrLevel.values) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(value.label),
              selected: level == value,
              onSelected: (_) => onSelected(value),
            ),
          ],
          const SizedBox(width: 8),
          ChoiceChip(
            label: const Text(undefinedLevelLabel),
            selected: undefined,
            onSelected: (_) => onSelected(null, undefined: true),
          ),
        ],
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.profile,
    required this.song,
    required this.available,
    required this.onStudy,
  });

  final ContentProfile profile;
  final Song? song;
  final bool available;
  final VoidCallback? onStudy;

  @override
  Widget build(BuildContext context) {
    final title =
        song?.displayTitle ?? p.basenameWithoutExtension(profile.songPath);
    final details = [
      if (song != null) song!.displayArtist,
      languageLabel(profile.language),
      levelLabel(profile.level),
      kindLabel(profile.kind),
      if (song == null)
        'Absent de la bibliothèque'
      else if (!available)
        'Fichier introuvable',
    ].join(' · ');
    return ListTile(
      enabled: available,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(details, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Semantics(
        button: true,
        enabled: onStudy != null,
        label: 'Étudier « $title »',
        onTap: onStudy,
        excludeSemantics: true,
        child: FilledButton.tonal(
          onPressed: onStudy,
          child: const Text('Étudier'),
        ),
      ),
    );
  }
}
