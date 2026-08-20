import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/blossom_cubit/blossom_cubit.dart';
import '../../../logic/blossom_cubit/blossom_state.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import 'server_dots.dart';

class ServerFilterRow extends StatelessWidget {
  const ServerFilterRow({super.key, required this.state});
  final BlossomState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<BlossomCubit>();
    final theme = Theme.of(context);

    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding / 2,
                vertical: kDefaultPadding / 4 + 1,
              ),
              itemCount: state.servers.length + 1,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: kDefaultPadding / 4),
              itemBuilder: (context, i) {
                final isAll = i == 0;
                final isSelected = isAll
                    ? state.selectedServerIndex == -1
                    : state.selectedServerIndex == i - 1;
                final label = isAll
                    ? context.t.media_all_servers
                    : state.servers[i - 1].split('//').last;

                return GestureDetector(
                  onTap: () => cubit.selectFilter(i - 1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: kDefaultPadding / 2,
                      vertical: kDefaultPadding / 4 - 3,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? theme.primaryColor
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(kDefaultPadding),
                      border: Border.all(
                        color: isSelected
                            ? theme.primaryColor
                            : theme.dividerColor,
                        width: 0.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!isAll) ...[
                          ServerDot(index: i - 1),
                          const SizedBox(width: kDefaultPadding / 4),
                        ],
                        Text(
                          label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isSelected
                                ? Colors.white
                                : theme.primaryColorDark,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w400,
                            fontSize: 11,
                          ),
                        ),
                        // Our own server gets a crown so it stands out among
                        // the user's third-party ones.
                        if (!isAll && isYakiBlossomServer(state.servers[i - 1]))
                          Padding(
                            padding: const EdgeInsets.only(
                              left: kDefaultPadding / 4,
                            ),
                            child: AppIcon(
                              LucideIcons.crown,
                              size: 12,
                              color: isSelected
                                  ? Colors.white
                                  : theme.primaryColorDark,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          VerticalDivider(width: 1, thickness: 0.5, color: theme.dividerColor),
          GestureDetector(
            onTap: cubit.toggleViewMode,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding / 2,
              ),
              child: AppIcon(
                state.isGridView ? FeatureIcons.grid : FeatureIcons.list,
                size: 18,
                color: theme.primaryColorDark,
              ),
            ),
          ),
          const SizedBox(width: kDefaultPadding / 4),
        ],
      ),
    );
  }
}

/// `true` when [url] points at the YakiHonne-run blossom server; compared by
/// host so a trailing slash or scheme difference still matches.
bool isYakiBlossomServer(String url) =>
    Uri.tryParse(url)?.host == Uri.parse(yakiProBlossomServer).host;
