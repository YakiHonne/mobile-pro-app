typedef PricingPlan = ({
  String id,
  String plan,
  String priceId,
  String iapProductId,
  String name,
  String price,
  int satsRaw,
  String sats,
  String period,
  String desc,
  bool highlighted,
  List<({String text, bool dim})> features,
});

const kPricingPeriod = '/ month';

/// [price] replaces the server's dollar price; empty means it is not known.
PricingPlan withPrice(PricingPlan plan, String price, {String? period}) => (
  id: plan.id,
  plan: plan.plan,
  priceId: plan.priceId,
  iapProductId: plan.iapProductId,
  name: plan.name,
  price: price,
  satsRaw: plan.satsRaw,
  sats: plan.sats,
  period: period ?? plan.period,
  desc: plan.desc,
  highlighted: plan.highlighted,
  features: plan.features,
);

String formatSatsPrice(int sats) {
  final s = sats.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) {
      buf.write(',');
    }
    buf.write(s[i]);
  }
  return buf.toString();
}
