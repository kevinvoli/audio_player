import 'package:audio_player/main.dart';
import 'package:audio_player/pages/home_page.dart';
import 'package:audio_player/pages/play_list_page.dart';
import 'package:audio_player/pages/playlists_page.dart';
import 'package:audio_player/services/audio_service.dart';
import 'package:audio_player/widget/mini_player_widget.dart';
import 'package:flutter/material.dart';

class NavBarWidget extends StatefulWidget {
  const NavBarWidget({super.key});

  @override
  State<StatefulWidget> createState() => NavBarWidgetState();
}

class NavBarWidgetState extends State<NavBarWidget> {
  int currentPageIndex = 0;

  late final List<Widget> _pages = [
    HomePage(onGoToPlaylist: () => setState(() => currentPageIndex = 1)),
    PlayListPage(),
    const PlaylistsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    final audioService = AudioService();

    return ListenableBuilder(
      listenable: Listenable.merge([
        audioService.isRestoring,
        audioService.queueRevision,
      ]),
      builder: (context, _) => _buildScaffold(audioService),
    );
  }

  Widget _buildScaffold(AudioService audioService) {
    final showMini =
        (currentPageIndex == 1 || currentPageIndex == 2) &&
        audioService.musics.isNotEmpty;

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
            selectedIndex: currentPageIndex > 2
                ? currentPageIndex
                : currentPageIndex,
            onDestinationSelected: (int index) {
              if (index == 3) {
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
                  builder: (_, mode, __) => Icon(
                    mode == ThemeMode.dark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                  ),
                ),
                selectedIcon: ValueListenableBuilder<ThemeMode>(
                  valueListenable: themeModeNotifier,
                  builder: (_, mode, __) => Icon(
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
