import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/views/content/widgets/content_helpers.dart';

void main() {
  testWidgets('content copy reports only the completed clipboard outcome', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    final theme = ThemeCubit();
    addTearDown(theme.close);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var pending = Completer<Object?>();
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) {
      if (call.method == 'Clipboard.setData') return pending.future;
      return Future.value();
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      BlocProvider.value(
        value: theme,
        child: MaterialApp(
          navigatorKey: YNavigator.navigatorKey,
          home: TranslationProvider(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    copyToClipboard(context, 'synthetic', 'Copied fixture'),
                child: const Text('Copy fixture'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Copy fixture'));
    await tester.pump();
    expect(find.text('Copied fixture'), findsNothing);
    pending.complete(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Copied fixture'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 300));
    pending = Completer<Object?>();
    await tester.tap(find.text('Copy fixture'));
    pending.completeError(PlatformException(code: 'unavailable'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Copied fixture'), findsNothing);
    expect(find.text(t.somethingWentWrong), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 300));
  });
}
