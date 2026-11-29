import 'package:audio_player/pages/home_page.dart';
import 'package:audio_player/pages/play_list_page.dart';
import 'package:audio_player/pages/playlists_page.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/services/theme_controller.dart';
import 'package:audio_player/widget/mini_player_widget.dart';
import 'package:flutter/material.dart';

class NavBarWidget extends StatefulWidget {
  const NavBarWidget({super.key});

  @override
  State<StatefulWidget> createState() => NavBarWidgetState();
}

class NavBarWidgetState extends State<NavBarWidget> {
  static const _themeDestination = 3;

  final audioService = PlayerService();
  int currentPageIndex = 0;

  late final List<Widget> _pages = [
    HomePage(onGoToPlaylist: () => setState(() => currentPageIndex = 1)),
    const PlayListPage(),
    const PlaylistsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: audioService.queueState,
      builder: (context, _) => _buildScaffold(),
    );
  }

  Widget _buildScaffold() {
    final showMini =
        (currentPageIndex == 1 || currentPageIndex == 2) &&
        audioService.queue.value.isNotEmpty;

    return Scaffold(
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
          if (showMini)
            MiniPlayerWidget(onTap: () => setState(() => currentPageIndex = 0)),
          NavigationBar(
            selectedIndex: currentPageIndex,
            onDestinationSelected: (int index) {
              if (index == _themeDestination) {
                toggleTheme();
              } else {
                setState(() => currentPageIndex = index);
              }
            },
            destinations: <Widget>[
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: "Lecture",
              ),
              const NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music),
                label: "Ma Musique",
              ),
              const NavigationDestination(
                icon: Icon(Icons.playlist_play_outlined),
                selectedIcon: Icon(Icons.playlist_play),
                label: "Playlists",
              ),
              NavigationDestination(
                icon: ValueListenableBuilder<ThemeMode>(
                  valueListenable: themeModeNotifier,
                  builder: (_, mode, _) => Icon(
                    mode == ThemeMode.dark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                  ),
                ),
                selectedIcon: ValueListenableBuilder<ThemeMode>(
                  valueListenable: themeModeNotifier,
                  builder: (_, mode, _) => Icon(
                    mode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode,
                  ),
                ),
                label: "Thème",
              ),
            ],
          ),
        ],
      ),
    );
  }
}
