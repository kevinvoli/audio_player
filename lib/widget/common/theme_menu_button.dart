import 'package:audio_player/learning/learning_settings.dart';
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
          const PopupMenuDivider(),
          _learningModeItem(Theme.of(context)),
        ];
      },
    );
  }

  PopupMenuItem<ThemeMode> _learningModeItem(ThemeData theme) {
    final enabled = learningEnabled.value;
    return PopupMenuItem<ThemeMode>(
      onTap: () => setLearningEnabled(!enabled),
      child: Semantics(
        toggled: enabled,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Mode apprentissage'),
                  Text(
                    "Active les outils d'étude des langues. Aucune donnée "
                    "n'est envoyée tant que vous n'utilisez pas une fonction "
                    'en ligne.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ExcludeSemantics(
              child: IgnorePointer(
                child: Switch(value: enabled, onChanged: (_) {}),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
