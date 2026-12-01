import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

Future<void> maybeShowManageSubsTour(BuildContext context) async {
  if (localDatabaseRepository.getSeenManageSubsTour()) return;
  await localDatabaseRepository.setSeenManageSubsTour();
  if (!context.mounted) return;
  await showManageSubsTour(context);
}

Future<void> showManageSubsTour(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black87,
    builder: (_) => const _ManageSubsTourDialog(),
  );
}

class _TourStep {
  const _TourStep({
    required this.title,
    required this.subtitle,
    required this.mockup,
  });

  final String title;
  final String subtitle;
  final WidgetBuilder mockup;
}

class _ManageSubsTourDialog extends StatefulWidget {
  const _ManageSubsTourDialog();

  @override
  State<_ManageSubsTourDialog> createState() => _ManageSubsTourDialogState();
}

class _ManageSubsTourDialogState extends State<_ManageSubsTourDialog> {
  final _pageCtrl = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  List<_TourStep> _steps(BuildContext context) => [
    _TourStep(
      title: context.t.subs_tour_relay_title,
      subtitle: context.t.subs_tour_relay_subtitle,
      mockup: (_) => const _RelayListMock(),
    ),
    _TourStep(
      title: context.t.subs_tour_invite_title,
      subtitle: context.t.subs_tour_invite_subtitle,
      mockup: (_) => const _InviteMock(),
    ),
    _TourStep(
      title: context.t.subs_tour_autojoin_title,
      subtitle: context.t.subs_tour_autojoin_subtitle,
      mockup: (_) => const _AutoJoinMock(),
    ),
    _TourStep(
      title: context.t.subs_tour_delegation_title,
      subtitle: context.t.subs_tour_delegation_subtitle,
      mockup: (_) => const _DelegationMock(),
    ),
    _TourStep(
      title: context.t.subs_tour_tabs_title,
      subtitle: context.t.subs_tour_tabs_subtitle,
      mockup: (_) => const _TabsMock(),
    ),
  ];

  void _next(int total) {
    if (_page == total - 1) {
      Navigator.of(context).pop();
      return;
    }
    _pageCtrl.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _previous() {
    _pageCtrl.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final steps = _steps(context);
    final isLast = _page == steps.length - 1;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(kDefaultPadding),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(kDefaultPadding),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.all(kDefaultPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  for (var i = 0; i < steps.length; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= _page
                              ? theme.primaryColor
                              : theme.dividerColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: kDefaultPadding),
              SizedBox(
                height: 220,
                child: PageView.builder(
                  controller: _pageCtrl,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: steps.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) => Padding(
                    key: ValueKey(i),
                    padding: const EdgeInsets.symmetric(
                      horizontal: kDefaultPadding / 4,
                    ),
                    child: steps[i].mockup(context),
                  ),
                ),
              ),
              const SizedBox(height: kDefaultPadding),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Column(
                  key: ValueKey(_page),
                  children: [
                    Text(
                      steps[_page].title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: kDefaultPadding / 4),
                    Text(
                      steps[_page].subtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.hintColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: kDefaultPadding),
              Row(
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.comfortable,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      context.t.subs_tour_skip,
                      style: TextStyle(color: theme.hintColor),
                    ),
                  ),
                  const Spacer(),
                  if (_page > 0) ...[
                    TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: theme.cardColor,
                        padding: const EdgeInsets.symmetric(
                          horizontal: kDefaultPadding / 2,
                        ),
                        visualDensity: VisualDensity.comfortable,
                      ),
                      onPressed: _previous,
                      child: Text(
                        context.t.subs_tour_previous,
                        style: TextStyle(color: theme.hintColor),
                      ),
                    ),
                    const SizedBox(width: kDefaultPadding / 4),
                  ],
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: kDefaultPadding,
                      ),
                      visualDensity: VisualDensity.comfortable,
                    ),
                    onPressed: () => _next(steps.length),
                    child: Text(
                      isLast
                          ? context.t.subs_tour_done
                          : context.t.subs_tour_next,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Reveal extends StatefulWidget {
  const _Reveal({required this.delay, required this.child});

  final Duration delay;
  final Widget child;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> {
  bool _visible = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      offset: _visible ? Offset.zero : const Offset(0, 0.2),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: _visible ? 1 : 0,
        duration: const Duration(milliseconds: 350),
        child: widget.child,
      ),
    );
  }
}

