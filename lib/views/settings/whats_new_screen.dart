import 'package:flutter/material.dart';

import '../../utils/utils.dart';
import '../widgets/glass/yaki_glass_nav_app_bar.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import 'widgets/settings_primitives.dart';

/// In-app changelog. Add a new [_Release] at the top of [_releases] each
/// time a user-facing change ships.
class WhatsNewScreen extends StatelessWidget {
  const WhatsNewScreen({super.key});

  static Route<void> route() {
    return MaterialPageRoute(
      builder: (context) => YakiGlassScaffold(
        appBar: YakiGlassNavAppBar(title: context.t.whatsNew),
        body: const WhatsNewScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ReadableColumn(
      maxWidth: 900,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(height: yakiGlassScaffoldTopInset(context)),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                kDefaultPadding + 4,
                kDefaultPadding / 2,
                kDefaultPadding,
                kDefaultPadding / 2,
              ),
              child: Text(
                context.t.whatsNew_intro,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ),
          ),
          for (final release in _releases)
            SliverToBoxAdapter(child: _ReleaseCard(release: release)),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({required this.release});

  final _Release release;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionLabel('${release.version}  ·  ${release.date}'),
        SettingsGroupCard(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding,
                vertical: kDefaultPadding / 2 + 4,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final note in release.notes)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: note == release.notes.last
                            ? 0
                            : kDefaultPadding / 2,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(
                              top: 6,
                              right: kDefaultPadding / 2,
                            ),
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: theme.primaryColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              note,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.primaryColorDark,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Release {
  const _Release({
    required this.version,
    required this.date,
    required this.notes,
  });

  final String version;
  final String date;
  final List<String> notes;
}

const _releases = <_Release>[
  _Release(
    version: '1.0.0',
    date: 'August 2026',
    notes: [
      'Analytics dashboard with followers, engagement, top content and drill-downs.',
      'Content library for your notes and articles, with inline AI editing.',
      'Subscription plans paid by Lightning or Stripe, plus subscriber management.',
      'Media library backed by your Blossom servers.',
      'Eight languages, four themes and adjustable text size.',
    ],
  ),
];
