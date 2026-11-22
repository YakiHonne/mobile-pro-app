import '../../../desktop/workspace/desktop_workspace_shell.dart';
import 'package:flutter/material.dart';

import '../../../utils/utils.dart';
import '../../pricing/pricing_screen.dart';

class TrialBanner extends StatelessWidget {
  const TrialBanner({super.key, required this.daysRemaining});

  final int daysRemaining;

  static const _kOrange = Color(0xFFf97316);

  @override
  Widget build(BuildContext context) {
    final days = daysRemaining <= 1
        ? context.t.trial_banner_one_day
        : context.t.trial_banner_days(days: daysRemaining);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _kOrange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2 + 4,
        vertical: kDefaultPadding / 4 + 3,
      ),
      margin: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding,
        vertical: kDefaultPadding / 2,
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: _kOrange,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: kDefaultPadding / 2 - 2),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(fontSize: 12, color: _kOrange),
                children: [
                  TextSpan(text: '${context.t.trial_banner_label} · '),
                  TextSpan(
                    text: days,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: ' ${context.t.trial_banner_left}'),
                ],
              ),
            ),
          ),
          const SizedBox(width: kDefaultPadding / 2 - 2),
          GestureDetector(
            onTap: () =>
                DesktopPaneNavigation.push(context, PricingScreen.route()),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding / 2,
                vertical: kDefaultPadding / 4,
              ),
              decoration: BoxDecoration(
                color: _kOrange,
                borderRadius: BorderRadius.circular(kDefaultPadding),
              ),
              child: Text(
                context.t.trial_banner_upgrade,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
