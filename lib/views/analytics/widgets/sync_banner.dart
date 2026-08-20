import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/analytics_cubit/analytics_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/buttons_containers_widgets.dart';

class AnalyticsSyncBanner extends StatelessWidget {
  const AnalyticsSyncBanner({super.key, required this.state});
  final AnalyticsState state;

  static const _kAmber = Color(0xFFf59e0b);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SliverToBoxAdapter(
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          kDefaultPadding,
          kDefaultPadding / 2,
          kDefaultPadding,
          0,
        ),
        padding: const EdgeInsets.all(kDefaultPadding / 2 + 2),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _kAmber.withValues(alpha: 0.12),
              _kAmber.withValues(alpha: 0.04),
            ],
          ),
          borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
          border: Border.all(color: _kAmber.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: _kAmber.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: AppIcon(
                  LucideIcons.cloudDownload,
                  color: _kAmber,
                  size: 15,
                ),
              ),
            ),
            const SizedBox(width: kDefaultPadding / 2 + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Text(
                              context.t.analytics_syncing,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (state.syncMessage.isNotEmpty) ...[
                              DotContainer(
                                color: theme.highlightColor,
                                size: 3,
                              ),
                              Flexible(
                                child: Text(
                                  state.syncMessage,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.highlightColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            const SizedBox(width: kDefaultPadding / 2),
                            const SpinKitCircle(color: _kAmber, size: 14),
                          ],
                        ),
                      ),

                      if (state.syncPercent > 0)
                        Text(
                          '${state.syncPercent.floor()}%',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: _kAmber,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: state.syncPercent > 0
                          ? state.syncPercent / 100
                          : null,
                      minHeight: 3,
                      backgroundColor: _kAmber.withValues(alpha: 0.12),
                      valueColor: const AlwaysStoppedAnimation(_kAmber),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
