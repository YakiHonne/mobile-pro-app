import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/common/responsive.dart';
import 'package:yaki_pro/views/analytics/widgets/followers_list_sheet.dart';
import 'package:yaki_pro/views/widgets/modal_sheet_container.dart';
import 'package:yaki_pro/views/widgets/adaptive_modal.dart';

void main() {
  testWidgets('desktop sheet surface has no extra vertical padding or border', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAdaptiveModal<void>(
                context: context,
                builder: (_) => const ModalSheetContainer(
                  child: SizedBox(height: 160, width: 200),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final bodyFinder = find.byType(ModalSheetContainer);
    final dialog = tester.getRect(
      find.ancestor(of: bodyFinder, matching: find.byType(ClipRRect)).first,
    );
    final body = tester.getRect(bodyFinder);
    expect(body.top, dialog.top);
    expect(body.bottom, dialog.bottom);
    final container = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(ModalSheetContainer),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(container.decoration, isNull);
  });

  testWidgets('followers fill the desktop dialog', (tester) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    final theme = ThemeCubit();
    addTearDown(theme.close);
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      TranslationProvider(
        child: BlocProvider.value(
          value: theme,
          child: MaterialApp(
            builder: (context, child) => ResponsiveBreakpoints.builder(
              child: child!,
              breakpoints: kResponsiveBreakpoints,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showFollowersListSheet(
                    context,
                    title: 'Followers',
                    subtitle: 'Jan 1, 2026',
                    accentColor: Colors.blue,
                    records: [],
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final surfaceFinder = find
        .descendant(
          of: find.byType(DraggableScrollableSheet),
          matching: find.byType(Container),
        )
        .first;
    final dialog = tester.getRect(
      find.ancestor(of: surfaceFinder, matching: find.byType(ClipRRect)).first,
    );
    final surface = tester.getRect(surfaceFinder);
    expect(surface.top, dialog.top);
    expect(surface.bottom, dialog.bottom);
    final decoration =
        tester.widget<Container>(surfaceFinder).decoration! as BoxDecoration;
    expect(decoration.border, isNull);
    expect(decoration.borderRadius, BorderRadius.zero);
  });
  testWidgets('desktop modal centers and returns its result', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetPhysicalSize);
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showAdaptiveModal<String>(
                  context: context,
                  builder: (context) => TextButton(
                    onPressed: () => Navigator.pop(context, 'synthetic'),
                    child: const Text('Accept'),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(tester.getSize(find.byType(Dialog)).width, lessThanOrEqualTo(560));
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(result, 'synthetic');
  });

  testWidgets('escape respects a modal PopScope', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAdaptiveModal<void>(
                context: context,
                builder: (_) =>
                    const PopScope(canPop: false, child: Text('Busy')),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Busy'), findsOneWidget);
  });
}
