import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/ask_ai_cubit/ask_ai_cubit.dart';
import '../../../logic/subscription_cubit/usage_limit.dart';
import '../../../utils/utils.dart';
import '../../../utils/desktop_platform.dart';
import '../../pricing/pricing_screen.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/custom_icon_buttons.dart';
import '../../widgets/usage_gate.dart';
import 'sheet_shell.dart';

class AiChatSheet extends StatefulWidget {
  const AiChatSheet({
    super.key,
    required this.controller,
    required this.focusNode,
  });
  final TextEditingController controller;
  final FocusNode focusNode;

  @override
  State<AiChatSheet> createState() => _AiChatSheetState();
}

class _AiChatSheetState extends State<AiChatSheet> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return BlocConsumer<AskAiCubit, AskAiState>(
      listenWhen: (p, c) =>
          p.messages.length != c.messages.length || p.isLoading != c.isLoading,
      listener: (_, _) => _scrollToBottom(),
      builder: (ctx, state) {
        final cubit = ctx.read<AskAiCubit>();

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
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          t.ask_ai_title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: GestureDetector(
                            onTap: state.messages.isEmpty
                                ? null
                                : () {
                                    cubit.clear();
                                    widget.controller.clear();
                                  },
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                shape: BoxShape.circle,
                              ),
                              child: AppIcon(
                                LucideIcons.trash2,
                                size: 20,
                                color: state.messages.isEmpty
                                    ? theme.dividerColor
                                    : Colors.red,
                              ),
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                shape: BoxShape.circle,
                              ),
                              child: AppIcon(
                                LucideIcons.x,
                                size: 20,
                                color: theme.primaryColorDark,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Divider(height: 1, thickness: 0.5, color: theme.dividerColor),

            // Message list
            Flexible(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding,
                  vertical: kDefaultPadding,
                ),
                itemCount: _itemCount(state),
                itemBuilder: (_, i) => _buildItem(ctx, i, state, theme, cubit),
              ),
            ),

            UsageGate(
              builder: (gateContext) {
                final quota = usageLimitFor(kUsageKeyAskAi);
                return ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: isDesktopPlatform
                        ? AiSheetSpace.heightOf(gateContext) * 0.34
                        : double.infinity,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (quota != null)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: isDesktopPlatform
                                  ? 48
                                  : double.infinity,
                            ),
                            child: SingleChildScrollView(
                              child: _QuotaBanner(limit: quota),
                            ),
                          ),
                        // Input bar
                        Container(
                          padding: EdgeInsets.fromLTRB(
                            kDefaultPadding / 2,
                            kDefaultPadding / 2,
                            kDefaultPadding / 2,
                            bottomInset > 0
                                ? kDefaultPadding / 2
                                : bottomPadding + kDefaultPadding / 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            border: Border(
                              top: BorderSide(
                                color: theme.dividerColor,
                                width: 0.5,
                              ),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: kDefaultPadding / 4,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: widget.controller,
                                  focusNode: widget.focusNode,
                                  enabled: quota == null,
                                  maxLines: isDesktopPlatform ? 1 : null,
                                  keyboardType: TextInputType.multiline,
                                  textInputAction: TextInputAction.newline,
                                  style: theme.textTheme.bodyMedium,
                                  decoration: InputDecoration(
                                    hintText: quota == null
                                        ? t.ask_ai_placeholder
                                        : t.usage_quota_exceeded,
                                    hintStyle: theme.textTheme.bodyMedium
                                        ?.copyWith(color: theme.highlightColor),
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: kDefaultPadding / 2 + 2,
                                      vertical: kDefaultPadding / 2,
                                    ),
                                  ),
                                ),
                              ),
                              CustomIconButton(
                                onClicked: () {
                                  if (quota != null || state.isLoading) return;
                                  final msg = widget.controller.text.trim();
                                  if (msg.isEmpty) return;
                                  cubit.send(msg);
                                  widget.controller.clear();
                                },
                                icon: LucideIcons.sendHorizontal,
                                iconColor: Colors.white,
                                vd: 1,
                                size: 20,
                                backgroundColor:
                                    state.isLoading || quota != null
                                    ? theme.dividerColor
                                    : theme.primaryColor,
                                borderRadius: kDefaultPadding / 2 - 2,
                                isLoading: state.isLoading,
                                loadingColor: theme.highlightColor,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  int _itemCount(AskAiState state) =>
      state.messages.length +
      (state.isLoading ? 1 : 0) +
      (state.changedHunkCount > 0 && !state.applied ? 1 : 0) +
      (state.applied ? 1 : 0) +
      (state.error != null ? 1 : 0) +
      (state.messages.isEmpty && !state.isLoading ? 1 : 0);

  Widget _buildItem(
    BuildContext ctx,
    int i,
    AskAiState state,
    ThemeData theme,
    AskAiCubit cubit,
  ) {
    if (state.messages.isEmpty && !state.isLoading) {
      return i == 0
          ? Text(
              t.ask_ai_empty_hint,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.highlightColor,
                height: 1.6,
              ),
            )
          : const SizedBox.shrink();
    }

    if (i < state.messages.length) {
      final msg = state.messages[i];
      return Padding(
        padding: const EdgeInsets.only(bottom: kDefaultPadding),
        child: msg.role == ChatRole.user
            ? AiUserBubble(text: msg.text, theme: theme)
            : AiAssistantBubble(text: msg.text, theme: theme),
      );
    }

    int offset = state.messages.length;

    if (state.isLoading && i == offset) {
      return Padding(
        padding: const EdgeInsets.only(bottom: kDefaultPadding),
        child: AiLoadingBubble(theme: theme),
      );
    }
    if (state.isLoading) offset++;

    if (state.changedHunkCount > 0 && !state.applied && i == offset) {
      return Padding(
        padding: const EdgeInsets.only(bottom: kDefaultPadding / 2),
        child: ReviewChangesButton(
          count: state.changedHunkCount,
          theme: theme,
          onTap: cubit.showDiff,
        ),
      );
    }
    if (state.changedHunkCount > 0 && !state.applied) offset++;

    if (state.applied && i == offset) {
      return Padding(
        padding: const EdgeInsets.only(bottom: kDefaultPadding / 2),
        child: Row(
          children: [
            AppIcon(
              LucideIcons.circleCheck,
              size: 15,
              color: Colors.green[600],
            ),
            const SizedBox(width: kDefaultPadding / 4),
            Text(
              t.ask_ai_changes_applied,
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.green[600],
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    if (state.applied) offset++;

    if (state.error != null && i == offset) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding / 2,
          vertical: kDefaultPadding / 2,
        ),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          border: Border.all(
            color: Colors.red.withValues(alpha: 0.25),
            width: 0.5,
          ),
        ),
        child: Text(
          state.error == 'stale_editor'
              ? t.ask_ai_stale_editor
              : t.ask_ai_error,
          style: theme.textTheme.bodySmall?.copyWith(color: Colors.red),
          textAlign: TextAlign.center,
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class AiAssistantBubble extends StatelessWidget {
  const AiAssistantBubble({super.key, required this.text, required this.theme});
  final String text;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(kDefaultPadding),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding * 0.75),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              top: kDefaultPadding / 4 - 3,
              right: kDefaultPadding / 2,
            ),
            child: AppIcon(
              LucideIcons.sparkles,
              size: 16,
              color: theme.primaryColor,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.65),
            ),
          ),
        ],
      ),
    );
  }
}

