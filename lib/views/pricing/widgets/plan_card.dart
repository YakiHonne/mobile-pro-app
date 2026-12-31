import 'package:flutter/material.dart';
import 'package:flutter_scroll_shadow/flutter_scroll_shadow.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../../models/yakipro_pricing_plan_model.dart';
import '../../../utils/utils.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/theme/custom/buttons_theme.dart';

class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.plan,
    required this.isLn,
    required this.isCurrent,
    required this.isUpgrade,
    required this.onCheckout,
    this.scrollable = false,
    this.isPriceLoading = false,
  });

  final bool isPriceLoading;
  final PricingPlan plan;
  final bool isLn;
  final bool isCurrent;
  final bool isUpgrade;
  final VoidCallback? onCheckout;

  /// Set inside the phone PageView, where the card is stretched to a fixed
  /// page height: long feature lists scroll within the card instead of
  /// overflowing it.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding),
      decoration: BoxDecoration(
        color: plan.highlighted
            ? theme.primaryColor.withValues(alpha: 0.05)
            : theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 4),
        border: Border.all(
          color: plan.highlighted
              ? theme.primaryColor.withValues(alpha: 0.5)
              : theme.dividerColor,
          width: plan.highlighted ? 1.5 : 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: scrollable ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  plan.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (plan.highlighted) ...[
                const SizedBox(width: kDefaultPadding / 2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding / 2,
                    vertical: kDefaultPadding / 4 - 3,
                  ),
                  decoration: BoxDecoration(
                    color: theme.primaryColor,
                    borderRadius: BorderRadius.circular(kDefaultPadding),
                  ),
                  child: Text(
                    context.t.pricing_most_popular,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: kDefaultPadding / 2),
          if (isPriceLoading)
            SpinKitCircle(color: theme.primaryColor, size: 24)
          else if (!isLn && plan.price.isEmpty)
            Text(
              context.t.pricing_store_price_later,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.highlightColor,
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Text(
                    isLn ? plan.sats : plan.price,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: kDefaultPadding / 4),
                Text(
                  isLn ? context.t.pricing_sats_period : plan.period,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
              ],
            ),
          if (!kIapEnabled || isDesktopPlatform)
            Text(
              isLn
                  ? context.t.pricing_approx_usd(price: plan.price)
                  : plan.highlighted
                  ? context.t.pricing_approx_sats(sats: plan.sats)
                  : context.t.pricing_approx_sats_discount(sats: plan.sats),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.highlightColor,
              ),
            ),
          if (plan.desc.isNotEmpty) ...[
            const SizedBox(height: kDefaultPadding / 2),
            Text(
              plan.desc,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.highlightColor,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          Divider(
            height: kDefaultPadding,
            thickness: 0.5,
            color: theme.dividerColor,
          ),
          if (scrollable)
            Expanded(
              child: ScrollShadow(
                color: plan.highlighted
                    ? theme.primaryColor.withValues(alpha: 0.05)
                    : theme.cardColor,
                child: SingleChildScrollView(child: _features(theme)),
              ),
            )
          else
            _features(theme),
          const SizedBox(height: kDefaultPadding / 4),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              style: isCurrent || onCheckout == null
                  ? TbuttonsTheme.offTextButtonStyle(theme)
                  : TbuttonsTheme.solidTextButtonStyle(theme.primaryColor),
              // Loading lives on the checkout screen now — the button only
              // reflects this plan's own state.
              onPressed: isCurrent ? null : onCheckout,
              child: Text(
                isCurrent
                    ? context.t.pricing_current_plan
                    : isUpgrade
                    ? context.t.pricing_upgrade_to_premium
                    : context.t.pricing_cta_subscribe,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _features(ThemeData theme) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final f in plan.features)
        Padding(
          padding: const EdgeInsets.only(bottom: kDefaultPadding / 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                f.dim ? '–' : '✓',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: f.dim
                      ? theme.highlightColor.withValues(alpha: 0.4)
                      : theme.primaryColor,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 2),
              Expanded(
                child: Text(
                  f.text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: f.dim
                        ? theme.highlightColor.withValues(alpha: 0.5)
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
