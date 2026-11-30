import 'package:audio_player/services/theme_controller.dart';
import 'package:audio_player/widget/common/menu_icon_button.dart';
import 'package:flutter/material.dart';

class ThemeMenuButton extends StatelessWidget {
  const ThemeMenuButton({super.key});

  static const _labels = {
    ThemeMode.light: 'Clair',
    ThemeMode.dark: 'Sombre',
    ThemeMode.system: 'Système',
  };

  @override
  Widget build(BuildContext context) {
    return MenuIconButton<ThemeMode>(
      tooltip: 'Thème',
      onSelected: setThemeMode,
      itemBuilder: (_) {
        final current = themeModeNotifier.value;
        return [
          for (final MapEntry(key: mode, value: label) in _labels.entries)
            CheckedMenuItem<ThemeMode>(
              value: mode,
              label: label,
              checked: current == mode,
            ),
        ];
      },
    );
  }
}
