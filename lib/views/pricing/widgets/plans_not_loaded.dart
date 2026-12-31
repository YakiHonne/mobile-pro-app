import 'package:flutter/material.dart';

import '../../../utils/theme/custom/buttons_theme.dart';
import '../../../utils/utils.dart';

class PlansNotLoaded extends StatelessWidget {
  const PlansNotLoaded({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding,
        kDefaultPadding * 1.5,
        kDefaultPadding,
        kDefaultPadding,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 4),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.t.pricing_plans_load_error,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: kDefaultPadding / 4),
          Text(
            context.t.pricing_plans_load_hint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: kDefaultPadding),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: onRetry,
              style: TbuttonsTheme.solidTextButtonStyle(theme.primaryColor),
              child: Text(context.t.checkout_retry),
            ),
          ),
        ],
      ),
    );
  }
}
