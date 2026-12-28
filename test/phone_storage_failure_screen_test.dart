import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/views/startup/phone_storage_failure_screen.dart';

import 'secure_storage_errors_test.dart' show FakeSecureStorage;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository(
      storage: FakeSecureStorage(),
    );
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  Future<void> pump(
    WidgetTester tester, {
    Future<void> Function()? retry,
    Future<void> Function()? removeAccount,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TranslationProvider(
        child: PhoneStorageFailureApp(
          retry: retry ?? () async => throw StateError('synthetic'),
          removeAccount: removeAccount ?? () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a retry shows progress, then says it still fails', (
    tester,
  ) async {
    final attempt = Completer<void>();
    await pump(tester, retry: () => attempt.future);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.byType(SpinKitCircle), findsOneWidget);
    await tester.tap(find.text('Remove account'), warnIfMissed: false);
    await tester.pump();
    expect(find.text('Remove account from this phone?'), findsNothing);

    attempt.completeError(StateError('synthetic'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Still can’t open it'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('removal needs a confirmation and then starts the app', (
    tester,
  ) async {
    final calls = <String>[];
    await pump(
      tester,
      retry: () async => calls.add('retry'),
      removeAccount: () async => calls.add('remove'),
    );
    await tester.tap(find.text('Remove account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('have no backup'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);

    await tester.tap(find.text('Remove account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pump();
    await tester.pump();
    expect(calls, ['remove', 'retry']);
  });

  testWidgets('a failed removal says so and does not start the app', (
    tester,
  ) async {
    var retries = 0;
    await pump(
      tester,
      retry: () async => retries++,
      removeAccount: () async => throw StateError('synthetic'),
    );
    await tester.tap(find.text('Remove account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.textContaining('couldn’t be removed'), findsOneWidget);
    expect(retries, 0);
  });

  for (final locale in AppLocale.values) {
    testWidgets('fits a small phone with large text in ${locale.name}', (
      tester,
    ) async {
      await prefs.setDouble('text_scale_factor', 1.5);
      await tester.runAsync(() => LocaleSettings.setLocale(locale));
      await pump(tester);
      expect(find.text(locale.buildSync().storage_failure_title), findsOne);
      await tester.ensureVisible(
        find.text(locale.buildSync().storage_failure_remove),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(locale.buildSync().storage_failure_remove));
      await tester.pumpAndSettle();
      expect(
        find.text(locale.buildSync().storage_failure_confirm_title),
        findsOne,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
