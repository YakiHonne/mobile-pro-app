import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../logic/create_community_cubit/create_community_cubit.dart';
import '../../../../utils/utils.dart';
import '../community_common.dart';

class CreateRelayStep extends StatelessWidget {
  const CreateRelayStep({
    super.key,
    required this.state,
    required this.onSelect,
    required this.onSeePlans,
  });

  final CreateCommunityState state;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onSeePlans;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      for (final option in state.relayOptions) _option(context, option),
    ],
  );

  Widget _option(BuildContext context, CreateRelayOption option) {
    final theme = Theme.of(context);
    final description = option.isPremium
        ? context.t.cm_relay_premium
        : option.isFromCommunity
        ? context.t.cm_relay_yours
        : null;
    return CommunityOption(
      key: ValueKey(option.relay),
      isSelected: option.relay == state.selectedRelay,
      isLocked:
          !option.canSelect && option.access != CreateRelayAccess.checking,
      onTap: state.hasStarted
          ? null
          : option.canSelect
          ? () => onSelect(option.relay)
          : option.access == CreateRelayAccess.needsPlan
          ? () => onSeePlans(option.relay)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            option.host,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: option.canSelect ? null : theme.highlightColor,
            ),
          ),
          if (description != null)
            Text(
              description,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.highlightColor,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: _RelayStatus(option.access),
          ),
        ],
      ),
    );
  }
}

class _RelayStatus extends StatelessWidget {
  const _RelayStatus(this.access);

  final CreateRelayAccess access;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, label) = switch (access) {
      CreateRelayAccess.checking => (null, ''),
      CreateRelayAccess.allowed => (
        LucideIcons.circleCheck,
        context.t.cm_relay_can,
      ),
      CreateRelayAccess.asksOnCreate => (
        LucideIcons.info,
        context.t.cm_relay_asks,
      ),
      CreateRelayAccess.needsInvite => (
        LucideIcons.ticket,
        context.t.cm_relay_invite,
      ),
      CreateRelayAccess.needsPlan => (
        LucideIcons.crown,
        context.t.cm_relay_plan,
      ),
      CreateRelayAccess.noGroups => (
        LucideIcons.circleX,
        context.t.cm_relay_no_groups,
      ),
      CreateRelayAccess.noSubscriptions => (
        LucideIcons.circleX,
        context.t.cm_relay_no_subs,
      ),
      CreateRelayAccess.unreachable => (
        LucideIcons.circleX,
        context.t.cm_relay_offline,
      ),
    };
    if (icon == null) {
      return SpinKitCircle(color: theme.primaryColorDark, size: 16);
    }

    final color = access == CreateRelayAccess.allowed
        ? kGreen
        : theme.primaryColorDark;
    final style = theme.textTheme.labelLarge?.copyWith(color: color);
    return Row(
      spacing: 7,
      children: [
        Icon(icon, size: 15, color: color),
        Expanded(
          // Long labels push the second text to its own line.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 7,
            children: [
              Text(label, style: style),
              if (access == CreateRelayAccess.needsPlan)
                Text(
                  context.t.cm_see_plans,
                  style: style?.copyWith(
                    color: theme.primaryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
