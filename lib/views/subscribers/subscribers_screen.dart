import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../logic/subscribers_cubit/subscribers_cubit.dart';
import '../../utils/utils.dart';
import '../main/home_screen.dart';
import '../widgets/custom_icon_buttons.dart';
import 'widgets/delegated_tab.dart';
import 'widgets/direct_tab.dart';
import 'widgets/manage_subs_tour.dart';
import 'widgets/payments_tab.dart';
import 'widgets/relays_section.dart';
import 'widgets/subscribers_tab_bar.dart';

class SubscribersScreen extends StatelessWidget {
  const SubscribersScreen({
    super.key,
    this.scrollController,
    this.topInsetOverride,
  });

  final ScrollController? scrollController;

  /// Overrides the `HomeNav` top inset (used when embedded below a tab bar).
  final double? topInsetOverride;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SubscribersCubit()..load(),
      child: _SubscribersBody(
        scrollController: scrollController,
        topInsetOverride: topInsetOverride,
      ),
    );
  }
}

class _SubscribersBody extends StatefulWidget {
  const _SubscribersBody({this.scrollController, this.topInsetOverride});

  final ScrollController? scrollController;
  final double? topInsetOverride;

  @override
  State<_SubscribersBody> createState() => _SubscribersBodyState();
}

class _SubscribersBodyState extends State<_SubscribersBody>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _tourChecked = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SubscribersCubit, SubscribersState>(
      buildWhen: (p, c) => p.status != c.status,
      builder: (context, state) {
        if (state.status == SubscribersStatus.loading) {
          return Center(
            child: SpinKitCircle(
              color: Theme.of(context).primaryColor,
              size: 32,
            ),
          );
        }

        if (!_tourChecked) {
          _tourChecked = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) maybeShowManageSubsTour(context);
          });
        }

        final insets = HomeNav.maybeOf(context);
        final topInset = widget.topInsetOverride ?? insets?.topInset ?? 0;

        return ReadableColumn(
          child: RefreshIndicator(
            onRefresh: () => context.read<SubscribersCubit>().load(),
            child: CustomScrollView(
              controller: widget.scrollController,
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: topInset)),
                const SliverToBoxAdapter(child: RelaysSection()),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      kDefaultPadding,
                      kDefaultPadding / 2,
                      kDefaultPadding,
                      0,
                    ),
                    child: Row(
                      children: [
                        Text(
                          context.t.nav_subscribers,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context).primaryColor,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const Spacer(),
                        CustomIconButton(
                          onClicked: () => showManageSubsTour(context),
                          icon: LucideIcons.circleHelp,
                          size: 18,
                          iconColor: Theme.of(context).hintColor,
                          backgroundColor: Colors.transparent,
                        ),
                      ],
                    ),
                  ),
                ),
                if (context.isTablet)
                  SliverToBoxAdapter(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  kDefaultPadding,
                                  kDefaultPadding / 2 + 2,
                                  kDefaultPadding,
                                  kDefaultPadding / 4,
                                ),
                                child: Text(
                                  context.t.subs_tab_delegated,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: Theme.of(context).highlightColor,
                                      ),
                                ),
                              ),
                              const DelegatedTab(),
                            ],
                          ),
                        ),
                        const SizedBox(width: kDefaultPadding / 2),
                        const Expanded(child: DirectTab()),
                        const SizedBox(width: kDefaultPadding / 2),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  kDefaultPadding,
                                  kDefaultPadding / 2 + 2,
                                  kDefaultPadding,
                                  kDefaultPadding / 4,
                                ),
                                child: Text(
                                  context.t.subs_tab_payments,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: Theme.of(context).highlightColor,
                                      ),
                                ),
                              ),
                              const PaymentsTab(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  SliverToBoxAdapter(child: SubscribersTabBar(tabs: _tabs)),
                  SliverToBoxAdapter(
                    // ponytail: only the selected tab is built — a TabBarView
                    // is a PageView and cannot size itself to its content.
                    child: AnimatedBuilder(
                      animation: _tabs,
                      builder: (context, _) => const [
                        DelegatedTab(),
                        DirectTab(),
                        PaymentsTab(),
                      ][_tabs.index],
                    ),
                  ),
                ],
                SliverToBoxAdapter(
                  child: SizedBox(height: insets?.bottomInset ?? 100),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
