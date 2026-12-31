import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../../utils/utils.dart';

/// The store's own price per product id. A product the store does not know, or
/// a store that does not answer, leaves its id out.
Future<Map<String, String>> loadStorePrices(Iterable<String> productIds) async {
  final ids = productIds.where((id) => id.isNotEmpty).toSet();
  if (ids.isEmpty) return const {};
  try {
    final response = await InAppPurchase.instance
        .queryProductDetails(ids)
        .timeout(const Duration(seconds: 20));
    final prices = <String, String>{};
    for (final product in response.productDetails) {
      // Play lists one entry per offer, and checkout buys the first.
      prices.putIfAbsent(product.id, () => storePriceOf(product));
    }
    return prices..removeWhere((_, price) => price.isEmpty);
  } catch (e) {
    lg.i('[IAP] store prices not read: ${e.runtimeType}');
    return const {};
  }
}

/// The monthly price. On Play, `price` is the first phase of an offer, which
/// can be a free trial or a discount; the last phase is the lasting price.
String storePriceOf(ProductDetails product) {
  if (product is GooglePlayProductDetails) {
    final index = product.subscriptionIndex;
    final offers = product.productDetails.subscriptionOfferDetails;
    if (index != null && offers != null && index < offers.length) {
      final phases = offers[index].pricingPhases;
      if (phases.isNotEmpty) return phases.last.formattedPrice;
    }
  }
  return product.price;
}
