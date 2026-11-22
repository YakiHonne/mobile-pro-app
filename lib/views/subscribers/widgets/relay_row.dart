import '../../widgets/adaptive_modal.dart';
import '../../../desktop/workspace/desktop_workspace_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/relay_info_cubit/relay_info_cubit.dart';
import '../../../logic/subscribers_cubit/subscribers_cubit.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../pricing/premium_gate.dart';
import '../../pricing/pricing_screen.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/response_snackbar.dart';
import 'join_relay_dialog.dart';

class SubRelayRow extends StatelessWidget {
  const SubRelayRow({super.key, required this.row, required this.isDiscovery});

  final RelayRow row;
  final bool isDiscovery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<RelayInfoCubit, RelayInfoState>(
      buildWhen: (p, c) => p.relayInfos[row.url] != c.relayInfos[row.url],
      builder: (context, relayInfoState) {
        final info = relayInfoState.relayInfos[row.url];
        final isPremium = info?.nips.contains('63') == true;
        final isMembershipRequired =
            isPremium || (info?.nips.contains('43') == true);
        final displayName = info?.name.isNotEmpty == true
            ? info!.name
            : row.url.replaceFirst('wss://', '');

        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: kDefaultPadding / 2 + 2,
            vertical: kDefaultPadding / 2,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: theme.dividerColor, width: 0.5),
            borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  _RelayIcon(info: info),
                  const SizedBox(width: kDefaultPadding / 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          row.url,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.highlightColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (!isDiscovery) ...[
                    const SizedBox(width: kDefaultPadding / 4),
                    GestureDetector(
                      onTap: () => _confirmRemoveRelay(context, row.url),
                      child: const AppIcon(
                        LucideIcons.trash,
                        size: 20,
                        color: Colors.red,
                      ),
                    ),
                  ],
                ],
              ),

              if (isPremium || info != null) ...[
                Divider(height: kDefaultPadding, thickness: 0.5),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isPremium)
                      AppIcon(
                        LucideIcons.crown,
                        size: 22,
                        color: theme.primaryColor,
                      ),
                    Spacer(),
                    if (isPremium && isMembershipRequired) ...[
                      const SizedBox(width: kDefaultPadding / 4),
                      _RelayAction(row: row, isDiscovery: isDiscovery),
                    ],
                    if (!isPremium && info != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: kDefaultPadding / 2 - 2,
                          vertical: kDefaultPadding / 4 - 1,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: theme.primaryColor),
                          borderRadius: BorderRadius.circular(kDefaultPadding),
                        ),
                        child: Text(
                          context.t.relays_not_supported,
                          style: TextStyle(
                            fontSize: 10,
                            color: theme.primaryColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmRemoveRelay(BuildContext context, String url) async {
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
        cubit.removeRelay(url).then((ok) {
          if (!ok) BotToastUtils.showError(removeFailed);
        });
      },
    );
  }
}

class _RelayIcon extends StatelessWidget {
  const _RelayIcon({required this.info});
  final dynamic info;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: theme.dividerColor,
        image: info?.icon.isNotEmpty == true
            ? DecorationImage(
                image: NetworkImage(info!.icon),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: info?.icon.isNotEmpty != true
          ? AppIcon(LucideIcons.server, size: 20, color: theme.highlightColor)
          : null,
    );
  }
}

class _RelayAction extends StatelessWidget {
  const _RelayAction({required this.row, required this.isDiscovery});

