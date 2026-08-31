import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/relay_info_cubit/relay_info_cubit.dart';
import '../../../logic/subscribers_cubit/subscribers_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import 'discovery_relays_sheet.dart';
import 'featured_relay_card.dart';
import 'relay_row.dart';

class RelaysSection extends StatefulWidget {
  const RelaysSection({super.key});

  @override
  State<RelaysSection> createState() => _RelaysSectionState();
}

class _RelaysSectionState extends State<RelaysSection> {
  bool _fetchingNew = false;
  final _pageCtrl = PageController(viewportFraction: 0.9);
  int _page = 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _onFetchNew() async {
    final cubit = context.read<SubscribersCubit>();
    setState(() => _fetchingNew = true);
    final relays = await cubit.fetchDiscoveryRelays();
    if (mounted) {
      setState(() => _fetchingNew = false);
      await showDiscoveryRelaysSheet(
        context,
        relays: relays,
        subscribersCubit: cubit,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(kDefaultPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.t.relays_title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.primaryColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _fetchingNew ? null : _onFetchNew,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding / 2 + 4,
                    vertical: kDefaultPadding / 2 - 2,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                icon: _fetchingNew
                    ? SpinKitCircle(color: kWhite, size: 14)
                    : const AppIcon(LucideIcons.plus, size: 16),
                label: Text(context.t.relays_new_btn),
              ),
            ],
          ),
          const SizedBox(height: kDefaultPadding / 2 + 2),
          const FeaturedRelayCard(),
          const SizedBox(height: kDefaultPadding / 2 + 2),
          BlocBuilder<SubscribersCubit, SubscribersState>(
            buildWhen: (p, c) => p.relayRows != c.relayRows,
            builder: (context, state) {
              // Rebuilds when relay infos land, which is what decides the order.
              return BlocBuilder<RelayInfoCubit, RelayInfoState>(
                builder: (context, _) => _buildRows(context, state),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRows(BuildContext context, SubscribersState state) {
    final theme = Theme.of(context);

    // The premium relay has its own card above. Non-premium relays stay in
    // `state.relayRows` — hidden here, but still published on kind-10002
    // updates, which read the full list off `currentUserRelayList`.
    final all = state.relayRows
        .where((r) => r.url != yakiProPremiumDefaultRelay)
        .toList();

    final rows = all.where((r) => r.isPremium).toList();

    if (rows.isEmpty) {
      // Until every relay's info lands, "no premium relays" is premature.
      final infos = relayInfoCubit.state.relayInfos;
      final pending = all.any((r) => !infos.containsKey(r.url));

      return Container(
        decoration: BoxDecoration(
          border: Border.all(width: 0.5, color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        ),
        padding: const EdgeInsets.symmetric(vertical: kDefaultPadding),
        child: Center(
          child: pending
              ? SpinKitCircle(color: theme.primaryColor, size: 24)
              : Text(
                  context.t.relays_empty,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
        ),
      );
    }

    if (context.isTablet) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = (constraints.maxWidth - kDefaultPadding / 2) / 2;
          return Wrap(
            spacing: kDefaultPadding / 2,
            runSpacing: kDefaultPadding / 2,
            children: rows
                .map(
                  (r) => SizedBox(
                    width: itemWidth,
                    child: SubRelayRow(row: r, isDiscovery: false),
                  ),
                )
                .toList(),
          );
        },
      );
    }

    const gap = kDefaultPadding / 2 - 2;

    final pages = <List<RelayRow>>[
      for (var i = 0; i < rows.length; i += 1)
        rows.sublist(i, (i + 1).clamp(0, rows.length)),
    ];
    final page = _page.clamp(0, pages.length - 1);

    return Column(
      children: [
        SizedBox(
          height: 115,
          child: PageView.builder(
            controller: _pageCtrl,
            padEnds: false,
            itemCount: pages.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, p) => Column(
              children: [
                for (final (i, r) in pages[p].indexed)
                  Padding(
                    padding: EdgeInsets.only(
                      top: i == 0 ? 0 : gap,
                      right: kDefaultPadding / 4,
                    ),
                    child: SubRelayRow(row: r, isDiscovery: false),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        _PageDots(count: pages.length, page: page),
      ],
    );
  }
}

/// At most `_kMaxDots` dots, windowed around the current page so a long relay
/// list doesn't grow an endless row.
const _kMaxDots = 5;

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.page});

  final int count;
  final int page;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = count.clamp(0, _kMaxDots);
    final start = (page - visible ~/ 2).clamp(0, count - visible);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = start; i < start + visible; i++)
          () {
            final isActive = i == page;
            // Edge dots shrink and fade only when more pages exist past them,
            // so the window reads as "there's more this way".
            final isEdge =
                (i == start && start > 0) ||
                (i == start + visible - 1 && i < count - 1);
            final size = isEdge ? 4.0 : 6.0;

            return AnimatedContainer(
              // Keyed by page so a sliding window doesn't animate widths across
              // the dot that scrolled out.
              key: ValueKey(i),
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              height: size,
              width: isActive ? 18 : size,
              decoration: BoxDecoration(
                color: (isActive ? theme.primaryColor : theme.dividerColor)
                    .withValues(alpha: isEdge ? 0.5 : 1),
                borderRadius: BorderRadius.circular(3),
                boxShadow: [
                  BoxShadow(
                    color: (isActive ? theme.primaryColor : Colors.black)
                        .withValues(alpha: isEdge ? 0.12 : 0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            );
          }(),
      ],
    );
  }
}
