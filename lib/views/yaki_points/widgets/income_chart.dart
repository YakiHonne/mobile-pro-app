import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../models/points_system_models.dart';
import '../../../utils/utils.dart';

class PointsIncomeChart extends StatefulWidget {
  const PointsIncomeChart({super.key, required this.chart});
  final List<Chart> chart;

  @override
  State<PointsIncomeChart> createState() => _PointsIncomeChartState();
}

class _PointsIncomeChartState extends State<PointsIncomeChart> {
  int _touchedIndex = -1;

  double _highestNumber() {
    final list = widget.chart.map((e) => e.action?.allTimePoints ?? 0).toList();
    if (list.isEmpty) return 1;
    final highest = list.reduce(max);
    return (highest == 0 ? 1 : highest).toDouble();
  }

  BarChartGroupData _makeGroup(int x, double y, bool isTouched) {
    final theme = Theme.of(context);
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: isTouched ? y + (_highestNumber() / 20) : y,
          color: isTouched ? theme.primaryColor : kRed,
          width: 20,
          backDrawRodData: BackgroundBarChartRodData(
            show: true,
            toY: _highestNumber() + _highestNumber() / 10,
            color: theme.scaffoldBackgroundColor,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final groups = List.generate(
      widget.chart.length,
      (i) => _makeGroup(
        i,
        (widget.chart[i].action?.allTimePoints ?? 0).toDouble() +
            (_highestNumber() / 10),
        i == _touchedIndex,
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border.all(width: 0.5, color: theme.dividerColor),
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
      ),
      padding: const EdgeInsets.all(kDefaultPadding / 2),
      height: 320,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t.analytics_chart_engagement,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: kDefaultPadding / 2),
          Expanded(
            child: BarChart(
              BarChartData(
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    tooltipBorderRadius: BorderRadius.circular(
                      kDefaultPadding / 2,
                    ),
                    tooltipPadding: const EdgeInsets.symmetric(
                      horizontal: kDefaultPadding / 2,
                      vertical: kDefaultPadding / 4,
                    ),
                    fitInsideVertically: true,
                    fitInsideHorizontally: true,
                    tooltipBorder: const BorderSide(color: kGreen),
                    getTooltipColor: (_) => theme.primaryColorLight,
                    maxContentWidth: double.infinity,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final item = widget.chart[groupIndex];
                      return BarTooltipItem(
                        '',
                        theme.textTheme.labelSmall!.copyWith(
                          color: theme.primaryColorDark,
                        ),
                        children: [
                          TextSpan(
                            children: [
                              TextSpan(text: item.standard.displayName),
                              TextSpan(
                                text: ' • ',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              TextSpan(
                                text: '${item.action?.allTimePoints ?? 0} ',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.primaryColor,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const TextSpan(text: 'xp\n'),
                              TextSpan(
                                text: context.t.points_last_gained(
                                  date: item.action != null
                                      ? dateFormat4.format(
                                          item.action!.lastUpdated,
                                        )
                                      : 'N/A',
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  touchCallback: (event, response) {
                    setState(() {
                      if (!event.isInterestedForInteractions ||
                          response == null ||
                          response.spot == null) {
                        _touchedIndex = -1;
                      } else {
                        _touchedIndex = response.spot!.touchedBarGroupIndex;
                      }
                    });
                  },
                ),
                titlesData: FlTitlesData(
                  rightTitles: const AxisTitles(),
                  topTitles: const AxisTitles(),
                  leftTitles: const AxisTitles(),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 45,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (i >= widget.chart.length) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          space: 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: kDefaultPadding / 4,
                            ),
                            child: Text(
                              '${widget.chart[i].action?.allTimePoints ?? 0}\nxp',
                              style: TextStyle(
                                color: theme.highlightColor,
                                fontSize: 12,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                barGroups: groups,
                gridData: const FlGridData(show: false),
              ),
            ),
          ),
          const SizedBox(height: kDefaultPadding / 2),
        ],
      ),
    );
  }
}
