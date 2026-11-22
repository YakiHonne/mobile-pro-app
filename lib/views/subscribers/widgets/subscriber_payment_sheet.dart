import '../../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../logic/subscribers_cubit/subscribers_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/dotted_container.dart';
import '../../widgets/modal_sheet_container.dart';
import '../../widgets/profile_picture.dart';

/// Opens the per-subscriber detail sheet for [summary] — their entry in
/// `subscribers[]`, with billing state and payment history.
void showSubscriberPaymentSheet(
  BuildContext context, {
  required SubscriberSummary summary,
}) {
  showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: kTransparent,
    builder: (_) => _SubscriberPaymentSheet(summary: summary),
  );
}

String _formatDate(int unixSeconds) => unixSeconds == 0
    ? ''
    : DateFormat.yMMMd().format(
        DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000),
      );

Color paymentToneColor(BuildContext context, PaymentStatusTone tone) =>
    switch (tone) {
      PaymentStatusTone.good => Colors.green,
      PaymentStatusTone.warning => Colors.orange,
      PaymentStatusTone.bad => Colors.red,
      PaymentStatusTone.muted => Theme.of(context).highlightColor,
    };

class _SubscriberPaymentSheet extends StatelessWidget {
  const _SubscriberPaymentSheet({required this.summary});

  final SubscriberSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pubkey = summary.pubkey;
    final minimized = pubkey.length >= 16
        ? '${pubkey.substring(0, 8)}…${pubkey.substring(pubkey.length - 8)}'
        : pubkey;
    final name = summary.name.isNotEmpty ? summary.name : minimized;

    return ModalSheetContainer(
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding,
        kDefaultPadding / 2,
        kDefaultPadding,
        kDefaultPadding,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: ModalBottomSheetHandle()),
            const SizedBox(height: kDefaultPadding / 2),
            Center(
              child: ProfilePicture2(
                size: 72,
                pubkey: pubkey,
                image: summary.picture,
                padding: 0,
                strokeWidth: 1,
                strokeColor: theme.dividerColor,
                onClicked: () => openProfileOnYakiHonne(pubkey),
              ),
            ),
            const SizedBox(height: kDefaultPadding / 2),
            Text(
              name,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (summary.statusLabel.isNotEmpty) ...[
              const SizedBox(height: kDefaultPadding / 2),
              Center(
                child: PaymentChip(
                  label: summary.statusLabel,
                  color: paymentToneColor(context, summary.statusTone),
                ),
              ),
            ],
            const SizedBox(height: kDefaultPadding),
            _DetailRow(
              label: context.t.subs_payment_amount,
              value: Text(
                summary.interval.isEmpty
                    ? summary.formattedAmount
                    : '${summary.formattedAmount} / ${summary.interval}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            // A cancelling subscription's date is when it stops, not renews.
            if (summary.subscriptionDate != 0)
              _DetailRow(
                label: summary.cancelAt > 0
                    ? context.t.subs_payment_cancels_on
                    : summary.nextSubscription > 0
                    ? context.t.subs_payment_renews_on
                    : context.t.subs_payment_subscription,
                value: Text(
                  _formatDate(summary.subscriptionDate),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            if (summary.lastSubscription != 0 &&
                summary.lastSubscription != summary.subscriptionDate)
              _DetailRow(
                label: context.t.subs_payment_last_paid,
                value: Text(
                  _formatDate(summary.lastSubscription),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            if (summary.paymentMethod.isNotEmpty)
              _DetailRow(
                label: context.t.subs_payment_method,
                value: PaymentChip(
                  label: summary.paymentMethod,
                  color: theme.primaryColor,
                ),
              ),
            if (summary.history.isNotEmpty) ...[
              const SizedBox(height: kDefaultPadding),
              Text(
                context.t.subs_payment_invoices,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: kDefaultPadding / 2),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: summary.history.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: kDefaultPadding / 2),
                  itemBuilder: (context, i) =>
                      _InvoiceCard(entry: summary.history[i]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kDefaultPadding / 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.highlightColor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: kDefaultPadding / 2),
          Flexible(
            child: Align(alignment: Alignment.centerRight, child: value),
          ),
        ],
      ),
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard({required this.entry});

  final PaymentEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = _formatDate(entry.subscribedAt);

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding / 2),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor, width: 0.5),
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.formattedAmount,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (date.isNotEmpty)
                  Text(
                    date,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: kDefaultPadding / 2),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: kDefaultPadding / 4,
            runSpacing: kDefaultPadding / 4,
            children: [
              if (entry.paymentMethod.isNotEmpty)
                PaymentChip(
                  label: entry.paymentMethod,
                  color: theme.primaryColor,
                ),
              if (entry.statusLabel.isNotEmpty)
                PaymentChip(
                  label: entry.statusLabel,
                  color: paymentToneColor(context, entry.statusTone),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class PaymentChip extends StatelessWidget {
  const PaymentChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(kDefaultPadding),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
