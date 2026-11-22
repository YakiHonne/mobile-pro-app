import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/common/responsive.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/analytics_cubit/analytics_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/views/analytics/analytics_screen.dart';
import 'package:yaki_pro/views/analytics/widgets/chart_card.dart';

void main() {
  testWidgets('desktop charts adapt to pane width and retain their period', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final analytics = AnalyticsCubit();
    final auth = YakiProAuthCubit();
    addTearDown(analytics.close);
    addTearDown(auth.close);
    var width = 960.0;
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
                      height: 900,
                      child: const AnalyticsScreen(),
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
    final charts = find.byType(AnalyticsChartBody);
    expect(charts, findsNWidgets(4));
    expect(
      tester.getTopLeft(charts.at(0)).dy,
      tester.getTopLeft(charts.at(1)).dy,
    );
    await tester.ensureVisible(find.text('7d').first);
    await tester.tap(find.text('7d').first);
    await tester.pumpAndSettle();
    resize(() => width = 700);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(charts.at(1)).dy,
      greaterThan(tester.getTopLeft(charts.at(0)).dy),
    );
    expect(
      tester.widget<Text>(find.text('7d').first).style?.fontWeight,
      FontWeight.w700,
    );
    expect(tester.takeException(), isNull);
  });
}
