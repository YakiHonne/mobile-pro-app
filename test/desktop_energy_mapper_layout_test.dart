import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/common/responsive.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/energy_mapper_cubit/energy_mapper_cubit.dart';
import 'package:yaki_pro/views/energy_mapper/energy_mapper_screen.dart';
import 'package:yaki_pro/views/energy_mapper/widgets/energy_chip_row.dart';

class FakeEnergyMapper extends EnergyMapperCubit {
  @override
  Future<void> analyze(String content) async {
    emit(const EnergyMapperState(isLoading: true));
  }

  void showResult() => emit(
    EnergyMapperState(
      summary: 'Synthetic summary. ' * 12,
      sentences: [
        SentenceEnergy(
          index: 0,
          text: 'Synthetic sentence with a long explanation. ' * 20,
          score: 60,
          label: 'Moderate',
          reasons: ['Synthetic reason'],
        ),
      ],
    ),
  );

  void showError() =>
      emit(EnergyMapperState(error: t.energy_mapper_error));
  void showEmpty() => emit(const EnergyMapperState());
}

void main() {
  testWidgets('Energy Mapper fits a short desktop pane and retains selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cubit = FakeEnergyMapper();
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
                onPressed: () => showEnergyMapper(
                  context,
                  'Synthetic text',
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
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    cubit.showResult();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    final chip = find.descendant(
      of: find.byType(EnergyChipRow),
      matching: find.text('S1'),
    );
    await tester.ensureVisible(chip);
    await tester.pump();
    await tester.tap(chip);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(cubit.state.selectedIndex, 0);
    tester.view.physicalSize = const Size(700, 500);
    await tester.pump(const Duration(milliseconds: 300));
    expect(cubit.state.selectedIndex, 0);
    expect(tester.takeException(), isNull);
    Focus.of(tester.element(chip)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 200));
    expect(cubit.state.selectedIndex, isNull);
    await tester.tap(chip);
    await tester.pump(const Duration(milliseconds: 200));
    expect(cubit.state.selectedIndex, 0);
    cubit.showError();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(t.energy_mapper_error), findsOneWidget);
    expect(find.text(t.energy_mapper_empty), findsNothing);
    cubit.showEmpty();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(t.energy_mapper_empty), findsOneWidget);
    Navigator.of(tester.element(find.text('Open'))).pop();
    await tester.pumpAndSettle();
    expect(cubit.isClosed, isTrue);
  });
}
