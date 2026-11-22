import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/plans_cubit/plans_cubit.dart';
import '../../../models/yakipro_plans_model.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/theme/glass_settings.dart';
import '../../../utils/utils.dart';
import '../../../utils/stripe_handoff.dart';

class PlansProviderRow extends StatelessWidget {
  const PlansProviderRow({
    super.key,
    required this.label,
    required this.enabled,
    required this.canToggle,
    required this.onToggle,
    this.sublabel,
  });

  final String label;
  final String? sublabel;
  final bool enabled;
  final bool canToggle;
  final ValueChanged<bool>? onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding,
        vertical: kDefaultPadding / 2 + 2,
      ),
      child: Row(
        spacing: kDefaultPadding / 4,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (sublabel != null) ...[
                  const SizedBox(height: kDefaultPadding / 4 - 3),
                  Text(
                    sublabel!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IgnorePointer(
            ignoring: !canToggle,
            child: GlassSwitch(
              value: enabled,
              onChanged: onToggle ?? (_) {},
              useOwnLayer: true,
              settings: GlassSettings.glassSwitch(context),
              activeColor: theme.primaryColor,
            ),
          ),
        ],
      ),
    );
  }
}

class PlansAccountRow extends StatelessWidget {
  const PlansAccountRow({
    super.key,
    required this.accountId,
    this.onCopy,
    this.onManage,
    this.busy = false,
  });

  final String accountId;
  final VoidCallback? onCopy;
  final VoidCallback? onManage;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding,
        kDefaultPadding / 2 - 2,
        kDefaultPadding / 2,
        kDefaultPadding / 2 + 2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    accountId,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                      fontFamily: 'monospace',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onCopy != null) ...[
                  const SizedBox(width: 4),
                  InkWell(
                    highlightColor: Colors.transparent,
                    splashColor: Colors.transparent,
                    onTap: onCopy,
                    borderRadius: BorderRadius.circular(6),
                    splashFactory: NoSplash.splashFactory,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        LucideIcons.copy,
                        size: 14,
                        color: theme.highlightColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onManage != null)
            TextButton(
              onPressed: busy ? null : onManage,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.standard,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: kDefaultPadding / 4,
                ),
                minimumSize: const Size(0, 30),
              ),
              child: Text(context.t.plans_stripe_dashboard),
            ),
        ],
      ),
    );
  }
}

class PlansStripeActionRow extends StatefulWidget {
  const PlansStripeActionRow({
    super.key,
    required this.provider,
    required this.isBusy,
    required this.onSetup,
    required this.cubit,
  });

  final YakiProProviderAccount? provider;
  final bool isBusy;
  final VoidCallback onSetup;
  final PlansCubit cubit;

  @override
  State<PlansStripeActionRow> createState() => _PlansStripeActionRowState();
}

class _PlansStripeActionRowState extends State<PlansStripeActionRow> {
  bool _finishLoading = false;

  Future<void> _onFinishSetup() async {
    if (_finishLoading) return;
    setState(() => _finishLoading = true);
    try {
      final opened = await openStripeHandoff(
        request: widget.cubit.finishSetup,
        isCurrent: () => mounted && !widget.cubit.isClosed,
      );
      if (mounted && !opened) {
        BotToastUtils.showError(context.t.plans_finish_setup_failed);
      }
    } finally {
      if (mounted) setState(() => _finishLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSetup = widget.provider?.isSetup ?? false;
    final needsFinish = widget.provider != null && !isSetup;
    final busy = widget.isBusy || _finishLoading;

    final pad = const EdgeInsets.only(
      left: kDefaultPadding,
      right: kDefaultPadding,
      top: kDefaultPadding / 2,
    );

    if (widget.provider == null) {
      return Padding(
        padding: pad,
        child: SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: busy ? null : widget.onSetup,
            child: Text(context.t.plans_connect_stripe),
          ),
        ),
      );
    }

    if (needsFinish) {
      return Padding(
        padding: pad,
        child: SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: busy ? null : _onFinishSetup,
            child: _finishLoading
                ? SpinKitCircle(color: kWhite, size: 18)
                : Text(context.t.plans_finish_setup),
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
