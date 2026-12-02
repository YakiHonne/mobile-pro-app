import '../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:yaki_pro/views/widgets/app_icon.dart';
import 'package:yaki_pro/views/widgets/dotted_container.dart';

import '../../logic/energy_mapper_cubit/energy_mapper_cubit.dart';
import '../../utils/utils.dart';
import '../widgets/modal_sheet_container.dart';
import 'widgets/energy_chart.dart';
import 'widgets/energy_chip_row.dart';
import 'widgets/energy_detail_panel.dart';
import 'widgets/shimmer_box.dart';

// Exported so callers don't need to import the helpers file directly.
export 'widgets/energy_helpers.dart' show energyColor;

Future<void> showEnergyMapper(
  BuildContext context,
  String content, {
  @visibleForTesting EnergyMapperCubit Function()? createCubit,
}) {
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        _EnergyMapperSheet(content: content, createCubit: createCubit),
  );
}

class _EnergyMapperSheet extends StatefulWidget {
  const _EnergyMapperSheet({required this.content, this.createCubit});
  final String content;
  final EnergyMapperCubit Function()? createCubit;

  @override
  State<_EnergyMapperSheet> createState() => _EnergyMapperSheetState();
}

class _EnergyMapperSheetState extends State<_EnergyMapperSheet> {
  late final EnergyMapperCubit _cubit;
  final ScrollController _chipScroll = ScrollController();

  static const double _chipWidth = EnergyChipRow.chipWidth;
  static const double _chipGap = EnergyChipRow.chipGap;

  @override
  void initState() {
    super.initState();
    _cubit = widget.createCubit?.call() ?? EnergyMapperCubit();
    _cubit.analyze(widget.content);
  }

  @override
  void dispose() {
    _chipScroll.dispose();
    _cubit.close();
    super.dispose();
  }

  void _selectSentence(int index, int total) {
    _cubit.selectSentence(index);
    _scrollChipIntoView(index);
  }

  void _scrollChipIntoView(int index) {
    if (!_chipScroll.hasClients) return;
    final itemWidth = _chipWidth + _chipGap;
    final targetOffset = index * itemWidth;
    final viewportWidth = _chipScroll.position.viewportDimension;
    final currentOffset = _chipScroll.offset;
    if (targetOffset < currentOffset ||
        targetOffset + _chipWidth > currentOffset + viewportWidth) {
      final to = (targetOffset - viewportWidth / 2 + _chipWidth / 2).clamp(
        0.0,
        _chipScroll.position.maxScrollExtent,
      );
      _chipScroll.animateTo(
        to,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ReadableColumn(
      alignment: Alignment.bottomCenter,
      child: ModalSheetContainer(
        child: BlocProvider.value(
          value: _cubit,
          child: BlocBuilder<EnergyMapperCubit, EnergyMapperState>(
            builder: (context, state) {
              final content = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ModalBottomSheetHandle(),
                  _buildHeader(theme, state),
                  const SizedBox(height: kDefaultPadding / 2),
                  const Divider(height: 1),
                  if (state.isLoading)
                    _buildSkeleton(theme)
                  else if (state.error != null)
                    _buildEmpty(theme, message: state.error)
                  else if (state.sentences.isEmpty)
                    _buildEmpty(theme, message: t.energy_mapper_empty)
                  else ...[
                    EnergyLineChart(
                      sentences: state.sentences,
                      selectedIndex: state.selectedIndex,
                      onSelectSentence: (i) =>
                          _selectSentence(i, state.sentences.length),
                    ),
                    const Divider(height: 1),
                    EnergyChipRow(
                      sentences: state.sentences,
                      selectedIndex: state.selectedIndex,
                      scrollController: _chipScroll,
                      onSelect: (i) =>
                          _selectSentence(i, state.sentences.length),
                      onDeselect: (_) => _cubit.clearSelection(),
                    ),
                    const Divider(height: 1),
                    EnergyDetailPanel(
                      selectedIndex: state.selectedIndex,
                      sentences: state.sentences,
                    ),
                  ],
                  SizedBox(height: MediaQuery.of(context).padding.bottom),
                ],
              );
              return SingleChildScrollView(child: content);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, EnergyMapperState state) {
    return Padding(
      padding: const EdgeInsets.all(kDefaultPadding / 4),
      child: Column(
        spacing: kDefaultPadding / 4,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const AppIcon(LucideIcons.zap, color: kGreen, size: 18),
              const SizedBox(width: kDefaultPadding / 4),
              Text(
                t.energy_mapper_title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.1,
                  color: kGreen,
                ),
              ),
            ],
          ),
          Text(
            state.isLoading ? t.energy_mapper_loading : state.summary ?? '',
            style: TextStyle(fontSize: 12, color: theme.highlightColor),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSkeleton(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(kDefaultPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShimmerBox(
            width: double.infinity,
            height: 130,
            radius: kDefaultPadding / 2,
            theme: theme,
          ),
          const SizedBox(height: kDefaultPadding),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _skeletonChips(theme),
          ),
          const SizedBox(height: kDefaultPadding),
          ShimmerBox(
            width: double.infinity,
            height: 80,
            radius: kDefaultPadding / 2,
            theme: theme,
          ),
        ],
      ),
    );
  }

  Widget _skeletonChips(ThemeData theme) => Row(
    children: List.generate(
      5,
      (i) => Padding(
        padding: EdgeInsets.only(right: i < 4 ? EnergyChipRow.chipGap : 0),
        child: ShimmerBox(
          width: EnergyChipRow.chipWidth,
          height: 32,
          radius: kDefaultPadding / 4,
          theme: theme,
        ),
      ),
    ),
  );

  Widget _buildEmpty(ThemeData theme, {String? message}) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: kDefaultPadding * 1.5,
        horizontal: kDefaultPadding,
      ),
      child: Center(
        child: Text(
          message ?? t.energy_mapper_empty,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: theme.highlightColor),
        ),
      ),
    );
  }
}
