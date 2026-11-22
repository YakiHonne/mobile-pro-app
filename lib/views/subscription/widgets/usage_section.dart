import '../../widgets/adaptive_modal.dart';
import '../../../utils/theme/no_hover_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/subscription_cubit/subscription_cubit.dart';
import '../../../models/yakipro_subscription_model.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/theme/custom/buttons_theme.dart';
import '../../../utils/utils.dart';
import '../../settings/widgets/settings_primitives.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/custom_icon_buttons.dart';

class UsageSection extends StatefulWidget {
  const UsageSection({super.key, required this.onUpgrade});
  final VoidCallback onUpgrade;

  @override
  State<UsageSection> createState() => _UsageSectionState();
}

class _UsageSectionState extends State<UsageSection> {
  @override
  void initState() {
    super.initState();
    subscriptionCubit.loadRedeemCodes();
  }

  void _onDeniedRequest() {
    final message = switch (subscriptionCubit.codeRequestBlock()) {
      CodeRequestBlock.notLoggedIn => context.t.points_request_login,
      CodeRequestBlock.insufficientPoints => context.t.points_insufficient_code,
      CodeRequestBlock.limitReached => context.t.points_request_limit,
      null => '',
    };
    if (message.isNotEmpty) {
      BotToastUtils.showInformation(message);
    }
  }

  /// The messages are read before the await: arguments evaluate left to right,
  /// so reading them after would touch a possibly-unmounted context.
  Future<void> _requestCode() async {
    final success = context.t.points_request_success;
    final failure = context.t.points_request_error;
    final result = await subscriptionCubit.requestRedeemCode();
    if (!mounted) return;
    result.ok
        ? BotToastUtils.showSuccess(success)
        : BotToastUtils.showError(result.serverMessage ?? failure);
  }

