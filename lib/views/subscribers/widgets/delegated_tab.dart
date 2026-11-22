import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../../logic/metadata_cubit/metadata_cubit.dart';
import '../../../logic/subscribers_cubit/subscribers_cubit.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../pricing/premium_gate.dart';
import '../../widgets/profile_picture.dart';
import 'subscriber_card_layout.dart';
import 'subscriber_payment_sheet.dart';
import 'subscriber_tile.dart';

class DelegatedTab extends StatelessWidget {
  const DelegatedTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SubscribersCubit, SubscribersState>(
      builder: (context, state) {
        if (isDesktopPlatform && state.gatewayFollowList.isNotEmpty) {
          return Column(
            children: [
              if (!state.hasAccessEvent)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    kDefaultPadding,
                    kDefaultPadding,
                    kDefaultPadding,
                    0,
                  ),
                  child: _PublishAccessCard(isLoading: state.isPublishing),
                ),
              SubscriberCardLayout(
                padding: const EdgeInsets.all(kDefaultPadding),
                itemCount: state.gatewayFollowList.length,
                itemBuilder: (context, i) {
                  final pubkey = state.gatewayFollowList[i];
                  return _DelegatedTile(
                    pubkey: pubkey,
                    summary: state.summaryFor(pubkey),
                  );
                },
              ),
            ],
          );
        }
        return ListView(
          shrinkWrap: true,
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(kDefaultPadding),
          children: [
            if (!state.hasAccessEvent)
              _PublishAccessCard(isLoading: state.isPublishing),
            if (state.hasAccessEvent && state.gatewayFollowList.isEmpty)
              SubscribersEmptyState(message: context.t.subs_delegated_empty),
            ...state.gatewayFollowList.indexed.map(
              (e) => Padding(
                padding: EdgeInsets.only(
                  top: e.$1 > 0 ? kDefaultPadding / 2 : 0,
                ),
                child: _DelegatedTile(
                  pubkey: e.$2,
                  summary: state.summaryFor(e.$2),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A delegated subscriber row: profile, billing status, and a Details button
/// opening the payment sheet. Both only appear when the payments endpoint has
/// a row for them — relay members can arrive without one.
class _DelegatedTile extends StatefulWidget {
  const _DelegatedTile({required this.pubkey, required this.summary});

  final String pubkey;
  final SubscriberSummary? summary;

  @override
  State<_DelegatedTile> createState() => _DelegatedTileState();
}

class _DelegatedTileState extends State<_DelegatedTile> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MetadataCubit>().requestMetadata(widget.pubkey);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = widget.summary;
    final pubkey = widget.pubkey;
    final minimized = pubkey.length >= 16
        ? '${pubkey.substring(0, 8)}…${pubkey.substring(pubkey.length - 8)}'
        : pubkey;

    return BlocBuilder<MetadataCubit, MetadataState>(
      buildWhen: (prev, curr) =>
          prev.metadataCache[pubkey] != curr.metadataCache[pubkey],
      builder: (context, metaState) {
        final meta = metaState.metadataCache[pubkey];
        final metaName = meta?.displayName.isNotEmpty == true
            ? meta!.displayName
            : meta?.name ?? '';
        final name = summary?.name.isNotEmpty == true
            ? summary!.name
            : metaName.isNotEmpty
            ? metaName
            : minimized;
        final handle = summary?.handle.isNotEmpty == true
            ? summary!.handle
            : metaName;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: summary == null
              ? () => openProfileOnYakiHonne(pubkey)
              : () => showSubscriberPaymentSheet(context, summary: summary),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: theme.dividerColor, width: 0.5),
              borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            ),
            padding: const EdgeInsets.all(kDefaultPadding / 2),
            child: Row(
              children: [
                ProfilePicture2(
                  size: 36,
                  pubkey: pubkey,
                  image: summary?.picture ?? meta?.picture ?? '',
                  padding: 0,
                  strokeWidth: 1,
                  strokeColor: theme.dividerColor,
                  onClicked: () => openProfileOnYakiHonne(pubkey),
                ),
                const SizedBox(width: kDefaultPadding / 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        handle.isNotEmpty ? '@$handle' : minimized,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.highlightColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (summary != null) ...[
                  const SizedBox(width: kDefaultPadding / 2),
                  if (summary.statusLabel.isNotEmpty) ...[
                    Text(
                      summary.statusLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: paymentToneColor(context, summary.statusTone),
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(width: kDefaultPadding / 2),
                  ],
                  TextButton(
                    onPressed: () =>
                        showSubscriberPaymentSheet(context, summary: summary),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: kDefaultPadding / 2 + 2,
                        vertical: kDefaultPadding / 4,
                      ),
                      backgroundColor: theme.cardColor,
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: Text(context.t.subs_details),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PublishAccessCard extends StatelessWidget {
  const _PublishAccessCard({required this.isLoading});
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 4),
      ),
      child: Column(
        children: [
          Text(
            context.t.subs_delegated_setup_title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: kDefaultPadding / 2 - 2),
          Text(
            context.t.subs_delegated_setup_desc,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: kDefaultPadding),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: isLoading
                  ? null
                  : () {
                      if (!requireSubscription(context)) return;
                      context.read<SubscribersCubit>().publishGatewayAccess();
                    },
              child: isLoading
                  ? SpinKitCircle(color: kWhite, size: 18)
                  : Text(context.t.subs_delegated_setup_btn),
            ),
          ),
        ],
      ),
    );
  }
}
