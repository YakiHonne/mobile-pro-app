import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/models/yakipro_subscription_model.dart';
import 'package:yaki_pro/views/subscription/widgets/usage_section.dart';

class _SyntheticSubscriptionCubit extends SubscriptionCubit {
  _SyntheticSubscriptionCubit() : super(accountKey: () => 'synthetic') {
    emit(
      state.copyWith(
        subscriptionStatus: const YakiProSubscriptionStatus(active: true),
        usageData: const YakiProUsageData(
          plan: 'synthetic',
          items: [
            YakiProUsageItem(
              key: 'one',
              label: 'Writing assistant',
              periodType: '',
              limit: 100,
              percentage: 25,
              resetAt: 0,
            ),
            YakiProUsageItem(
              key: 'two',
              label: 'Second reader',
              periodType: '',
              limit: 100,
              percentage: 50,
              resetAt: 0,
            ),
            YakiProUsageItem(
              key: 'three',
              label: 'Translation service with a longer label',
              periodType: '',
              limit: -1,
              percentage: 0,
              resetAt: 0,
            ),
          ],
        ),
        redeemCodes: const [
          YakiProRedeemCode(
            code: 'SYNTHETIC',
            amount: 1000,
            status: false,
            preImage: '',
            reservedAt: 0,
          ),
        ],
      ),
    );
  }
  @override
  Future<void> loadRedeemCodes() async {}
  @override
  CodeRequestBlock? codeRequestBlock() => CodeRequestBlock.notLoggedIn;
}

void main() {
  testWidgets('usage cards remain compact and responsive', (tester) async {
    final cubit = _SyntheticSubscriptionCubit();
    subscriptionCubit = cubit;
    addTearDown(cubit.close);
    Future<void> render(double width) async {
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: SingleChildScrollView(
                    child: UsageSection(onUpgrade: () {}),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await render(700);
    final first = tester.getRect(
      find
          .ancestor(
            of: find.text('Writing assistant'),
            matching: find.byType(Container),
          )
          .first,
    );
    final second = tester.getRect(
      find
          .ancestor(
            of: find.text('Second reader'),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(first.top, second.top);
    expect(first.height, lessThan(180));
    expect(find.text('SYNTHETIC'), findsOneWidget);
    final request = tester.getRect(
      find.widgetWithText(OutlinedButton, t.points_request_code),
    );
    expect(request.width, lessThan(350));
    await render(350);
    expect(
      tester.getTopLeft(find.text('Second reader')).dy,
      greaterThan(tester.getTopLeft(find.text('Writing assistant')).dy),
    );
    expect(tester.takeException(), isNull);
  });
}
