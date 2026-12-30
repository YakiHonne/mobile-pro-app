import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../utils/theme/glass_settings.dart';

import '../../views/write_article/article_editor_screen.dart';
import '../../views/write_note/note_editor_screen.dart';
import '../../views/main/home_screen.dart';
import '../../utils/utils.dart';
import 'desktop_workspace_shell.dart';

/// Desktop entry point for the existing Content view and article editor.
class DesktopContentWorkspace extends StatefulWidget {
  const DesktopContentWorkspace({
    super.key,
    required this.screens,
    required this.selected,
    this.onAccount,
    this.accountBuilder,
    this.secondaryBuilder,
    this.settingsBuilder,
    this.paneController,
    this.notice,
  });

  final List<Widget> screens;
  final ValueNotifier<int> selected;
  final VoidCallback? onAccount;
  final Widget Function(BuildContext, bool)? accountBuilder;
  final WidgetBuilder? secondaryBuilder;
  final Widget Function(BuildContext, bool)? settingsBuilder;
  final DesktopPaneController? paneController;

  /// Shown above every main screen.
  final Widget? notice;

  @override
  State<DesktopContentWorkspace> createState() =>
      _DesktopContentWorkspaceState();
}

class _DesktopContentWorkspaceState extends State<DesktopContentWorkspace> {
  final _contentNavigator = GlobalKey<NavigatorState>();
  late final _paneController = widget.paneController ?? DesktopPaneController();
  late final _contentRoutes = DesktopPaneRouteObserver(
    onChanged: () {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    },
  );
  @override
  void initState() {
    super.initState();
    widget.selected.addListener(_selectionChanged);
  }

