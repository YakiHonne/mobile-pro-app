import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/views/subscribers/widgets/manage_subs_tour.dart';

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    TranslationProvider(
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => maybeShowManageSubsTour(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
  });

  testWidgets('shows once, walks all steps, then marks itself seen', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Premium posts need a premium relay'), findsOneWidget);
    expect(localDatabaseRepository.getSeenManageSubsTour(), isTrue);

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }

    expect(find.text('Three views of your subscribers'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('Three views of your subscribers'), findsNothing);

    // Second visit: already seen, does not show again.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Premium posts need a premium relay'), findsNothing);
  });

  testWidgets('skip dismisses immediately', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Premium posts need a premium relay'), findsNothing);
  });

  testWidgets('showManageSubsTour replays even when already seen', (
    tester,
  ) async {
    await localDatabaseRepository.setSeenManageSubsTour();

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showManageSubsTour(context),
                child: const Text('replay'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('replay'));
    await tester.pumpAndSettle();

    expect(find.text('Premium posts need a premium relay'), findsOneWidget);
  });
}
