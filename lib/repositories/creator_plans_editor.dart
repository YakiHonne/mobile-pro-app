import 'dart:convert';

import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../models/creator_plans.dart';
import '../utils/timed_signer.dart';
import '../utils/utils.dart';
import 'creator_plans_repository.dart';

enum PlansEditResult {
  done,

  /// Nothing was signed, because the current plans are not known.
  notLoaded,
  notSigned,

  /// Signed and saved, so trying again needs no new signature.
  notPublished,
}

/// Changes the creator's plans on top of what is published now.
class CreatorPlansEditor {
  const CreatorPlansEditor({
    required this.plans,
    required this.account,
    required this.isActive,
    required this.knownPlans,
    required this.savePending,
    required this.retryDelay,
    this.signTimeout = TimedSigner.signTimeout,
  });

  static const _attempts = 3;

  final CreatorPlansRepository plans;
  final String account;
  final bool Function() isActive;

  /// The plans this app already has, null while they could not be loaded.
  final OwnPlans? Function() knownPlans;

  /// Lets the list finish the job when this page or the app is closed.
  final Future<void> Function(String pubkey, String? event) savePending;
  final Duration retryDelay;

  /// A signer outside the app may never answer.
  final Duration signTimeout;

  /// Relays can still have older plans than this app.
  Future<OwnPlans> current() async {
    final loaded = await plans.load(account);
    final known = knownPlans()?.plans;
    if (!loaded.isKnown || known == null) return loaded;
    final current = loaded.plans;
    return current == null || current.event.createdAt < known.event.createdAt
        ? const OwnPlans.notLoaded()
        : loaded;
  }

  bool isPending(CreatorPlans current) =>
      plans.pendingOf(account)?.id == current.event.id;

  Future<PlansEditResult> setCommunity(
    GroupId groupId, {
    required bool isIncluded,
    required void Function() onSigned,
    required void Function(CreatorPlans plans) onPublished,
  }) async {
    final own = await current();
    if (!isActive()) return PlansEditResult.notSigned;
    final loaded = own.plans;
    if (loaded == null) {
      return own.isKnown && !isIncluded
          ? PlansEditResult.done
          : PlansEditResult.notLoaded;
    }

    return _commit(
      loaded,
      loaded.communities.contains(groupId) == isIncluded
          ? null
          : isIncluded
          ? loaded.tagsWithCommunity(groupId)
          : loaded.tagsWithoutCommunity(groupId),
      onSigned: (_) => onSigned(),
      onPublished: onPublished,
    );
  }

  /// [loaded] comes from [current], null when there are no plans yet.
  Future<PlansEditResult> setPricing(
    CreatorPlans? loaded,
    List<List<String>> pricing, {
    required Set<String> replacing,
    required void Function(CreatorPlans plans) onSigned,
  }) {
    final tags = CreatorPlans.tagsWithPricing(
      loaded,
      pricing,
      replacing: replacing,
    );
    final isSame =
        loaded != null && jsonEncode(tags) == jsonEncode(loaded.event.tags);
    return _commit(
      loaded,
      isSame ? null : tags,
      onSigned: onSigned,
      onPublished: (_) {},
    );
  }

  /// Signs only when there are [tags] to change.
  Future<PlansEditResult> _commit(
    CreatorPlans? loaded,
    List<List<String>>? tags, {
    required void Function(CreatorPlans plans) onSigned,
    required void Function(CreatorPlans plans) onPublished,
  }) async {
    final Event event;
    var isPublished = false;
    if (tags == null) {
      event = loaded!.event;
      isPublished = !isPending(loaded);
    } else {
      final changed = await _sign(loaded, tags);
      if (changed == null) return PlansEditResult.notSigned;
      event = changed;
      await savePending(account, jsonEncode(event.toJson()));
    }
    onSigned(CreatorPlans(event));
    if (!isPublished) {
      if (!await _publish(event)) return PlansEditResult.notPublished;
      await savePending(account, null);
    }
    onPublished(CreatorPlans(event));
    return PlansEditResult.done;
  }

  Future<Event?> _sign(CreatorPlans? current, List<List<String>> tags) async {
    try {
      final event = CreatorPlans.replacing(
        current,
        creator: account,
        tags: tags,
        now: currentUnixTimestampSeconds(),
      );
      await currentSigner!.sign(event).timeout(signTimeout);
      return event.sig.isEmpty || !isActive() ? null : event;
    } catch (e) {
      lg.i('CreatorPlansEditor.sign: ${e.runtimeType}');
      return null;
    }
  }

  Future<bool> _publish(Event event) async {
    for (var attempt = 1; attempt <= _attempts; attempt++) {
      if (attempt > 1) await Future<void>.delayed(retryDelay);
      if (!isActive()) return false;
      try {
        if (await plans.publish(event)) return true;
      } catch (e) {
        lg.i('CreatorPlansEditor.publish: ${e.runtimeType}');
      }
    }
    return false;
  }
}
