import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../logic/subscribers_cubit/subscribers_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/profile_picture.dart';
import 'subscriber_payment_sheet.dart';
import 'subscriber_tile.dart';

class PaymentsTab extends StatelessWidget {
  const PaymentsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SubscribersCubit, SubscribersState>(
      buildWhen: (p, c) => p.payments != c.payments,
      builder: (context, state) {
        if (state.payments.isEmpty) {
          return SubscribersEmptyState(message: context.t.subs_payments_empty);
        }

        return ListView.separated(
          shrinkWrap: true,
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          separatorBuilder: (_, _) =>
              const SizedBox(height: kDefaultPadding / 2),
          padding: const EdgeInsets.all(kDefaultPadding),
          itemCount: state.payments.length,
          itemBuilder: (context, i) => _PaymentCard(payment: state.payments[i]),
        );
      },
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payment});
  final PaymentEntry payment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pubkey = payment.subscriberPubkey;
    final minimized = pubkey.length >= 16
        ? '${pubkey.substring(0, 8)}…${pubkey.substring(pubkey.length - 8)}'
        : pubkey;
    final name = payment.subscriberName.isNotEmpty
        ? payment.subscriberName
        : minimized;

    final date = payment.subscribedAt == 0
        ? ''
        : DateFormat.yMMMd().format(
            DateTime.fromMillisecondsSinceEpoch(payment.subscribedAt * 1000),
          );

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor, width: 0.5),
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
      ),
      padding: const EdgeInsets.all(kDefaultPadding / 2),
      child: Column(
        children: [
          Row(
            spacing: kDefaultPadding / 2,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payment.formattedAmount,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (date.isNotEmpty)
                      Text(
                        date,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.highlightColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: kDefaultPadding / 4,
                  children: [
                    if (payment.paymentMethod.isNotEmpty)
                      Flexible(
                        child: PaymentChip(
                          label: payment.paymentMethod,
                          color: theme.primaryColor,
                        ),
                      ),
                    if (payment.statusLabel.isNotEmpty)
                      PaymentChip(
                        label: payment.statusLabel,
                        color: paymentToneColor(context, payment.statusTone),
                      ),
                  ],
                ),
              ),
            ],
          ),

          Divider(thickness: 0.5, height: kDefaultPadding),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  context.t.subs_payment_paid_by,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.highlightColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 4),
              ProfilePicture2(
                size: 22,
                pubkey: pubkey,
                image: payment.subscriberPicture,
                padding: 0,
                strokeWidth: 1,
                strokeColor: theme.dividerColor,
                onClicked: () => openProfileOnYakiHonne(pubkey),
              ),
              const SizedBox(width: kDefaultPadding / 4),
              Flexible(
                child: Text(
                  name,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
