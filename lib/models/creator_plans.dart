import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import 'yakipro_plans_model.dart';

class CreatorPlans extends Equatable {
  const CreatorPlans(this.event);

  final Event event;

  static const _gatewayTags = {'d', 'u', 'gateway'};
  static const _methodTags = {'method', 'price', 'currency', 'discount'};
  static const _methodOrder = ['fiat', 'stable_coin', 'lightning'];

  static CreatorPlans? newestOf(
    Iterable<Event> events, {
    required String creator,
    required String gateway,
  }) {
    Event? newest;
    for (final event in events) {
      if (event.kind != EventKind.CREATOR_PLANS ||
          event.pubkey != creator ||
          event.dTag != gateway) {
        continue;
      }
      if (newest == null ||
          event.createdAt > newest.createdAt ||
          (event.createdAt == newest.createdAt &&
              event.id.compareTo(newest.id) < 0)) {
        newest = event;
      }
    }
    return newest == null ? null : CreatorPlans(newest);
  }

  bool hasPrices(String method) =>
      event.tags.any((t) => t.length > 1 && t[0] == 'price' && t[1] == method);

  Set<String> priceIds(String method) => {
    for (final t in event.tags)
      if (t.length > 2 && t[0] == 'price' && t[1] == method) t[2],
  };

  bool get hasAnyPrice =>
      event.tags.any((t) => t.length > 1 && t[0] == 'price');

  /// Communities that are part of the subscription.
  Set<GroupId> get communities => {
    for (final t in event.tags)
      if (t.length > 2 &&
          t[0] == 'group' &&
          t[1].trim().isNotEmpty &&
          t[2].trim().isNotEmpty)
        GroupId(t[1], t[2]),
  };

  List<YakiProPrice> get lightningPrices {
    final discounts = {
      for (final t in event.tags)
        if (t.length >= 4 && t[0] == 'discount' && t[1] == 'lightning')
          t[2]: double.tryParse(t[3]) ?? 0,
    };
    return [
      for (final t in event.tags)
        if (t.length >= 6 && t[0] == 'price' && t[1] == 'lightning')
          YakiProPrice(
            id: t[2],
            name: t[3],
            amount: double.tryParse(t[4]) ?? 0,
            interval: t[5],
            currency: 'SATS',
            discount: discounts[t[2]] ?? 0,
          ),
    ];
  }

  /// Pricing of these methods is replaced, everything else is kept as it is.
  static List<List<String>> tagsWithPricing(
    CreatorPlans? current,
    List<List<String>> pricing, {
    required Set<String> replacing,
  }) => [
    for (final tag in pricing)
      if (!_methodTags.contains(tag.first)) tag,
    for (final method in _methodOrder) ...[
      if (replacing.contains(method))
        ...pricing.where((t) => _isPricingOf(t, method))
      else
        ...?current?.pricingOf(method),
    ],
    if (current != null)
      for (final tag in current.event.tags)
        if (tag.isNotEmpty &&
            !_gatewayTags.contains(tag.first) &&
            !_methodOrder.any((method) => _isPricingOf(tag, method)))
          [...tag],
  ];

  List<List<String>> pricingOf(String method) => [
    for (final tag in event.tags)
      if (_isPricingOf(tag, method)) [...tag],
  ];

  static bool _isPricingOf(List<String> tag, String method) =>
      tag.length > 1 && _methodTags.contains(tag[0]) && tag[1] == method;

  /// Every other tag is kept, also the ones this app does not know.
  List<List<String>> tagsWithoutCommunity(GroupId groupId) => [
    for (final tag in event.tags)
      if (tag.length < 3 ||
          tag[0] != 'group' ||
          GroupId(tag[1], tag[2]) != groupId)
        [...tag],
  ];

  List<List<String>> tagsWithCommunity(GroupId groupId) => [
    ...tagsWithoutCommunity(groupId),
    ['group', groupId.id, groupId.relay],
  ];

  /// Later than the event it replaces: relays keep the older one otherwise.
  static Event replacing(
    CreatorPlans? current, {
    required String creator,
    required List<List<String>> tags,
    required int now,
  }) => Event.withoutSignature(
    kind: EventKind.CREATOR_PLANS,
    pubkey: creator,
    content: current?.event.content ?? '',
    tags: tags,
    createdAt: current == null
        ? now
        : math.max(now, current.event.createdAt + 1),
  );

  @override
  List<Object?> get props => [event.id];
}
