import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:markdown_widget/markdown_widget.dart';

import '../../../logic/ask_ai_cubit/ask_ai_cubit.dart';
import '../../../utils/utils.dart';
import '../../../utils/desktop_platform.dart';
import '../../widgets/app_icon.dart';
import 'sheet_shell.dart';

class AiDiffSheet extends StatelessWidget {
  const AiDiffSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final isDark = theme.brightness == Brightness.dark;

    return BlocBuilder<AskAiCubit, AskAiState>(
      builder: (ctx, state) {
        final cubit = ctx.read<AskAiCubit>();
        final changedHunks = state.hunks.where((h) => h.isChanged).toList();

        return aiShell(
          context: context,
          theme: theme,
          children: [
            // Header
            Builder(
              builder: (headerContext) => ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: isDesktopPlatform
                      ? AiSheetSpace.heightOf(headerContext) * 0.36
                      : double.infinity,
                ),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      kDefaultPadding,
                      kDefaultPadding,
                      kDefaultPadding,
                      kDefaultPadding / 2,
                    ),
                    child: DiffSheetHeader(
                      title:
                          '${changedHunks.length} ${t.diff_viewer_title.toUpperCase()}',
                      theme: theme,
                      onAcceptAll: () async => cubit.acceptAll(),
                      onRejectAll: cubit.rejectAll,
                    ),
                  ),
                ),
              ),
            ),
            Divider(height: 1, thickness: 0.5, color: theme.dividerColor),
            Flexible(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  kDefaultPadding,
                  kDefaultPadding * 0.75,
                  kDefaultPadding,
                  kDefaultPadding,
                ),
                itemCount: changedHunks.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: kDefaultPadding / 2),
                itemBuilder: (_, i) {
                  final hunk = changedHunks[i];
                  final globalIdx = state.hunks.indexOf(hunk);
                  return DiffHunkCard(
                    hunk: hunk,
                    isDark: isDark,
                    theme: theme,
                    onToggle: (v) => cubit.toggleHunk(globalIdx, v),
                  );
                },
              ),
            ),
            SizedBox(height: bottomPadding),
          ],
        );
      },
    );
  }
}

class DiffSheetHeader extends StatelessWidget {
  const DiffSheetHeader({
    super.key,
    required this.title,
    required this.theme,
    required this.onAcceptAll,
    required this.onRejectAll,
    @visibleForTesting this.isDesktop,
  });

  final String title;
  final ThemeData theme;
  final VoidCallback onAcceptAll, onRejectAll;
  final bool? isDesktop;

  @override
  Widget build(BuildContext context) {
    final star = Text(
      '✦ ',
      style: TextStyle(color: theme.primaryColor, fontSize: 13),
    );
    final label = Text(
      title,
      style: theme.textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: theme.primaryColor,
        letterSpacing: 0.4,
      ),
    );
    final buttons = [
      _DiffActionBtn(
        label: t.diff_viewer_accept_all,
        filled: true,
        icon: LucideIcons.check,
        onTap: onAcceptAll,
        theme: theme,
      ),
      _DiffActionBtn(
        label: t.diff_viewer_reject_all,
        filled: false,
        icon: LucideIcons.x,
        onTap: onRejectAll,
        theme: theme,
      ),
    ];

