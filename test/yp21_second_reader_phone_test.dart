import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/second_reader_cubit/second_reader_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/second_reader/widgets/active_view.dart';
import 'package:yaki_pro/views/second_reader/widgets/picker_view.dart';
import 'package:yaki_pro/views/widgets/adaptive_modal.dart';

class _Reader extends SecondReaderCubit {
  void show(SecondReaderState state) => emit(state);
}

final _active = SecondReaderState(
  view: SecondReaderView.active,
  activePersona: secondReaderPersonas.first,
  reactions: [
    PersonaReaction(
      paragraphIndex: 0,
      comment: 'Synthetic feedback. ' * 40,
      sentiment: ReactionSentiment.negative,
    ),
  ],
);

void main() {
  late _Reader cubit;
  late ScrollController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    subscriptionCubit = SubscriptionCubit();
    cubit = _Reader();
    controller = ScrollController();
  });

  tearDown(() async {
    controller.dispose();
    await cubit.close();
    await subscriptionCubit.close();
  });

  // The views are mounted without the desktop dialog, as in the phone sheet.
  Future<void> pump(
    WidgetTester tester, {
    required Size size,
    double textScale = 1,
    bool active = false,
    bool desktop = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final view = active
        ? SecondReaderActiveView(
            content: '',
            onFixWithAi: (_) {},
            scrollController: controller,
          )
        : SecondReaderPickerView(content: '', scrollController: controller);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
          ),
          home: Scaffold(
            body: BlocProvider<SecondReaderCubit>.value(
              value: cubit,
              child: desktop ? DesktopModalSurface(child: view) : view,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double listHeight() => controller.position.viewportDimension;

  testWidgets('the persona list fills the sheet below the header', (
    tester,
  ) async {
    await pump(tester, size: const Size(390, 560));
    expect(tester.getBottomLeft(find.byType(ListView)).dy, 560);
    expect(listHeight(), greaterThan(560 * 0.8));

    cubit.show(const SecondReaderState(error: 'error'));
    await tester.pump();
    expect(find.text(t.second_reader_error), findsOneWidget);
    expect(tester.getBottomLeft(find.byType(ListView)).dy, 560);
    expect(listHeight(), greaterThan(560 * 0.65));
  });

  testWidgets('the reactions fill the space between header and persona', (
    tester,
  ) async {
    cubit.show(_active);
    await pump(tester, size: const Size(390, 560), active: true);
    expect(listHeight(), greaterThan(560 * 0.5));
    expect(
      tester.getBottomLeft(find.text(secondReaderPersonas.first.role)).dy,
      lessThan(560),
    );
  });

  for (final size in const [Size(320, 168), Size(320, 260), Size(390, 560)]) {
    testWidgets('large text does not overflow at $size', (tester) async {
      cubit.show(const SecondReaderState(error: 'min_words'));
      await pump(tester, size: size, textScale: 3);
      expect(tester.takeException(), isNull);
      expect(listHeight(), greaterThan(size.height * 0.3));

      cubit.show(const SecondReaderState(isAnalyzing: true));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('large text does not overflow with reactions at $size', (
      tester,
    ) async {
      cubit.show(_active);
      await pump(tester, size: size, textScale: 2, active: true);
      expect(tester.takeException(), isNull);
      expect(listHeight(), greaterThan(size.height * 0.28));
    });
  }

  testWidgets('the desktop dialog keeps its split', (tester) async {
    await pump(tester, size: const Size(560, 700), desktop: true);
    expect(listHeight(), closeTo((700 - 1) / 2, 0.5));
  });
}
