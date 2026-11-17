import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/views/login/widgets/login_brand_column.dart';
import 'package:yaki_pro/views/login/widgets/login_card.dart';
import 'package:yaki_pro/views/login/widgets/login_layouts.dart';

void main() {
  testWidgets('desktop wide login scrolls branding in a short window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    isExternalSignerInstalled = false;
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    final themeCubit = ThemeCubit();
    addTearDown(themeCubit.close);
    final keyController = TextEditingController();
    final bunkerController = TextEditingController();
    addTearDown(keyController.dispose);
    addTearDown(bunkerController.dispose);
    void noop() {}
    await tester.pumpWidget(
      TranslationProvider(
        child: BlocProvider.value(
          value: themeCubit,
          child: MaterialApp(
            home: Scaffold(
              body: LoginWideLayout(
                step: LoginStep.options,
                loading: false,
                obscureKey: true,
                keyController: keyController,
                bunkerController: bunkerController,
                onStepChanged: (_) {},
                onToggleObscure: noop,
                onChanged: noop,
                onLoginWithKey: noop,
                onLoginWithAmber: noop,
                onLoginWithBunker: noop,
                onLoginWithGoogle: noop,
                onLoginSuccess: noop,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final scrollable = find.ancestor(
      of: find.byType(LoginBrandColumn),
      matching: find.byType(Scrollable),
    );
    expect(scrollable, findsOneWidget);
    await tester.drag(scrollable, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text(t.login_factRelayRedundant)).dy,
      lessThanOrEqualTo(500),
    );
    expect(tester.takeException(), isNull);
  });
}