    if (isDesktop ?? isDesktopPlatform) {
      return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: kDefaultPadding / 2,
        runSpacing: kDefaultPadding / 2,
        children: [
          star,
          label,
          buttons.first,
          const SizedBox(width: kDefaultPadding / 2),
          buttons.last,
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          star,
          Expanded(child: label),
          const SizedBox(width: kDefaultPadding / 2),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.65),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: kDefaultPadding / 2,
              runSpacing: kDefaultPadding / 2,
              children: buttons,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiffActionBtn extends StatelessWidget {
  const _DiffActionBtn({
    required this.label,
    required this.filled,
    required this.icon,
    required this.onTap,
    required this.theme,
  });

  final String label;
  final bool filled;
  final IconData icon;
  final VoidCallback onTap;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final isDark = theme.brightness == Brightness.dark;
    final fgColor = filled
        ? Colors.white
        : (isDark ? Colors.white70 : Colors.black54);
    final borderColor = filled
        ? Colors.transparent
        : (isDark ? Colors.white38 : Colors.black26);

    return InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding * 0.75,
          vertical: kDefaultPadding / 4 + 1,
        ),
        decoration: BoxDecoration(
          color: filled ? theme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: fgColor),
            const SizedBox(width: kDefaultPadding / 4),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: fgColor,
                  fontWeight: filled ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DiffHunkCard extends StatelessWidget {
  const DiffHunkCard({
    super.key,
    required this.hunk,
    required this.isDark,
    required this.theme,
    required this.onToggle,
  });

  final DiffHunk hunk;
  final bool isDark;
  final ThemeData theme;
  final ValueChanged<bool> onToggle;

  MarkdownConfig _mdConfig({required bool isRemoved}) {
    final base = isDark
        ? MarkdownConfig.darkConfig
        : MarkdownConfig.defaultConfig;
    const textColor = kWhite;
    final deco = isRemoved ? TextDecoration.lineThrough : null;
    return base.copy(
      configs: [
        PConfig(
          textStyle: TextStyle(
            color: textColor,
            height: 1.65,
            fontSize: 14,
            decoration: deco,
            decorationColor: textColor,
            decorationThickness: 1.5,
          ),
        ),
        H1Config(
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w700,
            decoration: deco,
          ),
        ),
        H2Config(
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w600,
            decoration: deco,
          ),
        ),
        H3Config(
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w600,
            decoration: deco,
          ),
        ),
      ],
    );
  }

  Widget _diffBlock({
    required bool isRemoved,
    required String data,
    required BuildContext context,
    bool roundTop = false,
    bool roundBottom = false,
  }) {
    final decided = hunk.decided;
    final bgColor = isRemoved
        ? kRed.withValues(alpha: 0.07)
        : kGreen.withValues(alpha: 0.07);
    final radius = kDefaultPadding / 2;
    final borderRadius = BorderRadius.only(
      topLeft: roundTop ? Radius.circular(radius) : Radius.zero,
      topRight: roundTop ? Radius.circular(radius) : Radius.zero,
      bottomLeft: roundBottom ? Radius.circular(radius) : Radius.zero,
      bottomRight: roundBottom ? Radius.circular(radius) : Radius.zero,
    );

    return Container(
      decoration: BoxDecoration(color: bgColor, borderRadius: borderRadius),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 5,
            child: Container(
              decoration: BoxDecoration(
                color: isRemoved ? kRed : kGreen,
                borderRadius: BorderRadius.only(
                  topLeft: roundTop ? Radius.circular(radius) : Radius.zero,
                  bottomLeft: roundBottom
                      ? Radius.circular(radius)
                      : Radius.zero,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              15,
              kDefaultPadding / 2 - 2,
              kDefaultPadding / 2 + 2,
              kDefaultPadding / 2 - 2,
            ),
            child: Column(
              children: [
                MarkdownWidget(
                  data: data,
                  config: _mdConfig(isRemoved: isRemoved),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                ),
                Divider(thickness: 0.5, color: theme.disabledColor),
                decided
                    ? Row(
                        children: [
                          AppIcon(
                            hunk.accepted ? LucideIcons.check : LucideIcons.x,
                            size: 12,
                            color: theme.highlightColor,
                          ),
                          const SizedBox(width: kDefaultPadding / 4),
                          Text(
                            hunk.accepted
                                ? t.diff_viewer_accepted
                                : t.diff_viewer_rejected,
                            style: TextStyle(
                              color: theme.highlightColor,
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      )
                    : Wrap(
                        spacing: kDefaultPadding / 2,
                        runSpacing: kDefaultPadding / 2,
                        children: [
                          _HunkBtn(
                            label: t.diff_viewer_accept,
                            filled: true,
                            icon: LucideIcons.check,
                            onTap: () => onToggle(true),
                            theme: theme,
                          ),
                          const SizedBox(width: kDefaultPadding / 2),
                          _HunkBtn(
                            label: t.diff_viewer_reject,
                            filled: false,
                            icon: LucideIcons.x,
                            onTap: () => onToggle(false),
                            theme: theme,
                          ),
                        ],
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final decided = hunk.decided;
    final hasOld = hunk.originalParagraph != null;
    final hasNew = hunk.revisedParagraph != null;

    return Opacity(
      opacity: decided ? 0.45 : 1.0,
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          border: Border.all(color: theme.dividerColor, width: 0.5),
        ),
        clipBehavior: Clip.hardEdge,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasOld)
              _diffBlock(
                isRemoved: true,
                data: hunk.originalParagraph!,
                roundTop: true,
                roundBottom: !hasNew,
                context: context,
              ),
            if (hasNew)
              _diffBlock(
                isRemoved: false,
                data: hunk.revisedParagraph!,
                roundTop: !hasOld,
                roundBottom: true,
                context: context,
              ),
          ],
        ),
      ),
    );
  }
}

class _HunkBtn extends StatelessWidget {
  const _HunkBtn({
    required this.label,
    required this.filled,
    required this.icon,
    required this.onTap,
    required this.theme,
  });

  final String label;
  final bool filled;
  final IconData icon;
  final VoidCallback onTap;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final color = filled ? theme.primaryColor : theme.highlightColor;
    return InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding * 0.75,
          vertical: kDefaultPadding / 4 + 1,
        ),
        decoration: BoxDecoration(
          color: filled ? theme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          border: filled ? null : Border.all(color: color, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: filled ? Colors.white : color),
            const SizedBox(width: kDefaultPadding / 4),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: filled ? Colors.white : color,
                  fontSize: 12,
                  fontWeight: filled ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
