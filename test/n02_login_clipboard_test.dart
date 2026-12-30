import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/common/responsive.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/logify_cubit/logify_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/views/login/desktop_key_paste.dart';
import 'package:yaki_pro/views/login/login_screen.dart';

import 'au43_fakes.dart';

void main() {
  testWidgets('login screen rejects a late paste after editing', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    isExternalSignerInstalled = false;
    localDatabaseRepository = LocalDatabaseRepository();
    settingsCubit = FakeSettings();
    yakiProAuthCubit = YakiProAuthCubit();
    addTearDown(yakiProAuthCubit.close);
    final logify = LogifyCubit();
    addTearDown(logify.close);
    final theme = ThemeCubit();
    addTearDown(theme.close);
    final pending = Completer<Object?>();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) {
      if (call.method == 'Clipboard.getData') return pending.future;
      return Future.value();
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: theme),
          BlocProvider.value(value: logify),
        ],
        child: TranslationProvider(
          child: MaterialApp(
            navigatorKey: YNavigator.navigatorKey,
            builder: (context, child) => ResponsiveBreakpoints.builder(
              breakpoints: kResponsiveBreakpoints,
              child: child!,
            ),
            home: const Material(child: LoginScreen()),
          ),
        ),
      ),
    );
    await tester.tap(find.text(t.login_methodPrivateKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(t.login_pasteKey));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'typed while waiting');
    pending.complete({'text': 'synthetic clipboard'});
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'typed while waiting',
    );
    await tester.pumpWidget(const SizedBox());
  });
  test('login paste handles empty, errors, edits and stale requests', () async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var current = true;
    Future<KeyPasteResult> paste(Future<String?> Function() read) =>
        pasteDesktopLoginKey(
          controller: controller,
          readText: read,
          isCurrent: () => current,
        );
    expect(await paste(() async => null), KeyPasteResult.empty);
    expect(await paste(() async => ''), KeyPasteResult.empty);
    expect(
      await paste(() async => throw StateError('unavailable')),
      KeyPasteResult.failed,
    );
    var pending = Completer<String?>();
    var result = paste(() => pending.future);
    controller.text = 'typed while waiting';
    pending.complete('synthetic clipboard');
    expect(await result, KeyPasteResult.stale);
    expect(controller.text, 'typed while waiting');
    controller.clear();
    pending = Completer<String?>();
    result = paste(() => pending.future);
    current = false;
    pending.completeError(StateError('late failure'));
    expect(await result, KeyPasteResult.stale);
    expect(controller.text, isEmpty);
    current = true;
    expect(
      await paste(() async => 'synthetic clipboard'),
      KeyPasteResult.pasted,
    );
    expect(controller.text, 'synthetic clipboard');
  });
}
