import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/creator_community.dart';
import '../../../utils/theme/glass_settings.dart';
import '../../../utils/utils.dart';
import '../../widgets/adaptive_modal.dart';
import '../../widgets/modal_sheet_container.dart';
import 'community_common.dart';

/// A setting without its callback is shown but locked.
class CommunitySettings extends StatelessWidget {
  const CommunitySettings({
    super.key,
    required this.community,
    this.onPartOfSubscription,
    this.onAutoSync,
    this.onGraceDays,
  });

  final CreatorCommunity community;
  final ValueChanged<bool>? onPartOfSubscription;
  final ValueChanged<bool>? onAutoSync;
  final ValueChanged<int>? onGraceDays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isForSubscribers = community.isForSubscribers;
    final data = community.data;
    // Unknown settings must not be overwritten with the ones shown here.
    final isLocked = isForSubscribers && data == null;
    final graceDays = data?.graceDays ?? 0;
    final setGraceDays = isLocked ? null : onGraceDays;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CommunitySectionLabel(context.t.cm_settings),
        CommunityRows(
          children: [
            _SwitchRow(
              title: context.t.cm_part_of_sub,
              subtitle: context.t.cm_part_of_sub_desc,
              value: isForSubscribers,
              onChanged: onPartOfSubscription,
            ),
            if (isForSubscribers) ...[
              _SwitchRow(
                title: context.t.cm_auto_sync,
                subtitle: context.t.cm_auto_sync_desc,
                value: data?.isAutoSync ?? true,
                onChanged: isLocked ? null : onAutoSync,
              ),
              _SettingRow(
                title: context.t.cm_remove_after,
                subtitle: context.t.cm_remove_after_desc,
                trailing: _GraceDaysButton(
                  label: data == null
                      ? '—'
                      : communityGraceDaysLabel(context, graceDays),
                  onTap: setGraceDays == null
                      ? null
                      : () async {
                          final days = await showGraceDaysSheet(
                            context,
                            graceDays,
                          );
                          if (days != null && days != graceDays) {
                            setGraceDays(days);
                          }
                        },
                ),
              ),
            ],
          ],
        ),
        if (!isForSubscribers)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
            child: Text(
              context.t.cm_free_note,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.highlightColor,
              ),
            ),
          ),
      ],
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: kCommunityRowPadding,
    child: Row(
      spacing: kDefaultPadding / 2,
      children: [
        Expanded(
          child: CommunityRowText(title: title, subtitle: subtitle),
        ),
        trailing,
      ],
    ),
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => _SettingRow(
    title: title,
    subtitle: subtitle,
    trailing: onChanged == null
        // The switch itself cannot tell a screen reader that it is locked.
        ? Semantics(
            label: title,
            toggled: value,
            enabled: false,
            excludeSemantics: true,
            child: IgnorePointer(
              child: Opacity(
                opacity: kCommunityLockedOpacity,
                child: _toggle(context),
              ),
            ),
          )
        : _toggle(context),
  );

  Widget _toggle(BuildContext context) => GlassSwitch(
    value: value,
    onChanged: onChanged ?? (_) {},
    useOwnLayer: true,
    settings: GlassSettings.glassSwitch(context),
    activeColor: Theme.of(context).primaryColor,
    semanticLabel: title,
  );
}

class _GraceDaysButton extends StatelessWidget {
  const _GraceDaysButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: onTap == null ? kCommunityLockedOpacity : 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 150),
        child: TextButton(
          style: TextButton.styleFrom(
            foregroundColor: theme.primaryColorDark,
            backgroundColor: kTransparent,
            disabledBackgroundColor: kTransparent,
            disabledForegroundColor: theme.primaryColorDark,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            minimumSize: const Size(0, 40),
            shape: const StadiumBorder(),
            side: BorderSide(color: theme.dividerColor, width: 0.5),
            backgroundBuilder: (_, _, child) => child!,
          ),
          onPressed: onTap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(LucideIcons.chevronsUpDown, size: 14),
            ],
          ),
        ),
      ),
    );
  }
}

String communityGraceDaysLabel(BuildContext context, int days) => days == 0
    ? context.t.cm_right_away
    : context.t.cm_after_days(number: '$days');

/// The only values our API takes.
const _graceDays = [0, 3, 7];

/// Null when closed without a choice.
Future<int?> showGraceDaysSheet(BuildContext context, int selected) =>
    showAdaptiveModal<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: kTransparent,
      builder: (context) =>
          ModalSheetContainer(child: _GraceDaysSheet(selected)),
    );

class _GraceDaysSheet extends StatelessWidget {
  const _GraceDaysSheet(this.selected);

  final int selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: kDefaultPadding / 2,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Text(
              context.t.cm_remove_after,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              context.t.cm_remove_after_desc,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.highlightColor,
              ),
            ),
            for (final days in _graceDays) _option(context, days),
          ],
        ),
      ),
    );
  }

  Widget _option(BuildContext context, int days) {
    final theme = Theme.of(context);
    final isSelected = days == selected;
    final radius = BorderRadius.circular(16);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: isSelected,
      child: InkWell(
        borderRadius: radius,
        onTap: () => Navigator.of(context).pop(days),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: radius,
            border: Border.all(
              color: isSelected ? theme.primaryColor : theme.dividerColor,
              width: isSelected ? 1 : 0.5,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 11,
            children: [
              Icon(
                isSelected ? LucideIcons.circleDot : LucideIcons.circle,
                size: 20,
                color: isSelected ? theme.primaryColor : theme.highlightColor,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      communityGraceDaysLabel(context, days),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (days == 0)
                      Text(
                        context.t.cm_right_away_desc,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.highlightColor,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
