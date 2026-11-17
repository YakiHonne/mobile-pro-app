import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:yaki_pro/common/responsive.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/analytics_cubit/analytics_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/models/analytics_model.dart';
import 'package:yaki_pro/views/analytics/analytics_screen.dart';
import 'package:yaki_pro/views/analytics/widgets/chart_card.dart';
import 'package:yaki_pro/views/analytics/widgets/stat_cards.dart';
import 'package:yaki_pro/views/analytics/widgets/top_content_table.dart';

void main() {
  testWidgets('populated chart and sorted table survive tabs and resize', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var width = 360.0;
    var tab = 0;
    var days = 30;
    late StateSetter update;
    final items = [
      ContentStat(
        eventId: 'a',
        kind: 30023,
        publishedAt: 1,
        title: 'Alpha',
        reactionsCount: 1,
      ),
      ContentStat(
        eventId: 'b',
        kind: 30023,
        publishedAt: 2,
        title: 'Beta',
        reactionsCount: 2,
      ),
    ];
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return SizedBox(
                    width: width,
                    height: 500,
                    child: MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(textScaler: const TextScaler.linear(1.5)),
                      child: IndexedStack(
                        index: tab,
                        children: [
                          CustomScrollView(
                            slivers: [
                              SliverToBoxAdapter(
                                child: AnalyticsChartBody(
                                  key: const PageStorageKey('test-chart'),
                                  title: 'Populated',
                                  seriesBuilder: (selected, _) {
                                    days = selected;
                                    return [
                                      const TimeSeriesPoint(
                                        date: '2026-11-16',
                                        value: 42,
                                      ),
                                    ];
                                  },
                                  barColor: Colors.amber,
                                  valueLabel: 'Value',
                                  stats: null,
                                  defaultDays: 30,
                                  hasFullAccess: true,
                                ),
                              ),
                              AnalyticsTopContent(
                                key: const PageStorageKey('test-table'),
                                items: items,
                              ),
                            ],
                          ),
                          const Text('Other tab'),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BarChart), findsOneWidget);
    Focus.of(tester.element(find.text('7d'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(days, 7);
    await tester.scrollUntilVisible(
      find.text('Alpha'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Reactions'));
    await tester.pumpAndSettle();
    Focus.of(tester.element(find.byTooltip('Reactions'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Alpha')).dy,
      lessThan(tester.getTopLeft(find.text('Beta')).dy),
    );
    update(() {
      width = 700;
      tab = 1;
    });
    await tester.pumpAndSettle();
    update(() {
      width = 320;
      tab = 0;
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Alpha')).dy,
      lessThan(tester.getTopLeft(find.text('Beta')).dy),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 1800));
    await tester.pumpAndSettle();
    expect(days, 7);
    await tester.scrollUntilVisible(
      find.text('Alpha'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Alpha')).dy,
      lessThan(tester.getTopLeft(find.text('Beta')).dy),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('content table stays scrollable and ordered on resize at 2x', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var width = 320.0;
    late StateSetter resize;
    final items = [
      ContentStat(
        eventId: 'a',
        kind: 30023,
        publishedAt: 0,
        title: 'Alpha',
        reactionsCount: 1,
      ),
      ContentStat(
        eventId: 'b',
        kind: 30023,
        publishedAt: 0,
        title: 'Beta',
        reactionsCount: 2,
      ),
    ];
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  resize = setState;
                  return SizedBox(
                    width: width,
                    height: 500,
                    child: MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(textScaler: const TextScaler.linear(2)),
                      child: CustomScrollView(
                        slivers: [AnalyticsTopContent(items: items)],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Beta')).dy,
      lessThan(tester.getTopLeft(find.text('Alpha')).dy),
    );
    final initialLeft = tester.getTopLeft(find.text('Alpha')).dx;
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(-200, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Alpha')).dx, lessThan(initialLeft));
    resize(() => width = 700);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Beta')).dy,
      lessThan(tester.getTopLeft(find.text('Alpha')).dy),
    );
    expect(find.byType(SingleChildScrollView), findsWidgets);
  });
  testWidgets('real analytics screen retains chart period across pane resize', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final analytics = AnalyticsCubit();
    final auth = YakiProAuthCubit();
    addTearDown(analytics.close);
    addTearDown(auth.close);
    var width = 360.0;
    late StateSetter resize;
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: analytics),
            BlocProvider.value(value: auth),
          ],
          child: MaterialApp(
            builder: (context, child) => ResponsiveBreakpoints.builder(
              breakpoints: kResponsiveBreakpoints,
              child: child!,
            ),
            home: Scaffold(
              body: Center(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    resize = setState;
                    return SizedBox(
                      width: width,
                      height: 500,
                      child: MediaQuery(
                        data: MediaQuery.of(
                          context,
                        ).copyWith(textScaler: const TextScaler.linear(2)),
                        child: const AnalyticsScreen(),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sats Earned'), 200);
    await tester.ensureVisible(find.text('7d').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('7d').first);
    await tester.pumpAndSettle();
    int selectedDays() {
      final text = tester.widget<Text>(find.text('7d').first);
      return text.style?.fontWeight == FontWeight.w700 ? 7 : 30;
    }

    expect(selectedDays(), 7);
    resize(() => width = 700);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(selectedDays(), 7);
    resize(() => width = 320);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(selectedDays(), 7);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sats Earned'), 200);
    await tester.pumpAndSettle();
    expect(selectedDays(), 7);
  });
  testWidgets('statistics and chart fit a resized desktop pane at 2x', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var width = 360.0;
    var days = 0;
    late StateSetter resize;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  resize = setState;
                  return SizedBox(
                    width: width,
                    height: 500,
                    child: MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(textScaler: const TextScaler.linear(2)),
                      child: CustomScrollView(
                        slivers: [
                          const AnalyticsStatCards(stats: null),
                          SliverToBoxAdapter(
                            child: AnalyticsChartBody(
                              title: 'Synthetic chart',
                              seriesBuilder: (selected, _) {
                                days = selected;
                                return [];
                              },
                              barColor: Colors.amber,
                              valueLabel: 'Value',
                              stats: null,
                              defaultDays: 30,
                              hasFullAccess: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('7d'), 200);
    await tester.ensureVisible(find.text('7d'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('7d'));
    await tester.pumpAndSettle();
    expect(days, 7);
    resize(() => width = 700);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(days, 7);
    resize(() => width = 320);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(days, 7);
  });
}
