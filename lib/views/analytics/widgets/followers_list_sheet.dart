import '../../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/metadata_cubit/metadata_cubit.dart';
import '../../../models/analytics_model.dart';
import '../../../utils/utils.dart';
import '../../subscribers/widgets/subscriber_tile.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/profile_picture.dart';

Future<void> showFollowersListSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required Color accentColor,
  required List<FollowerRecord> records,
}) {
  final sorted = records.toList()
    ..sort((a, b) => b.followedAt.compareTo(a.followedAt));
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ReadableColumn(
      alignment: Alignment.bottomCenter,
      child: _FollowersListSheet(
        title: title,
        subtitle: subtitle,
        accentColor: accentColor,
        records: sorted,
      ),
    ),
  );
}

class _FollowersListSheet extends StatelessWidget {
  const _FollowersListSheet({
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.records,
  });

  final String title;
  final String subtitle;
  final Color accentColor;
  final List<FollowerRecord> records;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inDesktopModal = DesktopModalSurface.contains(context);
    return DraggableScrollableSheet(
      initialChildSize: inDesktopModal ? 1 : 0.75,
      minChildSize: inDesktopModal ? 1 : 0.4,
      maxChildSize: inDesktopModal ? 1 : 0.95,
      expand: false,
      builder: (context, scrollController) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: inDesktopModal
              ? BorderRadius.zero
              : const BorderRadius.vertical(
                  top: Radius.circular(kDefaultPadding),
                ),
          border: inDesktopModal
              ? null
              : Border.all(
                  color: Theme.of(context).dividerColor,
                  width: 0.5,
                ),
        ),
        child: Column(
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(
                  top: kDefaultPadding / 2 + 2,
                  bottom: kDefaultPadding / 2 - 2,
                ),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kDefaultPadding,
                kDefaultPadding / 4,
                kDefaultPadding,
                0,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: theme.dividerColor, width: 1),
                    ),
                    child: const Center(
                      child: AppIcon(LucideIcons.users, size: 18),
                    ),
                  ),
                  const SizedBox(width: kDefaultPadding / 2 + 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.highlightColor,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: kDefaultPadding / 2),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${records.length}',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: accentColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        context.t.analytics_followers_list_title,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.highlightColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: kDefaultPadding / 2),
            Expanded(
              child: records.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        child: SubscribersEmptyState(
                          message: context.t.analytics_followers_list_empty,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        kDefaultPadding,
                        0,
                        kDefaultPadding,
                        kDefaultPadding,
                      ),
                      itemCount: records.length,
                      itemBuilder: (context, i) =>
                          _FollowerRow(record: records[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FollowerRow extends StatefulWidget {
  const _FollowerRow({required this.record});

  final FollowerRecord record;

  @override
  State<_FollowerRow> createState() => _FollowerRowState();
}

class _FollowerRowState extends State<_FollowerRow> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MetadataCubit>().requestMetadata(widget.record.pubkey);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pubkey = widget.record.pubkey;

    return BlocBuilder<MetadataCubit, MetadataState>(
      buildWhen: (prev, curr) =>
          prev.metadataCache[pubkey] != curr.metadataCache[pubkey],
      builder: (context, metaState) {
        final meta = metaState.metadataCache[pubkey];
        final name =
            (meta?.displayName.isNotEmpty == true
                ? meta!.displayName
                : meta?.name) ??
            '';
        final handle = meta?.name.isNotEmpty == true
            ? meta!.name
            : '${pubkey.substring(0, 8)}…';
        final picture = meta?.picture ?? '';

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openProfileOnYakiHonne(pubkey),
          child: Container(
            margin: const EdgeInsets.only(bottom: kDefaultPadding / 2),
            padding: const EdgeInsets.all(kDefaultPadding / 2),
            decoration: BoxDecoration(
              border: Border.all(color: theme.dividerColor, width: 0.5),
              borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            ),
            child: Row(
              children: [
                ProfilePicture2(
                  size: 36,
                  pubkey: pubkey,
                  image: picture,
                  padding: 0,
                  strokeWidth: 1,
                  strokeColor: theme.dividerColor,
                  onClicked: () => openProfileOnYakiHonne(pubkey),
                ),
                const SizedBox(width: kDefaultPadding / 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name.isNotEmpty ? name : '@$handle',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '@$handle',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.highlightColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: kDefaultPadding / 2),
                Text(
                  _fmtDate(
                    DateTime.fromMillisecondsSinceEpoch(
                      widget.record.followedAt * 1000,
                    ),
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
                const SizedBox(width: kDefaultPadding / 4),
                AppIcon(
                  LucideIcons.externalLink,
                  size: 14,
                  color: theme.highlightColor,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

const _kMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _fmtDate(DateTime d) => '${d.day} ${_kMonths[d.month - 1]} ${d.year}';
