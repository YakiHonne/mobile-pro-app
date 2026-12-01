import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/second_reader_cubit/second_reader_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/usage_limit.dart';
import 'package:yaki_pro/models/yakipro_subscription_model.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/second_reader/second_reader_screen.dart';

class FakeReader extends SecondReaderCubit {
  void loading() => emit(const SecondReaderState(isAnalyzing: true));
  void failure() => emit(const SecondReaderState(error: 'error'));
  @override
  Future<void> selectPersona(
    SecondReaderPersona persona,
    String article,
  ) async {
    result();
  }

  void result() => emit(
    SecondReaderState(
      view: SecondReaderView.active,
      activePersona: secondReaderPersonas.first,
      reactions: [
        PersonaReaction(
          paragraphIndex: 0,
          comment: 'Long synthetic feedback. ' * 30,
          sentiment: ReactionSentiment.negative,
        ),
      ],
    ),
  );
}

void main() {
  testWidgets('reader displays long feedback in a short pane', (tester) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    tester.view.physicalSize = const Size(360, 240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cubit = FakeReader();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSecondReader(
                  context,
                  'Synthetic',
                  onFixWithAi: (_) {},
                  createCubit: () => cubit,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    cubit.loading();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    cubit.failure();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(t.second_reader_error), findsOneWidget);
    expect(tester.takeException(), isNull);
    cubit.result();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text('Open'))).pop();
    await tester.pumpAndSettle();
    expect(cubit.isClosed, isTrue);
  });

  testWidgets('persona selection and feedback hand off to Ask AI', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cubit = FakeReader();
    String? handoff;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSecondReader(
                  context,
                  'Synthetic',
                  onFixWithAi: (value) => handoff = value,
                  createCubit: () => cubit,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Layla'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(cubit.state.view, SecondReaderView.active);
    subscriptionCubit.setUsageData(
      const YakiProUsageData(
        plan: 'basic',
        items: [
          YakiProUsageItem(
            key: kUsageKeyAskAi,
            label: 'AI',
            periodType: 'weekly',
            limit: 10,
            percentage: 100,
            resetAt: 0,
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text(t.second_reader_fix_with_ai), findsNothing);
    expect(find.text(t.usage_limit_reached_short), findsOneWidget);
    subscriptionCubit.setUsageData(
      const YakiProUsageData(plan: 'basic', items: []),
    );
    await tester.pump();
    await tester.pump();
    final fix = find.text(t.second_reader_fix_with_ai);
    await tester.ensureVisible(fix);
    await tester.pump();
    await tester.tap(fix);
    await tester.pumpAndSettle();
    expect(handoff, contains('Long synthetic feedback'));
    expect(cubit.isClosed, isTrue);
    expect(tester.takeException(), isNull);
  });
}
