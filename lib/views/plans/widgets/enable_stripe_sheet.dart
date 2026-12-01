import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:pull_down_button/pull_down_button.dart';

import '../../../logic/plans_cubit/plans_cubit.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/stripe_handoff.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/modal_sheet_container.dart';

const _kCountries = [
  'US',
  'GB',
  'DE',
  'FR',
  'CA',
  'AU',
  'JP',
  'SG',
  'AE',
  'NG',
  'BR',
  'MX',
  'IN',
  'NL',
  'ES',
  'IT',
  'PT',
  'SE',
  'NO',
  'DK',
];

class EnableStripeSheet extends StatefulWidget {
  const EnableStripeSheet({super.key});

  @override
  State<EnableStripeSheet> createState() => _EnableStripeSheetState();
}

class _EnableStripeSheetState extends State<EnableStripeSheet> {
  String _country = 'US';
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ModalSheetContainer(
      padding: EdgeInsets.only(
        left: kDefaultPadding,
        right: kDefaultPadding,
        top: kDefaultPadding,
        bottom: MediaQuery.of(context).viewInsets.bottom + kDefaultPadding * 2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: kDefaultPadding),
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            context.t.plans_connect_stripe_title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: kDefaultPadding / 4),
          Text(
            context.t.plans_connect_stripe_desc,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
          ),
          const SizedBox(height: kDefaultPadding),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t.plans_country,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
              const SizedBox(height: kDefaultPadding / 4),
              PullDownButton(
                routeTheme: PullDownMenuRouteTheme(
                  backgroundColor: theme.cardColor,
                ),
                itemBuilder: (_) => _kCountries
                    .map(
                      (c) => PullDownMenuItem.selectable(
                        title: c,
                        selected: c == _country,
                        onTap: () => setState(() => _country = c),
                      ),
                    )
                    .toList(),
                buttonBuilder: (_, showMenu) => GestureDetector(
                  onTap: showMenu,
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: kDefaultPadding / 2 + 2,
                      vertical: kDefaultPadding / 2 + 2,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(kDefaultPadding / 2),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_country, style: theme.textTheme.bodyMedium),
                        AppIcon(
                          FeatureIcons.arrowDown,
                          size: 12,
                          color: theme.highlightColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: kDefaultPadding),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: _loading ? null : _connect,
              child: _loading
                  ? SpinKitCircle(color: kWhite, size: 18)
                  : Text(context.t.plans_connect),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _connect() async {
    setState(() => _loading = true);
    final cubit = context.read<PlansCubit>();
    final opened = await openStripeHandoff(
      request: () => cubit.enableStripe(country: _country),
      isCurrent: () => mounted && !cubit.isClosed,
    );
    if (!mounted) return;
    if (opened) {
      Navigator.pop(context);
    } else {
      setState(() => _loading = false);
      BotToastUtils.showError(context.t.plans_finish_setup_failed);
    }
  }
}
