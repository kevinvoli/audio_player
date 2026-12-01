import 'dart:async';

import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/pages/learn_page.dart';
import 'package:audio_player/pages/library_page.dart';
import 'package:audio_player/pages/playlists_page.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/widget/mini_player_widget.dart';
import 'package:audio_player/widget/player_route.dart';
import 'package:flutter/material.dart';

class NavBarWidget extends StatefulWidget {
  const NavBarWidget({super.key});

  @override
  State<StatefulWidget> createState() => NavBarWidgetState();
}

class NavBarWidgetState extends State<NavBarWidget> {
  static const _libraryIndex = 0;

  final audioService = PlayerService();
  int currentPageIndex = _libraryIndex;
  bool _playerOpen = false;

  late final Listenable _rebuild = Listenable.merge([
    audioService.queueState,
    learningEnabled,
  ]);

  static const _libraryPage = LibraryPage();
  static const _playlistsPage = PlaylistsPage();
  static const _learnPage = LearnPage();

  static const _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: Icon(Icons.library_music_outlined),
      selectedIcon: Icon(Icons.library_music),
      label: "Bibliothèque",
    ),
    NavigationDestination(
      icon: Icon(Icons.playlist_play_outlined),
      selectedIcon: Icon(Icons.playlist_play),
      label: "Playlists",
    ),
  ];

  static const _learnDestination = NavigationDestination(
    icon: Icon(Icons.school_outlined),
    selectedIcon: Icon(Icons.school),
    label: "Apprendre",
  );

  void _openPlayer() {
    if (_playerOpen) return;
    _playerOpen = true;
    unawaited(
      Navigator.of(
        context,
      ).push(PlayerRoute.of(context)).whenComplete(() => _playerOpen = false),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _rebuild,
      builder: (context, _) => _buildScaffold(),
    );
  }

  Widget _buildScaffold() {
    final learning = learningEnabled.value;
    final pages = <Widget>[
      _libraryPage,
      _playlistsPage,
      if (learning) _learnPage,
    ];
    if (currentPageIndex >= pages.length) currentPageIndex = _libraryIndex;

    return PopScope(
      canPop: currentPageIndex == _libraryIndex,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => currentPageIndex = _libraryIndex);
      },
      child: Scaffold(
        body: IndexedStack(
          index: currentPageIndex,
          children: [
            for (var i = 0; i < pages.length; i++)
              TickerMode(enabled: i == currentPageIndex, child: pages[i]),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (audioService.queue.value.isNotEmpty)
              MiniPlayerWidget(onTap: _openPlayer),
            NavigationBar(
              // Sans clé, retirer l'onglet Apprendre alors qu'il est actif
              // laisse la pastille de la Bibliothèque non repeinte.
              key: ValueKey(learning),
              selectedIndex: currentPageIndex,
              onDestinationSelected: (int index) =>
                  setState(() => currentPageIndex = index),
              destinations: [..._destinations, if (learning) _learnDestination],
            ),
          ],
        ),
      ),
    );
  }
}
