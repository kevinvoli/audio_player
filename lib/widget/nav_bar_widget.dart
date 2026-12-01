import 'dart:async';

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

  late final List<Widget> _pages = const [LibraryPage(), PlaylistsPage()];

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
      listenable: audioService.queueState,
      builder: (context, _) => _buildScaffold(),
    );
  }

  Widget _buildScaffold() {
    return PopScope(
      canPop: currentPageIndex == _libraryIndex,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => currentPageIndex = _libraryIndex);
      },
      child: Scaffold(
        body: IndexedStack(
          index: currentPageIndex,
          children: [
            for (var i = 0; i < _pages.length; i++)
              TickerMode(enabled: i == currentPageIndex, child: _pages[i]),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (audioService.queue.value.isNotEmpty)
              MiniPlayerWidget(onTap: _openPlayer),
            NavigationBar(
              selectedIndex: currentPageIndex,
              onDestinationSelected: (int index) =>
                  setState(() => currentPageIndex = index),
              destinations: const <Widget>[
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
              ],
            ),
          ],
        ),
      ),
    );
  }
}
