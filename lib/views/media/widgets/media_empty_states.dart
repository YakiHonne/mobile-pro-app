import 'package:flutter/material.dart';

import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class MediaNoServersState extends StatelessWidget {
  const MediaNoServersState({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(kDefaultPadding * 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(FeatureIcons.media, size: 48, color: theme.highlightColor),
            const SizedBox(height: kDefaultPadding),
            Text(
              context.t.media_no_servers,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: kDefaultPadding / 2 - 2),
            Text(
              context.t.media_no_servers_desc,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.highlightColor,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class MediaEmptyState extends StatelessWidget {
  const MediaEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(FeatureIcons.media, size: 40, color: theme.highlightColor),
          const SizedBox(height: kDefaultPadding),
          Text(
            context.t.media_empty,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.highlightColor,
            ),
          ),
        ],
      ),
    );
  }
}
