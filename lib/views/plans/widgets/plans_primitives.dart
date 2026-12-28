import 'package:flutter/material.dart';

import '../../../utils/utils.dart';

const kPlansGroupRadius = kDefaultPadding / 2 + 4;

class PlansSectionLabel extends StatelessWidget {
  const PlansSectionLabel(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding,
        kDefaultPadding,
        kDefaultPadding,
        kDefaultPadding / 3,
      ),
      child: Text(
        label.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.highlightColor,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class PlansGroupCard extends StatelessWidget {
  const PlansGroupCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final divider = Divider(
      height: 1,
      thickness: 0.5,
      color: theme.dividerColor,
      indent: kDefaultPadding,
    );

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kPlansGroupRadius),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(kPlansGroupRadius),
        child: Column(
          children: [
            for (int i = 0; i < children.length; i++) ...[
              if (i > 0) divider,
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class PlansNotLoadedRow extends StatelessWidget {
  const PlansNotLoadedRow({
    super.key,
    required this.label,
    required this.message,
    required this.onRetry,
  });

  final String label;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding,
        vertical: kDefaultPadding / 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
          ),
          const SizedBox(height: kDefaultPadding / 2),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: onRetry,
              child: Text(context.t.checkout_retry),
            ),
          ),
        ],
      ),
    );
  }
}

class PlansEmptyMethods extends StatelessWidget {
  const PlansEmptyMethods({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      padding: const EdgeInsets.all(kDefaultPadding * 1.5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kPlansGroupRadius),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Column(
        children: [
          Text(
            context.t.plans_no_methods,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: kDefaultPadding / 4),
          Text(
            context.t.plans_no_methods_desc,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
          ),
        ],
      ),
    );
  }
}