  @override
  void didUpdateWidget(covariant DesktopContentWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      oldWidget.selected.removeListener(_selectionChanged);
      widget.selected.addListener(_selectionChanged);
    }
  }

  void _selectionChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.selected.removeListener(_selectionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DesktopPaneNavigation(
    controller: _paneController,
    child: DesktopWorkspaceShell(
      paneController: _paneController,
      canHandleMainBack: () =>
          widget.selected.value == 1 &&
          _contentNavigator.currentState?.canPop() == true,
      onMainDismissTransient: () async =>
          widget.selected.value == 1 && await _contentRoutes.dismissTransient(),
      onMainBack: () async {
        if (widget.selected.value != 1 ||
            _contentNavigator.currentState?.canPop() != true) {
          return false;
        }
        await _contentNavigator.currentState!.maybePop();
        return true;
      },
      railBuilder: (context) => ValueListenableBuilder<int>(
        valueListenable: widget.selected,
        builder: (context, selected, _) => Column(
          children: [
            for (final item in [
              (FeatureIcons.analytics, context.t.nav_analytics),
              (FeatureIcons.article, context.t.nav_content),
              (FeatureIcons.media, context.t.nav_media),
              (FeatureIcons.card, context.t.nav_plans),
            ].indexed)
              DesktopLabeledIconButton(
                label: item.$2.$2,
                icon: item.$2.$1,
                selected: selected == item.$1,
                onPressed: () {
                  widget.selected.value = item.$1;
                  Scaffold.maybeOf(context)?.closeDrawer();
                },
              ),
            if (widget.secondaryBuilder != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: Color.alphaBlend(
                    Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: .32),
                    Theme.of(context).scaffoldBackgroundColor,
                  ),
                ),
              ),
              Builder(builder: widget.secondaryBuilder!),
            ],
          ],
        ),
      ),
      railFooterBuilder: (context, expanded) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DesktopComposeButton(
            compact: !expanded,
            controller: _paneController,
          ),
          const SizedBox(height: 5),
          if (widget.settingsBuilder != null) ...[
            widget.settingsBuilder!(context, expanded),
            const SizedBox(height: 5),
          ],
          widget.accountBuilder?.call(context, expanded) ??
              DesktopLabeledIconButton(
                label: context.t.desktopAccountSettings,
                icon: FeatureIcons.user,
                onPressed: widget.onAccount == null
                    ? null
                    : () {
                        Scaffold.maybeOf(context)?.closeDrawer();
                        widget.onAccount!();
                      },
              ),
        ],
      ),
      mainBuilder: (context) => ValueListenableBuilder<int>(
        valueListenable: widget.selected,
        builder: (context, selected, _) => Scaffold(
          body: Column(
            children: [
              ?widget.notice,
              Expanded(
                child: HomeNav(
                  goTo: (index) => widget.selected.value = index,
                  topInset: 0,
                  bottomInset: kDefaultPadding * 2,
                  keyboardInset: 0,
                  navBarTopInset: 0,
                  child: IndexedStack(
                    index: selected,
                    children: [
                      widget.screens[0],
                      Navigator(
                        key: _contentNavigator,
                        observers: [_contentRoutes],
                        onGenerateRoute: (_) => MaterialPageRoute<void>(
                          builder: (_) => widget.screens[1],
                        ),
                      ),
                      widget.screens[2],
                      widget.screens[3],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      companionBuilder: (_) => const _EmptyDetailPane(),
    ),
  );
}

/// Mirrors the sibling desktop's anchored compose menu and footer button.
class _DesktopComposeButton extends StatefulWidget {
  const _DesktopComposeButton({
    required this.compact,
    required this.controller,
  });
  final bool compact;
  final DesktopPaneController controller;

  @override
  State<_DesktopComposeButton> createState() => _DesktopComposeButtonState();
}

class _DesktopComposeButtonState extends State<_DesktopComposeButton> {
  final _menu = GlassMenuController();
  final _focus = FocusNode();
  bool _navigating = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  bool _handleKey(KeyEvent event) {
    if (_menu.isOpen &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _menu.close();
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canWrite =
        currentSigner?.canSign() == true &&
        nostrRepository.userDrafts?.pubkey == currentSigner?.getPublicKey();
    final entries = <(IconData, String, String, Route<void> Function())>[
      (
        FeatureIcons.note,
        context.t.write_picker_note_title,
        context.t.write_picker_note_subtitle,
        () => MaterialPageRoute<void>(builder: (_) => const NoteEditorScreen()),
      ),
      (
        FeatureIcons.article,
        context.t.write_picker_article_title,
        context.t.write_picker_article_subtitle,
        () => ArticleEditorScreen.route(),
      ),
    ];
    return GlassMenu(
      controller: _menu,
      settings: GlassSettings.menu(context),
      autoAdjustToScreen: true,
      menuPadding: const EdgeInsets.all(10),
      menuWidth: 260,
      menuHeight: 140,
      onClose: () {
        if (!_navigating && mounted) _focus.requestFocus();
      },
      triggerBuilder: (context, toggleMenu) {
        if (widget.compact) {
          return Tooltip(
            message: context.t.write_picker_title,
            child: Center(
              child: SizedBox.square(
                dimension: 43,
                child: TextButton(
                  focusNode: _focus,
                  onPressed: canWrite ? toggleMenu : null,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                  ),
                  child: const Icon(FeatureIcons.add, size: 20),
                ),
              ),
            ),
          );
        }
        return SizedBox(
          width: double.infinity,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: TextButton.icon(
              focusNode: _focus,
              onPressed: canWrite ? toggleMenu : null,
              icon: const Icon(FeatureIcons.add, size: 18),
              label: Text(
                context.t.write_picker_title,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
      },
      items: entries
          .map(
            (entry) => Material(
              color: Colors.transparent,
              child: InkWell(
                highlightColor: Colors.transparent,
                splashColor: Colors.transparent,
                onTap: () {
                  _navigating = true;
                  _menu.close();
                  Scaffold.maybeOf(context)?.closeDrawer();
                  widget.controller.push(entry.$4());
                  _navigating = false;
                },
                borderRadius: BorderRadius.circular(24),
                child: SizedBox(
                  height: 60,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          entry.$1,
                          size: 22,
                          color: Theme.of(context).primaryColorDark,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              Text(
                                entry.$3,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      color: Theme.of(context).hintColor,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _EmptyDetailPane extends StatelessWidget {
  const _EmptyDetailPane();

  @override
  Widget build(BuildContext context) {
    final (title, description) = switch (Localizations.localeOf(
      context,
    ).languageCode) {
      'es' => (
        'Tu espacio de trabajo',
        'Abre contenido, tu perfil o ajustes para verlos aquí.',
      ),
      'fr' => (
        'Votre espace de travail',
        'Ouvrez du contenu, votre profil ou les paramètres pour les afficher ici.',
      ),
      'it' => (
        'Il tuo spazio di lavoro',
        'Apri contenuti, il tuo profilo o le impostazioni per vederli qui.',
      ),
      'pt' => (
        'Seu espaço de trabalho',
        'Abra conteúdo, seu perfil ou as configurações para ver aqui.',
      ),
      'th' => (
        'พื้นที่ทำงานของคุณ',
        'เปิดเนื้อหา โปรไฟล์ หรือการตั้งค่าเพื่อดูที่นี่',
      ),
      'ja' => ('ワークスペース', 'コンテンツ、プロフィール、設定を開くとここに表示されます。'),
      'zh' => ('你的工作区', '打开内容、个人资料或设置，即可在此处查看。'),
      _ => (
        'Your workspace',
        'Open content, your profile, or settings to view it here.',
      ),
    };
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.dashboard_outlined,
                  size: 32,
                  color: theme.hintColor,
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.hintColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