class AiUserBubble extends StatelessWidget {
  const AiUserBubble({super.key, required this.text, required this.theme});
  final String text;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final isDark = theme.brightness == Brightness.dark;
    // On phones keep the original screen-relative cap; on tablets measure the
    // actual column so bubbles stay proportional inside the centered sheet.
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: context.isTablet
                ? constraints.maxWidth * 0.75
                : MediaQuery.of(context).size.width * 0.75,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: kDefaultPadding * 0.75,
            vertical: kDefaultPadding / 2,
          ),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE9E9EB),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(kDefaultPadding),
              topRight: Radius.circular(kDefaultPadding),
              bottomLeft: Radius.circular(kDefaultPadding),
              bottomRight: Radius.circular(kDefaultPadding / 4),
            ),
          ),
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
        ),
      ),
    );
  }
}

class AiLoadingBubble extends StatelessWidget {
  const AiLoadingBubble({super.key, required this.theme});
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(kDefaultPadding),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding * 0.75),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: kDefaultPadding / 2),
            child: AppIcon(
              LucideIcons.sparkles,
              size: 16,
              color: theme.primaryColor,
            ),
          ),
          SpinKitThreeBounce(color: theme.primaryColor, size: 16),
        ],
      ),
    );
  }
}

class ReviewChangesButton extends StatelessWidget {
  const ReviewChangesButton({
    super.key,
    required this.count,
    required this.theme,
    required this.onTap,
  });
  final int count;
  final ThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding * 0.75,
          vertical: kDefaultPadding / 2,
        ),
        decoration: BoxDecoration(
          color: theme.primaryColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          border: Border.all(
            color: theme.primaryColor.withValues(alpha: 0.25),
            width: 0.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              LucideIcons.gitCompareArrows,
              size: 15,
              color: theme.primaryColor,
            ),
            const SizedBox(width: kDefaultPadding / 4),
            Flexible(
              child: Text(
                t.ask_ai_review_changes(count: count),
                style: TextStyle(
                  color: theme.primaryColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: kDefaultPadding / 4 - 1),
            AppIcon(
              LucideIcons.chevronRight,
              size: 15,
              color: theme.primaryColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuotaBanner extends StatelessWidget {
  const _QuotaBanner({required this.limit});
  final UsageLimit limit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const amber = kMainColor;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding,
        vertical: kDefaultPadding / 2,
      ),
      color: amber.withValues(alpha: 0.12),
      child: Row(
        children: [
          const AppIcon(LucideIcons.triangleAlert, size: 15, color: amber),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Text(
              limit.message,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.primaryColorDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          if (limit.canUpgrade)
            GestureDetector(
              onTap: () => Navigator.of(context).push(PricingScreen.route()),
              behavior: HitTestBehavior.opaque,
              child: Text(
                t.usage_upgrade,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: amber,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
