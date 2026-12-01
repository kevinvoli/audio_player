import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _enabledKey = 'learning_enabled';
const _targetLangKey = 'learning_target_lang';
const _uiLangKey = 'learning_ui_lang';

const defaultTargetLanguage = 'en';

final learningEnabled = ValueNotifier<bool>(false);
final learningTargetLang = ValueNotifier<String>(defaultTargetLanguage);
final learningUiLang = ValueNotifier<String>('fr');

Future<void> loadLearningSettings() async {
  final prefs = await SharedPreferences.getInstance();
  learningEnabled.value = prefs.getBool(_enabledKey) ?? false;
  learningTargetLang.value =
      prefs.getString(_targetLangKey) ?? defaultTargetLanguage;
  learningUiLang.value = prefs.getString(_uiLangKey) ?? 'fr';
}

Future<void> setLearningEnabled(bool enabled) async {
  learningEnabled.value = enabled;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_enabledKey, enabled);
}
