import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../logic/plans_cubit/plans_cubit.dart';
import '../../../utils/utils.dart';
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
          DropdownButtonFormField<String>(
            initialValue: _country,
            decoration: InputDecoration(
              labelText: context.t.plans_country,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(kDefaultPadding / 2),
              ),
            ),
            items: _kCountries
                .map(
                  (c) => DropdownMenuItem(
                    value: c,
                    child: Text(c, style: theme.textTheme.bodyMedium),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _country = v ?? 'US'),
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
    final url = await context.read<PlansCubit>().enableStripe(
      country: _country,
    );
    if (mounted) {
      Navigator.pop(context);
      if (url != null) {
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    }
  }
}
