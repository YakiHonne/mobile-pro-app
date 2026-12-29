import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../models/identity_models.dart';
import '../../utils/utils.dart';
import 'app_icon.dart';

const _kMinInputWidth = 120.0;

// Not `isDesktopPlatform`: this one can be overridden in widget tests.
bool get _isDesktop => switch (defaultTargetPlatform) {
  TargetPlatform.macOS ||
  TargetPlatform.windows ||
  TargetPlatform.linux => true,
  _ => false,
};

/// A bordered card field: label above the value, everything inline. Used for
/// every row of the edit-profile form and for identity onboarding, so a plain
/// text row and a claimable name row read as the same control.
///
/// [status] is what makes it a claim field — left at `unchecked` it is simply a
/// styled text input with no chip and no tint.
class IdentityField extends StatelessWidget {
  const IdentityField({
    super.key,
    required this.label,
    required this.controller,
    required this.hint,
    this.status = AddressStatus.unchecked,
    this.prefix,
    this.suffix,
    this.trailing,
    this.labelIcon,
    this.prefixIcon,
    this.maxLines = 1,
    this.capitalize = false,
    this.readOnly,
  });

  final String label;
  final TextEditingController controller;
  final AddressStatus status;
  final String hint;
  final String? prefix;
  final String? suffix;

  /// Sits next to the label — marks the row as something other than a plain
  /// input, the way the crown marks a claimed Yaki username.
  final IconData? labelIcon;

  /// Sits inside the field, right of the input — where the row's own action
  /// belongs rather than as a separate button below the card.
  final Widget? trailing;

  final IconData? prefixIcon;
  final int maxLines;
  final bool capitalize;

  /// Overrides the lock that `alreadySet` normally implies. A settled row that
  /// deliberately shows no chip — the claimed Yaki username — still has to
  /// lock, and there is no status left to derive that from.
  final bool? readOnly;

  Color? _tint() => switch (status) {
    AddressStatus.taken => Colors.red,
    AddressStatus.available || AddressStatus.alreadySet => kGreen,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(kDefaultPadding / 2 + 2);
    final tint = _tint();
    final affix = theme.textTheme.bodyMedium?.copyWith(
      color: theme.highlightColor,
    );
    final isReadOnly = readOnly ?? status == AddressStatus.alreadySet;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding / 2 + 2,
        kDefaultPadding / 2,
        kDefaultPadding / 2 + 2,
        kDefaultPadding / 4,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: radius,
        border: Border.all(color: tint ?? theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        label.toUpperCase(),
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.highlightColor,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    if (labelIcon != null) ...[
                      const SizedBox(width: kDefaultPadding / 4),
                      AppIcon(
                        labelIcon!,
                        size: 13,
                        color: theme.highlightColor,
                      ),
                    ],
                  ],
                ),
              ),
              IdentityStatusChip(status: status),
            ],
          ),
          Row(
            // A multiline field grows downward, so the affixes and the action
            // stay pinned to the first line rather than floating to the middle.
            crossAxisAlignment: maxLines > 1
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              if (prefixIcon != null) ...[
                AppIcon(prefixIcon!, size: 18, color: theme.highlightColor),
                const SizedBox(width: kDefaultPadding / 4),
              ],
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final affixMaxWidth = math.max(
                      width - _kMinInputWidth,
                      width / 2,
                    );
                    Widget affixText(String text) {
                      final child = Text(
                        text,
                        style: affix,
                        overflow: TextOverflow.ellipsis,
                      );
                      return _isDesktop
                          ? Flexible(child: child)
                          : ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: affixMaxWidth,
                              ),
                              child: child,
                            );
                    }

                    return Row(
                      crossAxisAlignment: maxLines > 1
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        if (prefix != null) affixText(prefix!),
                        Expanded(
                          child: TextField(
                            controller: controller,
                            // A name field must not be "corrected"; prose fields want it.
                            autocorrect: capitalize,
                            readOnly: isReadOnly,
                            maxLines: maxLines,
                            textCapitalization: capitalize
                                ? TextCapitalization.sentences
                                : TextCapitalization.none,
                            style: theme.textTheme.bodyLarge,
                            decoration: InputDecoration(
                              hintText: hint,
                              isDense: true,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 8,
                              ),
                            ),
                          ),
                        ),
                        if (suffix != null) affixText(suffix!),
                      ],
                    );
                  },
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: kDefaultPadding / 4),
                trailing!,
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class IdentityStatusChip extends StatelessWidget {
  const IdentityStatusChip({super.key, required this.status});

  final AddressStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (status == AddressStatus.unchecked || status == AddressStatus.skipped) {
      return const SizedBox.shrink();
    }
    if (status == AddressStatus.checking) {
      return SpinKitCircle(color: theme.highlightColor, size: 12);
    }

    final (color, icon, label) = switch (status) {
      AddressStatus.available => (
        kGreen,
        LucideIcons.check,
        context.t.onboarding_status_available,
      ),
      AddressStatus.taken => (
        Colors.red,
        LucideIcons.x,
        context.t.onboarding_status_taken,
      ),
      _ => (
        kGreen,
        LucideIcons.circleCheck,
        context.t.onboarding_status_already_set,
      ),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(icon, size: 12, color: color),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