  final RelayRow row;
  final bool isDiscovery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<SubscribersCubit, SubscribersState>(
      buildWhen: (p, c) {
        if (isDiscovery) {
          final wasAdded = p.relayRows.any((r) => r.url == row.url);
          final isAdded = c.relayRows.any((r) => r.url == row.url);
          if (wasAdded != isAdded) return true;
        }
        final pRow = (isDiscovery ? p.discoveryRows : p.relayRows).firstWhere(
          (r) => r.url == row.url,
          orElse: () => row,
        );
        final cRow = (isDiscovery ? c.discoveryRows : c.relayRows).firstWhere(
          (r) => r.url == row.url,
          orElse: () => row,
        );
        return pRow != cRow;
      },
      builder: (context, state) {
        final currentRow = (isDiscovery ? state.discoveryRows : state.relayRows)
            .firstWhere((r) => r.url == row.url, orElse: () => row);
        final isChecking =
            currentRow.memberStatus == RelayMemberStatus.checking;
        final isMember = currentRow.memberStatus == RelayMemberStatus.member;

        if (isChecking) {
          return SpinKitCircle(color: theme.primaryColor, size: 16);
        }

        if (isDiscovery) {
          final isAlreadyAdded = state.relayRows.any((r) => r.url == row.url);
          if (isAlreadyAdded) {
            return _SmallButton(label: context.t.relays_added, disabled: true);
          }

          // Already a member — the relay just isn't in the list yet, so there
          // is nothing to join.
          return _SmallButton(
            label: isMember ? context.t.relays_add : context.t.relays_join,
            primary: true,
            onTap: isMember
                ? () => _addRelay(context, row.url)
                : () => _showJoinDialog(context, row.url),
          );
        }

        if (isMember) {
          if (currentRow.isDelegated) {
            return Container(
              padding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding / 2 - 2,
                vertical: kDefaultPadding / 4,
              ),
              decoration: BoxDecoration(
                color: theme.primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(kDefaultPadding),
              ),
              child: Text(
                context.t.relays_delegated,
                style: TextStyle(
                  fontSize: 11,
                  color: theme.primaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }
          return _SmallButton(
            label: context.t.relays_allow_delegation,
            onTap: () => _allowDelegation(context, row.url),
          );
        }

        return _SmallButton(
          label: context.t.relays_join,
          primary: true,
          onTap: () => _showJoinDialog(context, row.url),
        );
      },
    );
  }

  Future<void> _addRelay(BuildContext context, String url) async {
    final cubit = context.read<SubscribersCubit>();
    final addFailed = context.t.relays_add_failed;
    final ok = await cubit.addRelay(url);
    if (!ok) BotToastUtils.showError(addFailed);
  }

  Future<void> _allowDelegation(BuildContext context, String url) async {
    final cubit = context.read<SubscribersCubit>();
    final success = context.t.relays_delegation_success;
    final failed = context.t.relays_delegation_failed;
    final ok = await cubit.allowDelegation(url);
    if (ok) {
      BotToastUtils.showSuccess(success);
    } else {
      BotToastUtils.showError(failed);
    }
  }

  Future<void> _showJoinDialog(BuildContext context, String url) async {
    // Joining a premium relay is a paid feature; a trial goes to pricing.
    if (needsUpgradeForPremium(yakiProAuthCubit.state.user)) {
      DesktopPaneNavigation.push(context, PricingScreen.route());
      return;
    }

    final cubit = context.read<SubscribersCubit>();
    final addFailed = context.t.relays_add_failed;

    final joined = await showAdaptiveModal<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: JoinRelayDialog(relayUrl: url),
      ),
    );

    if (joined == true && isDiscovery) {
      final ok = await cubit.addRelay(url);
      if (!ok) BotToastUtils.showError(addFailed);
    }
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    this.primary = false,
    this.disabled = false,
    this.onTap,
  });

  final String label;
  final bool primary;
  final bool disabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = disabled ? theme.highlightColor : theme.primaryColor;

    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding / 2,
          vertical: kDefaultPadding / 4,
        ),
        decoration: BoxDecoration(
          color: primary ? color : Colors.transparent,
          border: primary ? null : Border.all(color: color),
          borderRadius: BorderRadius.circular(kDefaultPadding),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: primary ? Colors.white : color,
          ),
        ),
      ),
    );
  }
}