  Future<void> _redeemCode(YakiProRedeemCode code) async {
    final lightningAddress = await showAdaptiveModal<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (_) => const _RedeemCodeSheet(),
    );
    if (!mounted || lightningAddress == null || lightningAddress.isEmpty) {
      return;
    }
    final success = context.t.points_redeem_success;
    final failure = context.t.points_redeem_error;
    final result = await subscriptionCubit.redeemCode(
      code: code.code,
      lightningAddress: lightningAddress,
    );
    if (!mounted) return;
    result.ok
        ? BotToastUtils.showSuccess(success)
        : BotToastUtils.showError(result.serverMessage ?? failure);
  }

  @override
  Widget build(BuildContext context) {
    // No buildWhen: the redeem-code list and its in-flight flags now live in
    // this state too, and each drives a spinner here. Equatable dedupes.
    return BlocBuilder<SubscriptionCubit, SubscriptionState>(
      bloc: subscriptionCubit,
      builder: (context, state) {
        final s = state.subscriptionStatus;
        final showRedeemCodes = s != null && s.active && !s.inTrial;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildUsageList(context, state),
            if (showRedeemCodes) ...[
              if (!isDesktopPlatform)
                SettingsSectionLabel(context.t.points_redeem_codes),
              _RedeemCodesSection(
                codes: state.redeemCodes,
                loading: state.codesLoading,
                requesting: state.requestingCode,
                redeemingCode: state.redeemingCode,
                canRequest: subscriptionCubit.codeRequestBlock() == null,
                onRequest: _requestCode,
                onDenied: _onDeniedRequest,
                onRedeem: _redeemCode,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildUsageList(BuildContext context, SubscriptionState state) {
    if (state.usageRefreshing && state.usageData == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(kDefaultPadding * 2),
          child: SpinKitThreeBounce(
            color: Theme.of(context).primaryColor,
            size: 24,
          ),
        ),
      );
    }

    final items = state.usageData?.items ?? [];

    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(kDefaultPadding * 2),
          child: Text(
            context.t.sub_usage_load_error,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).highlightColor,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (isDesktopPlatform) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 560 ? 2 : 1;
          return Padding(
            padding: const EdgeInsets.all(kDefaultPadding),
            child: Column(
              children: [
                for (var start = 0; start < items.length; start += columns) ...[
                  if (start > 0) const SizedBox(height: kDefaultPadding / 2),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var column = 0; column < columns; column++) ...[
                          if (column > 0)
                            const SizedBox(width: kDefaultPadding / 2),
                          Expanded(
                            child: start + column < items.length
                                ? _UsageRow(
                                    item: items[start + column],
                                    onUpgrade: widget.onUpgrade,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );
    }

    if (context.isTablet) {
      return GridView.builder(
        padding: const EdgeInsets.all(kDefaultPadding),
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: kDefaultPadding / 2,
          crossAxisSpacing: kDefaultPadding / 2,
          childAspectRatio: 2.0,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) =>
            _UsageRow(item: items[i], onUpgrade: widget.onUpgrade),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(kDefaultPadding),
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: kDefaultPadding / 2),
      itemBuilder: (context, i) =>
          _UsageRow(item: items[i], onUpgrade: widget.onUpgrade),
    );
  }
}

class _UsageRow extends StatelessWidget {
  const _UsageRow({required this.item, required this.onUpgrade});

  final YakiProUsageItem item;
  final VoidCallback onUpgrade;

  String _fmtResetIn(BuildContext context) {
    if (item.resetAt == 0) {
      return '';
    }
    final dt = DateTime.fromMillisecondsSinceEpoch(item.resetAt * 1000);
    final diff = dt.difference(DateTime.now());
    if (diff.isNegative || diff.inMinutes < 1) {
      return context.t.sub_usage_resets_soon;
    }
    if (diff.inDays >= 1) {
      return context.t.sub_usage_resets_in(time: '${diff.inDays}d');
    }
    if (diff.inHours >= 1) {
      return context.t.sub_usage_resets_in(time: '${diff.inHours}h');
    }
    return context.t.sub_usage_resets_in(time: '${diff.inMinutes}m');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hintColor = theme.highlightColor;
    final primaryColor = theme.primaryColor;
    final textTheme = theme.textTheme;

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding * 0.75),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.label,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (item.isUnlimited)
                _Badge(
                  label: context.t.sub_usage_unlimited,
                  color: Colors.green,
                )
              else if (item.isLocked)
                _Badge(
                  label: context.t.sub_usage_locked,
                  color: Colors.red.shade400,
                ),
            ],
          ),
          if (item.isLocked) ...[
            const SizedBox(height: kDefaultPadding / 2),
            GestureDetector(
              onTap: onUpgrade,
              child: Text(
                context.t.sub_usage_upgrade_prompt,
                style: textTheme.bodySmall?.copyWith(
                  color: primaryColor,
                  decoration: TextDecoration.underline,
                  decorationColor: primaryColor,
                ),
              ),
            ),
          ] else if (!item.isUnlimited) ...[
            const SizedBox(height: kDefaultPadding / 2),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: (item.percentage / 100).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: hintColor.withValues(alpha: 0.15),
                valueColor: AlwaysStoppedAnimation<Color>(
                  item.percentage >= 90 ? Colors.orange : primaryColor,
                ),
              ),
            ),
            const SizedBox(height: kDefaultPadding / 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${item.percentage.toStringAsFixed(0)}%',
                  style: textTheme.labelSmall?.copyWith(color: hintColor),
                ),
                if (item.resetAt != 0)
                  Text(
                    _fmtResetIn(context),
                    style: textTheme.labelSmall?.copyWith(color: hintColor),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2,
        vertical: kDefaultPadding / 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── Redeem Code Sheet ────────────────────────────────────────────────────────

class _RedeemCodeSheet extends StatefulWidget {
  const _RedeemCodeSheet();

  @override
  State<_RedeemCodeSheet> createState() => _RedeemCodeSheetState();
}

class _RedeemCodeSheetState extends State<_RedeemCodeSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    final address = _controller.text.trim();
    if (address.isEmpty) {
      return;
    }
    Navigator.of(context).pop(address);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(0, 0, 0, viewInsets),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(
                top: kDefaultPadding / 2 + 2,
                bottom: kDefaultPadding / 2 - 2,
              ),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kDefaultPadding,
              kDefaultPadding / 2,
              kDefaultPadding,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t.points_redeem_action,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: kDefaultPadding / 4),
                Text(
                  context.t.points_enter_lightning,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: kDefaultPadding),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
            child: TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                hintText: 'user@wallet.com',
                prefixIcon: AppIcon(
                  LucideIcons.zap,
                  color: theme.highlightColor,
                  size: 20,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kDefaultPadding,
              kDefaultPadding,
              kDefaultPadding,
              kDefaultPadding,
            ),
            child: Row(
              spacing: kDefaultPadding / 2,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.t.cancel.capitalizeFirst()),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: TextButton(
                    onPressed: _confirm,
                    child: Text(context.t.points_redeem_action),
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

// ── Redeem Codes Section ─────────────────────────────────────────────────────

class _RedeemCodesSection extends StatelessWidget {
  const _RedeemCodesSection({
    required this.codes,
    required this.loading,
    required this.requesting,
    required this.redeemingCode,
    required this.canRequest,
    required this.onRequest,
    required this.onDenied,
    required this.onRedeem,
  });

  final List<YakiProRedeemCode> codes;
  final bool loading;
  final bool requesting;
  final String? redeemingCode;
  final bool canRequest;
  final VoidCallback onRequest;
  final VoidCallback onDenied;
  final ValueChanged<YakiProRedeemCode> onRedeem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final disabled = !canRequest;
    final requestButton = OutlinedButton.icon(
      onPressed: requesting
          ? null
          : disabled
          ? onDenied
          : onRequest,
      style:
          OutlinedButton.styleFrom(
            foregroundColor: disabled ? theme.dividerColor : theme.primaryColor,
            side: BorderSide(
              color: disabled ? theme.dividerColor : theme.primaryColor,
              width: 1.5,
            ),
            shape: const StadiumBorder(),
          ).copyWith(
            overlayColor: noHoverOverlay(
              Theme.of(context).colorScheme.onSurface,
            ),
          ),
      icon: requesting
          ? SpinKitCircle(color: theme.primaryColor, size: 14)
          : const AppIcon(LucideIcons.plus, size: 18),
      label: Text(context.t.points_request_code),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isDesktopPlatform)
            Padding(
              padding: const EdgeInsets.only(top: kDefaultPadding / 2),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: kDefaultPadding,
                runSpacing: kDefaultPadding / 2,
                children: [
                  Text(
                    context.t.points_redeem_codes.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.highlightColor,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  requestButton,
                ],
              ),
            )
          else
            SizedBox(width: double.infinity, child: requestButton),
          if (loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: kDefaultPadding),
              child: Center(
                child: SpinKitCircle(color: theme.primaryColorDark, size: 32),
              ),
            )
          else if (codes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: kDefaultPadding / 2,
              ),
              child: Text(
                context.t.points_no_codes,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            )
          else
            Container(
              margin: const EdgeInsets.only(top: kDefaultPadding / 2),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(kSettingsGroupRadius),
                border: Border.all(color: theme.dividerColor, width: 0.5),
              ),
              child: Column(
                children: [
                  for (int i = 0; i < codes.length; i++) ...[
                    _RedeemCodeRow(
                      code: codes[i],
                      isRedeeming: redeemingCode == codes[i].code,
                      onRedeem: () => onRedeem(codes[i]),
                    ),
                    if (i < codes.length - 1)
                      Divider(
                        height: 0.5,
                        thickness: 0.5,
                        indent: kDefaultPadding,
                        color: theme.dividerColor,
                      ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: kDefaultPadding / 2),
        ],
      ),
    );
  }
}

class _RedeemCodeRow extends StatelessWidget {
  const _RedeemCodeRow({
    required this.code,
    required this.isRedeeming,
    required this.onRedeem,
  });

  final YakiProRedeemCode code;
  final bool isRedeeming;
  final VoidCallback onRedeem;

  /// "1000" → "1k", "1500" → "1.5k", "250" → "250".
  String _fmtSats(int amount) {
    if (amount >= 1000) {
      final k = amount / 1000;
      final s = k == k.roundToDouble()
          ? k.round().toString()
          : k.toStringAsFixed(1);
      return '${s}k';
    }
    return '$amount';
  }

  void _copyCode(BuildContext context) {
    Clipboard.setData(ClipboardData(text: code.code));
    BotToastUtils.showSuccess(context.t.nwcCopied);
  }

  Widget _useButton(BuildContext context) {
    final theme = Theme.of(context);
    return TextButton(
      onPressed: onRedeem,
      style: TbuttonsTheme.solidTextButtonStyle(Theme.of(context).primaryColor),
      child: Text(
        context.t.points_code_use,
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRedeemed = code.status;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding,
        vertical: kDefaultPadding * 0.75,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  code.code,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'worth ${_fmtSats(code.amount)} sats. '
                  '${isRedeemed ? context.t.points_code_used : context.t.points_code_unused}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isRedeemed ? Colors.green : theme.highlightColor,
                  ),
                ),
              ],
            ),
          ),
          if (!isRedeemed)
            isRedeeming
                ? SpinKitCircle(color: theme.primaryColor, size: 16)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _useButton(context),
                      const SizedBox(width: kDefaultPadding / 4),
                      CustomIconButton(
                        icon: LucideIcons.copy,
                        size: 16,
                        backgroundColor: Colors.transparent,
                        iconColor: theme.highlightColor,
                        onClicked: () => _copyCode(context),
                      ),
                    ],
                  ),
        ],
      ),
    );
  }
}
