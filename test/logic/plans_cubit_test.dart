import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/plans_cubit/plans_cubit.dart';
import 'package:yaki_pro/models/yakipro_plans_model.dart';

const _price = YakiProPrice(name: 'Monthly', amount: 5, interval: 'month');

void main() {
  setUpAll(() {
    dotenv.testLoad(
      fileInput: 'YAKIPRO_GATEWAY_PUBKEY=gateway\nYAKIPRO_GATEWAY_URL=https://gw/',
    );
  });

  PlansCubit build({
    dynamic Function(String method)? post,
    Future<bool> Function(String method)? status,
    Future<bool> Function()? remove,
    Future<bool> Function()? publish,
  }) {
    final cubit = PlansCubit(
      postProducts:
          ({required pricings, required currency, required method}) async =>
              post == null ? pricings : post(method),
      changeProductStatus: ({required method}) async =>
          status == null ? true : await status(method),
      removeProductRequest: ({required priceId, required method}) async =>
          remove == null ? true : await remove(),
      publishPlans: (_) async => publish == null ? true : await publish(),
    );
    cubit.emit(
      cubit.state.copyWith(plans: const YakiProPlans(fiatCurrency: 'usd')),
    );
    return cubit;
  }

  Future<bool> save(PlansCubit cubit, {bool enableFiat = false}) => cubit.save(
    fiat: [_price],
    crypto: [_price],
    ln: const [],
    enableFiat: enableFiat,
    enableCrypto: false,
    enableLn: false,
  );

  Future<bool> remove(PlansCubit cubit, {String method = 'fiat'}) =>
      cubit.removeProduct(
        priceId: 'price_1',
        method: method,
        currentFiat: const [_price],
        currentCrypto: const [],
        currentLn: const [],
        enableFiat: true,
        enableCrypto: false,
        enableLn: false,
      );

  group('save', () {
    test('fails cleanly when the backend returns no products', () async {
      var published = false;
      final cubit = build(
        post: (method) => method == 'crypto' ? null : [_price.toJson()],
        publish: () async => published = true,
      );

      expect(await save(cubit), isFalse);
      expect(published, isFalse, reason: 'unsaved tiers must not be published');
      expect(cubit.state.status, PlansStatus.loaded);
      expect(cubit.state.errorMessage, 'Failed to save pricing plans');
    });

    test('fails when a plan status change is rejected', () async {
      var published = false;
      final cubit = build(
        status: (_) async => false,
        publish: () async => published = true,
      );

      expect(await save(cubit, enableFiat: true), isFalse);
      expect(published, isFalse);
      expect(cubit.state.errorMessage, 'Failed to update fiat plan status');
    });
  });

  group('removeProduct', () {
    test('reports failure when the backend delete fails', () async {
      var published = false;
      final cubit = build(
        remove: () async => false,
        publish: () async => published = true,
      );

      expect(await remove(cubit), isFalse);
      expect(published, isFalse, reason: 'the relay event must not drop a tier the backend still has');
      expect(cubit.state.status, PlansStatus.loaded);
      expect(cubit.state.errorMessage, 'Failed to remove plan');
    });

    test('reports failure when the relay publish fails', () async {
      final cubit = build(publish: () async => false);

      expect(await remove(cubit, method: 'lightning'), isFalse);
      expect(cubit.state.errorMessage, 'Failed to publish plans');
    });
  });
}
