import '../../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';

import '../../../models/analytics_model.dart';
import '../../../utils/utils.dart';
import '../../subscribers/widgets/subscriber_tile.dart';
import '../../widgets/fluid_blur_container.dart';

Future<void> showFollowersListSheet(
  BuildContext context, {
  required String title,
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
      child: _FollowersListSheet(title: title, records: sorted),
    ),
  );
}

class _FollowersListSheet extends StatelessWidget {
  const _FollowersListSheet({required this.title, required this.records});

  final String title;
  final List<FollowerRecord> records;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      initialChildSize: DesktopModalSurface.contains(context) ? 1 : 0.75,
      minChildSize: DesktopModalSurface.contains(context) ? 1 : 0.4,
      maxChildSize: DesktopModalSurface.contains(context) ? 1 : 0.95,
      expand: false,
      builder: (context, scrollController) => FluidContainer(
        showBorder: !DesktopModalSurface.contains(context),
        customBorderRadius: DesktopModalSurface.contains(context)
            ? BorderRadius.zero
            : const BorderRadius.vertical(
                top: Radius.circular(kDefaultPadding),
              ),
        sigma: 20,
        backgroundAlpha: 0.55,
        padding: EdgeInsets.zero,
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
              padding: const EdgeInsets.all(kDefaultPadding / 2),
              child: Text(
                '$title (${records.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            Expanded(
              child: records.isEmpty
                  ? SubscribersEmptyState(
                      message: context.t.analytics_followers_list_empty,
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        kDefaultPadding,
                        0,
                        kDefaultPadding,
                        kDefaultPadding,
                      ),
                      itemCount: records.length,
                      separatorBuilder: (context, _) => Divider(
                        height: 1,
                        thickness: 0.5,
                        color: theme.dividerColor.withValues(alpha: 0.5),
                      ),
                      itemBuilder: (context, i) => SubscriberTile(
                        pubkey: records[i].pubkey,
                        showRemove: false,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