class _PopIn extends StatefulWidget {
  const _PopIn({required this.child});

  final Widget child;

  @override
  State<_PopIn> createState() => _PopInState();
}

class _PopInState extends State<_PopIn> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _visible ? 1 : 0.92,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      child: AnimatedOpacity(
        opacity: _visible ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        child: widget.child,
      ),
    );
  }
}

class _MiniToggle extends StatelessWidget {
  const _MiniToggle({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      width: 36,
      height: 21,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: value ? kGreen : theme.dividerColor,
        borderRadius: BorderRadius.circular(11),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 16,
          height: 16,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 2,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MockRow extends StatelessWidget {
  const _MockRow({
    required this.label,
    this.highlighted = false,
    this.trailing,
  });

  final String label;
  final bool highlighted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2,
        vertical: kDefaultPadding / 2 - 4,
      ),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(kDefaultPadding),
        border: Border.all(
          color: highlighted ? theme.primaryColor : theme.dividerColor,
          width: highlighted ? 1.5 : 0.5,
        ),
      ),
      child: Row(
        children: [
          AppIcon(LucideIcons.server, size: 16, color: theme.hintColor),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _PremiumCardMock extends StatelessWidget {
  const _PremiumCardMock();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding / 2 + 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 4),
        border: Border.all(
          color: theme.primaryColor.withValues(alpha: isDark ? 0.5 : 0.35),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.primaryColor.withValues(alpha: isDark ? 0.22 : 0.12),
            theme.primaryColor.withValues(alpha: 0.02),
          ],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.primaryColor.withValues(alpha: 0.15),
            ),
            child: AppIcon(
              LucideIcons.crown,
              size: 17,
              color: theme.primaryColor,
            ),
          ),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t.relays_featured_title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'premium.yakihonne.com',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.hintColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: kDefaultPadding / 4),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: kDefaultPadding / 2 - 2,
              vertical: kDefaultPadding / 4 - 1,
            ),
            decoration: BoxDecoration(
              color: kGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(kDefaultPadding),
              border: Border.all(color: kGreen.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppIcon(LucideIcons.check, size: 11, color: kGreen),
                const SizedBox(width: 3),
                Text(
                  context.t.relays_featured_active,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: kGreen,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RelayListMock extends StatelessWidget {
  const _RelayListMock();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const _PopIn(child: _PremiumCardMock()),
        const SizedBox(height: kDefaultPadding / 2),
        _Reveal(
          delay: const Duration(milliseconds: 300),
          child: const _MockRow(
            label: 'relay.example.com',
            trailing: AppIcon(LucideIcons.x, size: 16, color: kRed),
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2 - 4),
        _Reveal(
          delay: const Duration(milliseconds: 450),
          child: const _MockRow(
            label: 'nos.lol',
            trailing: AppIcon(LucideIcons.x, size: 16, color: kRed),
          ),
        ),
      ],
    );
  }
}

class _InviteMock extends StatefulWidget {
  const _InviteMock();

  @override
  State<_InviteMock> createState() => _InviteMockState();
}

class _InviteMockState extends State<_InviteMock> {
  static const _code = '7F2A-9KDQ';

  Timer? _typeTimer;
  Timer? _cursorTimer;
  int _typed = 0;
  bool _cursorOn = true;

  bool get _joined => _typed >= _code.length;

  @override
  void initState() {
    super.initState();
    _cursorTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() => _cursorOn = !_cursorOn);
    });
    _typeTimer = Timer(const Duration(milliseconds: 500), _typeNext);
  }

  void _typeNext() {
    if (!mounted) return;
    setState(() => _typed++);
    if (_typed < _code.length) {
      _typeTimer = Timer(const Duration(milliseconds: 90), _typeNext);
    }
  }

  @override
  void dispose() {
    _typeTimer?.cancel();
    _cursorTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _MockRow(
          label: 'creator.relay',
          highlighted: true,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppIcon(LucideIcons.crown, size: 16, color: kMainColor),
              const SizedBox(width: kDefaultPadding / 2),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Container(
                  key: ValueKey(_joined),
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding / 2 - 2,
                    vertical: kDefaultPadding / 4 - 1,
                  ),
                  decoration: BoxDecoration(
                    color: _joined ? kGreen.withValues(alpha: 0.15) : null,
                    border: _joined ? null : Border.all(color: kMainColor),
                    borderRadius: BorderRadius.circular(kDefaultPadding),
                  ),
                  child: Text(
                    _joined
                        ? context.t.subs_tour_mock_member
                        : context.t.subs_tour_mock_join_relay,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _joined ? kGreen : kMainColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: kDefaultPadding / 2,
            vertical: kDefaultPadding / 2 - 4,
          ),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(kDefaultPadding),
            border: Border.all(color: theme.dividerColor, width: 0.5),
          ),
          child: Row(
            children: [
              Text(
                context.t.subs_tour_mock_invitation_code,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.hintColor,
                ),
              ),
              const Spacer(),
              Text(
                _code.substring(0, _typed),
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                ),
              ),
              AnimatedOpacity(
                opacity: !_joined && _cursorOn ? 1 : 0,
                duration: const Duration(milliseconds: 100),
                child: Text(
                  '|',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.primaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AutoJoinMock extends StatefulWidget {
  const _AutoJoinMock();

  @override
  State<_AutoJoinMock> createState() => _AutoJoinMockState();
}

class _AutoJoinMockState extends State<_AutoJoinMock> {
  bool _on = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _on = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: _PopIn(
        child: _MockRow(
          label: 'premium.yakihonne.com',
          highlighted: true,
          trailing: _MiniToggle(value: _on),
        ),
      ),
    );
  }
}

class _DelegationMock extends StatelessWidget {
  const _DelegationMock();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _PopIn(
          child: _MockRow(
            label: 'premium.yakihonne.com',
            highlighted: true,
            trailing: _MiniToggle(value: true),
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        Text(
          context.t.subs_tour_mock_your_subscribers,
          style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor),
        ),
        const SizedBox(height: kDefaultPadding / 4),
        _Reveal(
          delay: const Duration(milliseconds: 300),
          child: const _SubscriberMockRow(name: 'nostr_writer'),
        ),
        const SizedBox(height: kDefaultPadding / 2 - 4),
        _Reveal(
          delay: const Duration(milliseconds: 700),
          child: const _SubscriberMockRow(name: 'zap_enjoyer'),
        ),
      ],
    );
  }
}

