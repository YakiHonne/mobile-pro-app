import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/subscribers_cubit/subscribers_cubit.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../pricing/premium_gate.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/response_snackbar.dart';

class FeaturedRelayCard extends StatefulWidget {
  const FeaturedRelayCard({super.key});

  @override
  State<FeaturedRelayCard> createState() => _FeaturedRelayCardState();
}

class _FeaturedRelayCardState extends State<FeaturedRelayCard> {
  bool _busy = false;

  Future<void> _join() async {
    if (!requireSubscription(context)) return;

    final cubit = context.read<SubscribersCubit>();
    final success = context.t.relays_featured_success;
    final failed = context.t.relays_featured_failed;

    setState(() => _busy = true);
    final ok = await SubscribersCubit.ensureForcedRelay();
    if (!mounted) return;
    setState(() => _busy = false);

    if (ok) {
      BotToastUtils.showSuccess(success);
      cubit.load();
    } else {
      BotToastUtils.showError(failed);
    }
  }

  Future<void> _confirmRemove() async {
    final cubit = context.read<SubscribersCubit>();
    final removeFailed = context.t.relays_remove_failed;

    await showCupertinoCustomDialogue(
      context: context,
      title: context.t.relays_remove_title,
      description: context.t.relays_remove_desc,
      buttonText: context.t.relays_remove_confirm,
      buttonTextColor: kRed,
      onClicked: () {
        Navigator.of(context).pop();
        cubit.removeRelay(yakiProPremiumDefaultRelay).then((ok) {
          if (!ok) BotToastUtils.showError(removeFailed);
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return BlocBuilder<SubscribersCubit, SubscribersState>(
      buildWhen: (p, c) =>
          p.relayRows != c.relayRows ||
          p.allowedRelaysList != c.allowedRelaysList,
      builder: (context, state) {
        final row = state.relayRows
            .where((r) => r.url == yakiProPremiumDefaultRelay)
            .firstOrNull;
        final isActive =
            row?.memberStatus == RelayMemberStatus.member &&
            row?.isDelegated == true;
        // Membership isn't known until the check lands; showing "Join" here
        // tells an already-joined user the wrong thing on every cold start.
        // No row at all means the relay isn't in their list — that's a
        // definite "not joined", not a pending check.
        final isChecking =
            row != null &&
            !isActive &&
            (row.memberStatus == RelayMemberStatus.unknown ||
                row.memberStatus == RelayMemberStatus.checking);

        return Container(
          padding: const EdgeInsets.all(kDefaultPadding / 2 + 4),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.primaryColor.withValues(alpha: 0.15),
                    ),
                    child: AppIcon(
                      LucideIcons.crown,
                      size: 20,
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
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Row(
                          spacing: kDefaultPadding / 4,
                          children: [
                            Text(
                              yakiProPremiumDefaultRelay.replaceFirst(
                                'wss://',
                                '',
                              ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.highlightColor,
                              ),
                            ),
                            if (isChecking)
                              SpinKitCircle(color: theme.primaryColor, size: 16)
                            else
                              _Badge(isActive: isActive),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (row != null)
                    GestureDetector(
                      onTap: _confirmRemove,
                      child: const AppIcon(
                        LucideIcons.trash,
                        size: 20,
                        color: Colors.red,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: kDefaultPadding / 2 + 2),
              Text(
                context.t.relays_featured_desc,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.highlightColor,
                  height: 1.4,
                ),
              ),
              if (!isActive && !isChecking) ...[
                const SizedBox(height: kDefaultPadding / 2 + 4),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: _busy ? null : _join,
                    child: _busy
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SpinKitCircle(color: kWhite, size: 16),
                              const SizedBox(width: kDefaultPadding / 2),
                              Text(context.t.relays_featured_joining),
                            ],
                          )
                        : Text(context.t.relays_featured_join),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isActive ? kGreen : theme.primaryColor;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2 - 2,
        vertical: kDefaultPadding / 4 - 1,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(kDefaultPadding),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isActive) ...[
            AppIcon(LucideIcons.check, size: 11, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            isActive
                ? context.t.relays_featured_active
                : context.t.relays_featured_badge,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
