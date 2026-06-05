import 'package:audio_player/pages/home_page.dart';
import 'package:audio_player/pages/play_list_page.dart';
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
  ];
  @override
  Widget build(BuildContext context) {
    final audioService = AudioService();
    return Scaffold(
      body: _pages[currentPageIndex],
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // mini-player visible uniquement sur la playlist et si des morceaux sont chargés
          if (currentPageIndex == 1 && audioService.musics.isNotEmpty)
            MiniPlayerWidget(onTap: () => setState(() => currentPageIndex = 0)),
          NavigationBar(
            selectedIndex: currentPageIndex,
            onDestinationSelected: (int index) => setState(() => currentPageIndex = index),
            destinations: const <Widget>[
              NavigationDestination(icon: Icon(Icons.home), label: "Lecture"),
              NavigationDestination(icon: Icon(Icons.queue_music), label: "Playlist"),
            ],
          ),
        ],
      ),
    );
  }
}
