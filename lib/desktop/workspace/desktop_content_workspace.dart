import 'package:flutter/material.dart';

import '../../views/write_article/article_editor_screen.dart';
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
  });

  final List<Widget> screens;
  final ValueNotifier<int> selected;
  final VoidCallback? onAccount;

  @override
  State<DesktopContentWorkspace> createState() =>
      _DesktopContentWorkspaceState();
}

class _DesktopContentWorkspaceState extends State<DesktopContentWorkspace> {
  final _contentNavigator = GlobalKey<NavigatorState>();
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
  Widget build(BuildContext context) => DesktopWorkspaceShell(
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
          DesktopLabeledIconButton(
            label: context.t.desktopAccountSettings,
            icon: Icons.account_circle_outlined,
            onPressed: widget.onAccount == null
                ? null
                : () {
                    Scaffold.maybeOf(context)?.closeDrawer();
                    widget.onAccount!();
                  },
          ),
          for (final item in [
            (Icons.analytics_outlined, context.t.nav_analytics),
            (Icons.article_outlined, context.t.nav_content),
            (Icons.perm_media_outlined, context.t.nav_media),
            (Icons.people_outline, context.t.nav_plans),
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
        ],
      ),
    ),
    mainBuilder: (context) => ValueListenableBuilder<int>(
      valueListenable: widget.selected,
      builder: (context, selected, _) => Scaffold(
        appBar: AppBar(
          title: Text(
            [
              context.t.nav_analytics,
              context.t.nav_content,
              context.t.nav_media,
              context.t.nav_plans,
            ][selected],
          ),
          actions: [
            if (selected == 1)
              DesktopLabeledIconButton(
                label: context.t.desktopWriteArticle,
                icon: Icons.edit_note,
                onPressed:
                    currentSigner?.canSign() != true ||
                        nostrRepository.userDrafts?.pubkey !=
                            currentSigner?.getPublicKey()
                    ? null
                    : () => _contentNavigator.currentState?.push(
                        ArticleEditorScreen.route(),
                      ),
              ),
          ],
        ),
        body: HomeNav(
          goTo: (index) => widget.selected.value = index,
          topInset: 0,
          bottomInset: 0,
          keyboardInset: 0,
          navBarTopInset: 0,
          child: IndexedStack(
            index: selected,
            children: [
              widget.screens[0],
              Navigator(
                key: _contentNavigator,
                observers: [_contentRoutes],
                onGenerateRoute: (_) =>
                    MaterialPageRoute<void>(builder: (_) => widget.screens[1]),
              ),
              widget.screens[2],
              widget.screens[3],
            ],
          ),
        ),
      ),
    ),
    companionBuilder: (_) => const _WritingGuide(),
  );
}

class _WritingGuide extends StatelessWidget {
  const _WritingGuide();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t.desktopWritingGuide)),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(context.t.desktopGuideIntro),
        const SizedBox(height: 12),
        Text(context.t.desktopGuideDrafts),
        ListTile(
          title: Text(context.t.desktopGuidePlanning),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (detailContext) => Scaffold(
                appBar: AppBar(
                  leading: DesktopLabeledIconButton(
                    label: detailContext.t.ask_ai_back,
                    icon: Icons.arrow_back,
                    onPressed: () => Navigator.of(detailContext).pop(),
                  ),
                  title: Text(context.t.desktopGuidePlanning),
                ),
                body: Builder(
                  builder: (topicContext) => ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      Text(context.t.desktopGuidePlanningBody),
                      TextButton(
                        onPressed: () => Navigator.of(topicContext).push(
                          MaterialPageRoute<void>(
                            builder: (exampleContext) => Scaffold(
                              appBar: AppBar(
                                leading: DesktopLabeledIconButton(
                                  label: exampleContext.t.ask_ai_back,
                                  icon: Icons.arrow_back,
                                  onPressed: () =>
                                      Navigator.of(exampleContext).pop(),
                                ),
                                title: Text(context.t.desktopGuideExample),
                              ),
                              body: ListView(
                                padding: const EdgeInsets.all(24),
                                children: [Text(context.t.desktopGuideOutline)],
                              ),
                            ),
                          ),
                        ),
                        child: Text(context.t.desktopGuideViewExample),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