class _SubscriberMockRow extends StatelessWidget {
  const _SubscriberMockRow({required this.name, this.trailing});

  final String name;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2,
        vertical: kDefaultPadding / 2 - 4,
      ),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(kDefaultPadding),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Row(
        children: [
          const AppIcon(LucideIcons.circleUser, size: 18, color: kMainColor),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Text(
              name,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          trailing ??
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.t.subs_tour_mock_added_for_you,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: kGreen,
                    ),
                  ),
                  const SizedBox(width: kDefaultPadding / 4),
                  const AppIcon(LucideIcons.check, size: 16, color: kGreen),
                ],
              ),
        ],
      ),
    );
  }
}

class _TabsMock extends StatelessWidget {
  const _TabsMock();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(kDefaultPadding),
            border: Border.all(color: theme.dividerColor, width: 0.5),
          ),
          child: Row(
            children: [
              Expanded(
                child: _TabSegment(
                  label: context.t.subs_tab_delegated,
                  selected: true,
                ),
              ),
              Expanded(child: _TabSegment(label: context.t.subs_tab_direct)),
              Expanded(child: _TabSegment(label: context.t.subs_tab_payments)),
            ],
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        _Reveal(
          delay: const Duration(milliseconds: 200),
          child: _SubscriberMockRow(
            name: 'nostr_writer',
            trailing: _StatusPill(
              label: context.t.subs_tour_mock_active,
              color: kGreen,
            ),
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2 - 4),
        _Reveal(
          delay: const Duration(milliseconds: 500),
          child: _SubscriberMockRow(
            name: 'zap_enjoyer',
            trailing: _StatusPill(
              label: context.t.subs_tour_mock_canceling,
              color: theme.hintColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _TabSegment extends StatelessWidget {
  const _TabSegment({required this.label, this.selected = false});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.all(2),
      padding: const EdgeInsets.symmetric(vertical: kDefaultPadding / 4),
      decoration: BoxDecoration(
        color: selected ? theme.primaryColor : Colors.transparent,
        borderRadius: BorderRadius.circular(kDefaultPadding),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? Colors.white : theme.hintColor,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2 - 2,
        vertical: kDefaultPadding / 4 - 1,
      ),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(kDefaultPadding),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
