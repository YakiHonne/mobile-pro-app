import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/subscribers_cubit/subscribers_cubit.dart';
import 'package:yaki_pro/views/subscribers/widgets/payments_tab.dart';

class _StubCubit extends Cubit<SubscribersState> implements SubscribersCubit {
  _StubCubit(super.initialState);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('payment card does not overflow in a narrow tablet column', (
    tester,
  ) async {
    const payment = PaymentEntry(
      amount: 10000,
      currency: 'myr',
      interval: '3-months',
      status: 'paid',
      paymentMethod: 'visa ****4242',
      subscribedAt: 1786949026,
      provider: 'stripe',
      subscriberPubkey:
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      subscriberName: 'A Very Long Display Name Indeed',
      subscriberHandle: 'a-very-long-handle-indeed',
    );

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                height: 400,
                child: BlocProvider<SubscribersCubit>.value(
                  value: _StubCubit(
                    const SubscribersState(payments: [payment]),
                  ),
                  child: const PaymentsTab(),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
