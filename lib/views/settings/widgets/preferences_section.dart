import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pull_down_button/pull_down_button.dart';

import '../../../logic/theme_cubit/theme_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import 'settings_primitives.dart';

class PreferencesSection extends StatelessWidget {
  const PreferencesSection({super.key});

  static const _themes = [
    AppThemeMode.graphite,
    AppThemeMode.noir,
    AppThemeMode.neige,
    AppThemeMode.ivory,
  ];

  static const _themeColors = {
    AppThemeMode.graphite: Color(0xFF2C2C2E),
    AppThemeMode.noir: Color(0xFF1C1C1E),
    AppThemeMode.neige: Color(0xFFF2F2F7),
    AppThemeMode.ivory: Color(0xFFFAF7F2),
  };

  // Autonyms — deliberately not translated (a language list reads best in its
  // own script), so no i18n keys for these.
  static const _languages = {
    AppLocale.en: '🇬🇧 English',
    AppLocale.fr: '🇫🇷 Français',
    AppLocale.es: '🇪🇸 Español',
    AppLocale.zh: '🇨🇳 中文',
    AppLocale.ja: '🇯🇵 日本語',
    AppLocale.pt: '🇵🇹 Português',
    AppLocale.it: '🇮🇹 Italiano',
    AppLocale.th: '🇹🇭 ไทย',
  };

  Future<void> _selectLanguage(AppLocale locale) async {
    LocaleSettings.setLocale(locale);
    await localDatabaseRepository.setLanguage(language: locale.languageTag);
  }

  static Map<AppThemeMode, String> _themeLabels(BuildContext context) => {
    AppThemeMode.graphite: context.t.settings_theme_graphite,
    AppThemeMode.noir: context.t.settings_theme_noir,
    AppThemeMode.neige: context.t.settings_theme_neige,
    AppThemeMode.ivory: context.t.settings_theme_ivory,
  };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ThemeCubit, ThemeState>(
      bloc: themeCubit,
      builder: (context, themeState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SettingsSectionLabel(context.t.settings_section_preferences),
            SettingsGroupCard(
              children: [
                SettingsRow(
                  label: context.t.settings_theme_label,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: _themes.map((m) {
                      final selected = themeState.mode == m;
                      final bg = _themeColors[m]!;
                      final isDark =
                          m == AppThemeMode.graphite || m == AppThemeMode.noir;
                      return Padding(
                        padding: EdgeInsets.only(
                          left: m == _themes.first ? 0 : kDefaultPadding / 4,
                        ),
                        child: GestureDetector(
                          onTap: () => themeCubit.setTheme(
                            mode: m,
                            primaryColor: themeCubit.state.primaryColor,
                          ),
                          child: Tooltip(
                            message: _themeLabels(context)[m]!,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: bg,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? Theme.of(context).primaryColor
                                      : Theme.of(context).dividerColor,
                                  width: selected ? 2.5 : 1,
                                ),
                              ),
                              child: selected
                                  ? AppIcon(
                                      LucideIcons.check,
                                      size: 13,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black87,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                SettingsRow(
                  label: context.t.settings_text_size_label,
                  trailing: SizedBox(
                    width: 170,
                    child: SliderTheme(
                      data: SliderThemeData(
                        overlayShape: SliderComponentShape.noOverlay,
                        inactiveTickMarkColor: Colors.transparent,
                        activeTickMarkColor: Colors.transparent,
                      ),
                      child: Slider(
                        value: themeState.textScaleFactor,
                        min: 0.8,
                        max: 1.25,
                        divisions: 8,
                        thumbColor: Theme.of(context).primaryColor,
                        activeColor: Theme.of(context).primaryColor,
                        onChanged: themeCubit.setTextScaleFactor,
                      ),
                    ),
                  ),
                ),
                PullDownButton(
                  routeTheme: PullDownMenuRouteTheme(
                    backgroundColor: Theme.of(context).cardColor,
                  ),
                  itemBuilder: (context) => _languages.entries
                      .map(
                        (e) => PullDownMenuItem.selectable(
                          title: e.value,
                          selected: LocaleSettings.currentLocale == e.key,
                          onTap: () => _selectLanguage(e.key),
                        ),
                      )
                      .toList(),
                  buttonBuilder: (context, showMenu) => SettingsRow(
                    label: context.t.settings_language_label,
                    onTap: showMenu,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _languages[LocaleSettings.currentLocale] ??
                              LocaleSettings.currentLocale.languageTag,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context).highlightColor,
                              ),
                        ),
                        const SizedBox(width: kDefaultPadding / 4),
                        AppIcon(
                          LucideIcons.chevronsUpDown,
                          size: 16,
                          color: Theme.of(context).highlightColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
