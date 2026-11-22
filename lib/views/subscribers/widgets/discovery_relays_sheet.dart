import '../../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../../logic/relay_info_cubit/relay_info_cubit.dart';
import '../../../logic/subscribers_cubit/subscribers_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/fluid_blur_container.dart';
import 'relay_row.dart';

Future<void> showDiscoveryRelaysSheet(
  BuildContext context, {
  required List<String> relays,
  required SubscribersCubit subscribersCubit,
}) {
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BlocProvider.value(
      value: subscribersCubit,
      child: _DiscoveryRelaysSheet(relays: relays),
    ),
  );
}

class _DiscoveryRelaysSheet extends StatelessWidget {
  const _DiscoveryRelaysSheet({required this.relays});

  final List<String> relays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      initialChildSize: DesktopModalSurface.contains(context) ? 1 : 0.6,
      minChildSize: DesktopModalSurface.contains(context) ? 1 : 0.35,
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
              padding: const EdgeInsets.fromLTRB(
                kDefaultPadding,
                kDefaultPadding / 4,
                kDefaultPadding / 2 - 2,
                kDefaultPadding / 2,
              ),
              child: Text(
                context.t.relays_premium_relays,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: BlocBuilder<RelayInfoCubit, RelayInfoState>(
                builder: (context, relayInfoState) {
                  final infos = relayInfoState.relayInfos;
                  final premium = relays
                      .where((u) => infos[u]?.nips.contains('63') == true)
                      .toList();

                  if (premium.isEmpty) {
                    // Infos trickle in, so "none" is only true once all landed.
                    final pending = relays.any((u) => !infos.containsKey(u));

                    return Padding(
                      padding: const EdgeInsets.all(kDefaultPadding * 2),
                      child: Center(
                        child: pending
                            ? SpinKitCircle(color: theme.primaryColor, size: 24)
                            : Text(
                                context.t.relays_no_premium,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.highlightColor,
                                ),
                              ),
                      ),
                    );
                  }

                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(
                      kDefaultPadding,
                      0,
                      kDefaultPadding,
                      kDefaultPadding,
                    ),
                    itemCount: premium.length,
                    separatorBuilder: (context, _) =>
                        SizedBox(height: kDefaultPadding / 2 - 2),
                    itemBuilder: (context, i) => SubRelayRow(
                      row: RelayRow(url: premium[i]),
                      isDiscovery: true,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
