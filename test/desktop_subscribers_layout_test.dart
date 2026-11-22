import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/subscribers_cubit/subscribers_cubit.dart';
import 'package:yaki_pro/utils/theme/desktop_theme.dart';
import 'package:yaki_pro/views/subscribers/subscribers_screen.dart';
import 'package:yaki_pro/views/subscribers/widgets/delegated_tab.dart';
import 'package:yaki_pro/views/subscribers/widgets/direct_tab.dart';
import 'package:yaki_pro/views/subscribers/widgets/payments_tab.dart';

class _StubCubit extends Cubit<SubscribersState> implements SubscribersCubit {
  _StubCubit(super.initialState);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final width in [420.0, 720.0]) {
    testWidgets('subscriber tabs switch sections at $width', (tester) async {
      final cubit = _StubCubit(const SubscribersState(hasAccessEvent: true));
      final tabs = TabController(length: 3, vsync: tester);
      addTearDown(cubit.close);
      addTearDown(tabs.dispose);
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            theme: desktopTheme(ThemeData()),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: SingleChildScrollView(
                    child: BlocProvider<SubscribersCubit>.value(
                      value: cubit,
                      child: SubscribersTabbedSections(tabs: tabs),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(DelegatedTab), findsOneWidget);
      expect(find.byType(DirectTab), findsNothing);
      tabs.index = 1;
      await tester.pump();
      expect(find.byType(DelegatedTab), findsNothing);
      expect(tester.getSize(find.byType(DirectTab)).width, width);
      expect(find.text('Add'), findsOneWidget);
      tabs.index = 2;
      await tester.pump();
      expect(find.byType(DirectTab), findsNothing);
      expect(tester.getSize(find.byType(PaymentsTab)).width, width);
      expect(tester.takeException(), isNull);
    });
  }
}
