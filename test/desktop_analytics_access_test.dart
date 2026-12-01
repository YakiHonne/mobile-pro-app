import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/common/responsive.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/analytics_cubit/analytics_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/models/analytics_model.dart';
import 'package:yaki_pro/models/yakipro_user_model.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/views/analytics/analytics_screen.dart';
import 'package:yaki_pro/views/analytics/widgets/chart_card.dart';

class FakeAuth extends YakiProAuthCubit {
  void setUser(YakiProUser user) => emit(YakiProAuthState(user: user));
}

class FakeAnalytics extends AnalyticsCubit {
  int refreshes = 0;
  int initializations = 0;
  @override
  Future<void> initialize() async {
    initializations++;
  }

  void setStateForTest(AnalyticsState state) => emit(state);
  @override
  Future<void> refresh() async {
    refreshes++;
  }
}

Widget shell(Widget child) => TranslationProvider(
  child: MaterialApp(
    builder: (context, child) => ResponsiveBreakpoints.builder(
      breakpoints: kResponsiveBreakpoints,
      child: child!,
    ),
    home: Scaffold(body: child),
  ),
);

void main() {
  testWidgets('synthetic loading, empty, populated and refresh', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final analytics = FakeAnalytics();
    final auth = YakiProAuthCubit();
    addTearDown(analytics.close);
    addTearDown(auth.close);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AnalyticsCubit>.value(value: analytics),
          BlocProvider.value(value: auth),
        ],
        child: shell(const AnalyticsScreen()),
      ),
    );
    await tester.pump();
    analytics.setStateForTest(
      const AnalyticsState(
        phase: SyncPhase.backfill,
        syncPercent: 40,
        syncMessage: 'Synthetic loading',
      ),
    );
    await tester.pump();
    expect(find.text('Syncing'), findsOneWidget);
    expect(find.text('Synthetic loading'), findsOneWidget);
    analytics.setStateForTest(const AnalyticsState(phase: SyncPhase.live));
    await tester.pump();
    expect(find.text('Syncing'), findsNothing);
    expect(find.text('No data for this period'), findsWidgets);
    analytics.setStateForTest(const AnalyticsState(phase: SyncPhase.error));
    await tester.pump();
    expect(find.text('Error updating data'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(analytics.initializations, 1);

    analytics.setStateForTest(
      AnalyticsState(
        phase: SyncPhase.live,
        stats: ProfileStats(pubkey: 'synthetic', notesCount: 3),
      ),
    );
    await tester.pump();
    expect(find.text('Reload all data'), findsOneWidget);
    Focus.of(tester.element(find.text('Reload all data'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(analytics.refreshes, 1);
    expect(tester.takeException(), isNull);
  });

  test('stale account work cannot resume or overwrite a newer error', () async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    var account = 'account-a';
    final waiting = Completer<void>();
    var calls = 0;
    final cubit = AnalyticsCubit(
      pubkeyProvider: () => account,
      relayWait: () async {},
      beforeFetch: () {
        calls++;
        if (calls == 1) return waiting.future;
        throw StateError('synthetic fetch failure');
      },
    );
    addTearDown(cubit.close);
    final first = cubit.initialize();
    while (calls == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    account = 'account-b';
    cubit.reset();
    await cubit.initialize();
    expect(cubit.state.phase, SyncPhase.error);
    waiting.complete();
    await first;
    expect(cubit.state.phase, SyncPhase.error);
    expect(cubit.state.stats, isNull);
    expect(prefs.getKeys().where((key) => key.contains('account-b')), isEmpty);
  });

  test('reset invalidates a pending refresh', () async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final waiting = Completer<void>();
    final reached = Completer<void>();
    final cubit = AnalyticsCubit(
      pubkeyProvider: () => 'account-a',
      relayWait: () {
        reached.complete();
        return waiting.future;
      },
    );
    addTearDown(cubit.close);
    final refresh = cubit.refresh();
    await reached.future;
    cubit.reset();
    waiting.complete();
    await refresh;
    expect(cubit.state.phase, SyncPhase.idle);
    expect(prefs.getKeys(), isEmpty);
  });

  testWidgets('screen applies trial and paid history gates', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    final theme = ThemeCubit();
    final analytics = FakeAnalytics();
    final auth = FakeAuth();
    addTearDown(theme.close);
    addTearDown(analytics.close);
    addTearDown(auth.close);
    auth.setUser(
      const YakiProUser(
        id: 'test',
        pubkey: 'test',
        plan: 'pro',
        active: true,
        inTrial: true,
      ),
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AnalyticsCubit>.value(value: analytics),
          BlocProvider<YakiProAuthCubit>.value(value: auth),
          BlocProvider.value(value: theme),
        ],
        child: shell(const AnalyticsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('1y').first, 200);
    await tester.ensureVisible(find.text('1y').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1y').first);
    await tester.pumpAndSettle();
    expect(find.text('Extended Analytics History'), findsOneWidget);
    Navigator.of(tester.element(find.text('Extended Analytics History'))).pop();
    await tester.pumpAndSettle();
    auth.setUser(
      const YakiProUser(id: 'test', pubkey: 'test', plan: 'pro', active: true),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('1y').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1y').first);
    await tester.pumpAndSettle();
    expect(find.text('Extended Analytics History'), findsNothing);
    expect(
      tester.widget<Text>(find.text('1y').first).style?.fontWeight,
      FontWeight.w700,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('chart-bar drilldown gates basic access and resolves paid data', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    final theme = ThemeCubit();
    addTearDown(theme.close);
    var full = false;
    var resolutions = 0;
    late StateSetter update;
    await tester.pumpWidget(
      BlocProvider.value(
        value: theme,
        child: shell(
          Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return SizedBox(
                  width: 600,
                  child: AnalyticsChartBody(
                    title: 'Chart',
                    seriesBuilder: (_, _) => [
                      const TimeSeriesPoint(date: '2026-11-16', value: 5),
                    ],
                    barColor: Colors.amber,
                    valueLabel: 'Value',
                    stats: null,
                    defaultDays: 30,
                    hasFullAccess: full,
                    drilldownBuilder: (_, _) {
                      resolutions++;
                      return [];
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    void selectBar() {
      final data = tester.widget<BarChart>(find.byType(BarChart)).data;
      final group = data.barGroups.first;
      final spot = BarTouchedSpot(
        group,
        0,
        group.barRods.first,
        0,
        null,
        -1,
        const FlSpot(0, 5),
        Offset.zero,
      );
      data.barTouchData.touchCallback!(
        FlTapUpEvent(TapUpDetails(kind: PointerDeviceKind.mouse)),
        BarTouchResponse(
          touchLocation: Offset.zero,
          touchChartCoordinate: Offset.zero,
          spot: spot,
        ),
      );
    }

    selectBar();
    await tester.pumpAndSettle();
    expect(find.text('Content Drill-Down'), findsOneWidget);
    expect(resolutions, 0);
    Navigator.of(tester.element(find.text('Content Drill-Down'))).pop();
    await tester.pumpAndSettle();
    update(() => full = true);
    await tester.pumpAndSettle();
    selectBar();
    await tester.pumpAndSettle();
    expect(resolutions, 1);
    expect(find.textContaining('November 16, 2026'), findsWidgets);
    expect(find.text('Content Drill-Down'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'basic history and follower drilldown show gates; paid access opens content',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      localDatabaseRepository = LocalDatabaseRepository();
      final theme = ThemeCubit();
      addTearDown(theme.close);
      var full = false;
      var selected = 0;
      late StateSetter update;
      await tester.pumpWidget(
        BlocProvider.value(
          value: theme,
          child: shell(
            Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return SizedBox(
                    width: 600,
                    child: SingleChildScrollView(
                      child: AnalyticsChartBody(
                        title: 'Synthetic',
                        seriesBuilder: (days, _) {
                          selected = days;
                          return [];
                        },
                        barColor: Colors.amber,
                        valueLabel: 'Value',
                        stats: null,
                        defaultDays: 30,
                        hasFullAccess: full,
                        followerRecords: const [],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('1y'));
      await tester.pumpAndSettle();
      expect(find.text('Extended Analytics History'), findsOneWidget);
      expect(selected, 30);
      Navigator.of(
        tester.element(find.text('Extended Analytics History')),
      ).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Followers list'));
      await tester.pumpAndSettle();
      expect(find.text('Content Drill-Down'), findsOneWidget);
      Navigator.of(tester.element(find.text('Content Drill-Down'))).pop();
      await tester.pumpAndSettle();
      update(() => full = true);
      await tester.pumpAndSettle();
      await tester.tap(find.text('1y'));
      await tester.pumpAndSettle();
      expect(selected, 365);
      await tester.tap(find.textContaining('Followers list'));
      await tester.pumpAndSettle();
      expect(find.text('Content Drill-Down'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
