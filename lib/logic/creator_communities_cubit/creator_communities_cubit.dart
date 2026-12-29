import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../models/creator_community.dart';
import '../../models/creator_community_data.dart';
import '../../models/creator_plans.dart';
import '../../repositories/creator_communities_api.dart';
import '../../repositories/creator_communities_repository.dart';
import '../../repositories/creator_plans_repository.dart';
import '../../utils/utils.dart';
import '../community_sync_cubit/community_sync_cubit.dart';
import '../create_community_cubit/create_community_cubit.dart';
import '../manage_community_cubit/manage_community_cubit.dart';

part 'creator_communities_state.dart';

class CreatorCommunitiesCubit extends Cubit<CreatorCommunitiesState> {
  CreatorCommunitiesCubit({
    CreatorCommunitiesRepository? repository,
    CreatorCommunitiesApi? api,
    CreatorPlansRepository plans = const CreatorPlansRepository(),
    Future<GroupsList?> Function(String pubkey)? loadGroupsList,
    List<String> Function()? userRelays,
    this.premiumRelay = yakiProPremiumDefaultRelay,
    this.otherRelays = const [CreateCommunityCubit.pyramidRelay],
  }) : _repository = repository ?? CreatorCommunitiesRepository(),
       _api = api ?? CreatorCommunitiesApi(),
       _plansRepository = plans,
       _userRelays = userRelays ?? (() => currentUserRelayList.urls.toList()),
       super(
         CreatorCommunitiesState(
           isBannerHidden: _hiddenBanners.contains(_currentPubkey),
           wasSyncShown: _shownSyncs.contains(_currentPubkey),
         ),
       ) {
    _loadGroupsList = loadGroupsList ?? _repository.loadGroupsList;
  }

  /// "Later" lasts until the app is opened again.
  static final Set<String?> _hiddenBanners = {};
  static final Set<String?> _shownSyncs = {};

  /// Logging in again can wait for a signer that never answers.
  static const _apiTimeout = Duration(seconds: 45);

  static String? get _currentPubkey => currentSigner?.getPublicKey();

  final CreatorCommunitiesRepository _repository;
  final CreatorCommunitiesApi _api;
  final CreatorPlansRepository _plansRepository;
  final List<String> Function() _userRelays;

  /// Together the relays that work with subscriptions.
  final String premiumRelay;
  final List<String> otherRelays;
  late final Future<GroupsList?> Function(String pubkey) _loadGroupsList;

  final Map<String, List<CreatorCommunity>> _byRelay = {};
  final Map<GroupId, CreatorCommunity> _extraDetails = {};
  final Set<String> _unreachable = {};
  OwnPlans _plans = const OwnPlans.notLoaded();
  CreatorCommunitiesData? _data;
  int _generation = 0;
  int _numbersRequest = 0;
  Set<String> _required = const {};

  /// An answer that was on its way must not bring these back.
  final Set<GroupId> _deleted = {};

  /// Made here, until the relay lists them.
  final Map<GroupId, CreatorCommunity> _created = {};

  /// By account and community. Outlives this cubit, which ends with the home
  /// screen, but not the app.
  static final Map<(String?, GroupId), CommunitySyncMemory> _syncMemories = {};

  bool _wasLoaded = false;

  /// For the Plans tab: only what is in the subscription, without anything the
  /// user's signer would have to approve.
  Future<void> loadIncluded() async {
    final pubkey = _currentPubkey;
    if (pubkey == null || isClosed) return;
    final generation = ++_generation;
    bool isCurrent() =>
        !isClosed && generation == _generation && _currentPubkey == pubkey;
    final plans = await _loadPlans(pubkey);
    if (!isCurrent()) return;
    _usePlans(plans, pubkey);
    _emit(const {});
    await _loadMissingDetails(isCurrent);
    if (isCurrent()) _emit(const {}, isLoading: false);
  }

  /// When the app is opened: whether someone has to be added or removed,
  /// without anything the user's signer would have to approve while the session
  /// still counts.
  Future<void> checkPeople() async {
    final data = await _loadNumbers();
    final hasPeople = data?.communities.values.any(
      (community) => community.isAutoSync && community.hasPeopleToSync,
    );
    if ((hasPeople ?? false) && !_wasLoaded) await loadForPlans();
  }

  /// Null when our API did not answer.
  Future<CreatorCommunitiesData?> _loadNumbers() async {
    final pubkey = _currentPubkey;
    if (pubkey == null || isClosed) return null;
    final request = ++_numbersRequest;
    final data = await _api.load().timeout(_apiTimeout, onTimeout: () => null);
    if (isClosed || _currentPubkey != pubkey) return null;
    if (request == _numbersRequest) {
      _data = data;
      _emit(_required);
    }
    return data;
  }

  /// Signers outside the app show a question for every signature.
  Future<void> loadForPlans() =>
      _wasLoaded || currentSigner is Bip340EventSigner
      ? load()
      : loadIncluded();

  /// After a sync that opened by itself, a signer outside the app must not be
  /// asked about every other relay.
  Future<void> _reload() async {
    if (_wasLoaded || currentSigner is Bip340EventSigner) return load();
    await Future.wait([_loadNumbers(), loadIncluded()]);
  }

  Future<void> loadOnce() async {
    if (!_wasLoaded) await load();
  }

  Future<void> load() async {
    final pubkey = _currentPubkey;
    if (pubkey == null || isClosed) return;
    _wasLoaded = true;
    final generation = ++_generation;
    bool isCurrent() =>
        !isClosed && generation == _generation && _currentPubkey == pubkey;

    emit(state.copyWith(isLoading: true));
    final createdBefore = _created.keys.toSet();
    final asked = <String, Future<void>>{};
    final required = _required = <String>{};

    Future<void> ask(String relay) => asked.putIfAbsent(relay, () async {
      final result = await _repository.managedBy(pubkey, relay);
      if (!isCurrent()) return;
      if (result.isReachable) {
        _unreachable.remove(relay);
        _byRelay[relay] = result.communities;
        _created.removeWhere(
          (id, _) => id.relay == relay && createdBefore.contains(id),
        );
      } else {
        _unreachable.add(relay);
        if (result.communities.isNotEmpty) {
          _byRelay[relay] = result.communities;
        }
      }
      _emit(required);
    });

    Future<void> askAll(Iterable<String> relays) {
      final all = relays.map(GroupId.normalizeRelay).toSet();
      required.addAll(all);
      all.forEach(_repository.allowSignIn);
      return Future.wait(all.map(ask));
    }

    Future<void> askPlans() async {
      final plans = await _loadPlans(pubkey);
      if (!isCurrent()) return;
      _usePlans(plans, pubkey);
      _emit(required);
      await askAll(_included.map((g) => g.relay));
    }

    Future<void> askList() async {
      final list = await _loadGroupsList(pubkey);
      if (!isCurrent() || list == null) return;
      await askAll({...list.groupRelays, ...list.relays});
    }

    Future<void> askApi() async {
      final data = await _loadNumbers();
      if (!isCurrent()) return;
      await askAll(data?.communities.keys.map((g) => g.relay) ?? const []);
    }

    Future<void> askUserRelays() => Future.wait(
      _userRelays().map(GroupId.normalizeRelay).toSet().map((relay) async {
        if (await _repository.supportsGroups(relay) && isCurrent()) {
          await ask(relay);
        }
      }),
    );

    await Future.wait(
      [
        askAll([premiumRelay]),
        askPlans(),
        askList(),
        askApi(),
      ].map((step) => step.catchError(_logError)),
    );
    if (!isCurrent()) return;
    // Last: a relay is asked once, and only these are asked without signing in.
    await askUserRelays().catchError(_logError);
    if (!isCurrent()) return;

    _byRelay.removeWhere((relay, _) => !asked.containsKey(relay));
    await _loadMissingDetails(isCurrent);
    if (!isCurrent()) return;
    _emit(required, isLoading: false);
  }

  /// Sends plans that were signed when a community was deleted but did not
  /// reach the relays, unless the user saved newer ones since.
  Future<OwnPlans> _loadPlans(String pubkey) async {
    final loaded = await _plansRepository.load(pubkey);
    if (!loaded.isKnown || currentSigner?.getPublicKey() != pubkey) {
      return loaded;
    }
    final saved = localDatabaseRepository.getPendingPlans(pubkey);
    if (saved == null) return loaded;
    final pending = _plansRepository.pendingOf(pubkey);
    if (pending != null && loaded.plans?.event.id == pending.id) {
      try {
        if (!await _plansRepository.publish(pending)) return loaded;
      } catch (e) {
        _logError(e);
        return loaded;
      }
    }
    // Another deletion can have saved its own in the meantime.
    if (localDatabaseRepository.getPendingPlans(pubkey) == saved) {
      await localDatabaseRepository.setPendingPlans(pubkey, null);
    }
    return loaded;
  }

  /// A slow answer must not bring back plans that were replaced since.
  void _usePlans(OwnPlans plans, String pubkey) {
    final current = _plans.plans?.event;
    if (current != null && current.pubkey == pubkey) {
      final next = plans.plans?.event;
      if (next == null || next.createdAt < current.createdAt) return;
    }
    if (plans.isKnown || !_plans.isKnown) _plans = plans;
  }

  static void _logError(Object e) =>
      lg.i('CreatorCommunitiesCubit.load: ${e.runtimeType}');

  Set<GroupId> get _included => _plans.plans?.communities ?? const {};

  /// The subscription can list a community the user is no longer admin of.
  Future<void> _loadMissingDetails(bool Function() isCurrent) async {
    final known = {
      for (final list in _byRelay.values)
        for (final community in list) community.groupId,
      ..._created.keys,
    };
    final byRelay = <String, List<String>>{};
    for (final groupId in _included) {
      if (!known.contains(groupId) && !_unreachable.contains(groupId.relay)) {
        byRelay.putIfAbsent(groupId.relay, () => []).add(groupId.id);
      }
    }
    try {
      await Future.wait(
        byRelay.entries.map((entry) async {
          final result = await _repository.detailsOf(entry.key, entry.value);
          if (!isCurrent()) return;
          for (final community in result.communities) {
            _extraDetails[community.groupId] = community;
          }
        }),
      );
    } catch (e) {
      _logError(e);
    }
  }

  ManageCommunityCubit manage(CreatorCommunity community) {
    final groupId = community.groupId;
    return ManageCommunityCubit(
      community: community,
      repository: _repository,
      plans: _plansRepository,
      isForSubscribers: () =>
          state.communities
              .where((c) => c.groupId == groupId)
              .firstOrNull
              ?.isForSubscribers ??
          community.isForSubscribers,
      knownPlans: () => _plans.isKnown ? _plans : null,
      onChanged: _update,
      onDeleted: _remove,
      onPlansPublished: _replacePlans,
    );
  }

  CreateCommunityCubit create() => CreateCommunityCubit(
    repository: _repository,
    plans: _plansRepository,
    api: _api,
    premiumRelay: premiumRelay,
    otherRelays: otherRelays,
    knownPlans: () => _plans.isKnown ? _plans : null,
    onPlansPublished: _replacePlans,
    onCreated: _add,
    onLeftUnfinished: () => unawaited(load()),
  );

  CommunitySyncCubit sync(CreatorCommunity community, CommunityTask task) {
    final groupId = community.groupId;
    return CommunitySyncCubit(
      groupId: groupId,
      task: task,
      repository: _repository,
      plans: _plansRepository,
      api: _api,
      memory: _syncMemories.putIfAbsent((
        _currentPubkey,
        groupId,
      ), CommunitySyncMemory.new),
      loadNumbers: () async {
        final data = await _loadNumbers();
        if (data == null) return null;
        final staff = state.communities
            .where((c) => c.groupId == groupId)
            .firstOrNull
            ?.staff;
        return data.communities[groupId]?.withoutEnded(staff ?? const {}) ??
            CreatorCommunityData.unregistered(groupId);
      },
      knownPlans: () => _plans.isKnown ? _plans : null,
      onPlans: _replacePlans,
      onInfo: (info) => _update(groupId, info: info),
      onChanged: () => unawaited(_reload()),
    );
  }

  bool worksWithSubscriptions(GroupId groupId) => [
    premiumRelay,
    ...otherRelays,
  ].map(GroupId.normalizeRelay).contains(groupId.relay);

  /// False when our API did not save it.
  Future<bool> saveSettings(
    GroupId groupId, {
    bool? isAutoSync,
    int? graceDays,
  }) async {
    final pubkey = _currentPubkey;
    final before = _data?.communities[groupId];
    if (before == null || isClosed || state.isSavingSettings) return false;
    void show(CreatorCommunityData data, {required bool isSaving}) {
      // An answer that is on its way still has the old settings.
      _numbersRequest++;
      _data = _data?.withCommunity(data);
      emit(state.copyWith(isSavingSettings: isSaving));
      _emit(_required);
    }

    show(
      before.withSettings(isAutoSync: isAutoSync, graceDays: graceDays),
      isSaving: true,
    );
    final result = await _api
        .saveSettings(groupId, isAutoSync: isAutoSync, graceDays: graceDays)
        .timeout(
          _apiTimeout,
          onTimeout: () => const CommunityApiResult.failed(),
        );
    if (isClosed || _currentPubkey != pubkey) return result.isDone;
    show(
      result.isDone
          ? before.withSettings(isAutoSync: isAutoSync, graceDays: graceDays)
          : before,
      isSaving: false,
    );
    // The days change who has to be removed now.
    unawaited(_loadNumbers());
    return result.isDone;
  }

  void _add(CreatorCommunity community) {
    if (isClosed) return;
    _created[community.groupId] = community;
    _emit(_required);
    // Its numbers come from our API.
    if (community.isForSubscribers) unawaited(load());
  }

  void _update(
    GroupId groupId, {
    GroupInfo? info,
    int? membersCount,
    Set<String>? staff,
  }) {
    if (isClosed) return;
    CreatorCommunity updated(CreatorCommunity community) =>
        community.groupId == groupId
        ? community.withDetails(
            info: info,
            membersCount: membersCount,
            staff: staff,
          )
        : community;
    for (final relay in _byRelay.keys.toList()) {
      _byRelay[relay] = _byRelay[relay]!.map(updated).toList();
    }
    _extraDetails.updateAll((_, community) => updated(community));
    _created.updateAll((_, community) => updated(community));
    _emit(_required);
  }

  void _remove(GroupId groupId) {
    if (isClosed) return;
    _deleted.add(groupId);
    emit(state.copyWith(deleted: {..._deleted}));
    _emit(_required);
  }

  void _replacePlans(CreatorPlans plans) {
    if (isClosed) return;
    _plans = OwnPlans.loaded(plans);
    _emit(_required);
  }

  void hideBanner() {
    _hiddenBanners.add(_currentPubkey);
    emit(state.copyWith(isBannerHidden: true));
  }

  /// Also when it was opened by hand.
  void setSyncShown() {
    _shownSyncs.add(_currentPubkey);
    if (!isClosed) emit(state.copyWith(wasSyncShown: true));
  }

  CreatorCommunity _withStatus(CreatorCommunity community) {
    final groupId = community.groupId;
    final data = _data?.communities[groupId];
    return community.withStatus(
      data:
          data?.withoutEnded(community.staff ?? const {}) ??
          (_data != null && _plans.isKnown && _included.contains(groupId)
              ? CreatorCommunityData.unregistered(groupId)
              : null),
      isForSubscribers: _plans.isKnown
          ? _included.contains(groupId)
          : data != null || community.info?.type == CommunityType.subscribers,
    );
  }

  void _emit(Set<String> required, {bool? isLoading}) {
    final all = {
      for (final list in [_created.values, ..._byRelay.values])
        for (final community in list)
          if (!_deleted.contains(community.groupId))
            community.groupId: community,
    };
    emit(
      state.copyWith(
        isLoading: isLoading,
        communities: all.values.map(_withStatus).toList()
          ..sort(CreatorCommunity.compare),
        included: [
          for (final groupId in _included)
            _withStatus(
              all[groupId] ??
                  _extraDetails[groupId] ??
                  CreatorCommunity(groupId: groupId),
            ),
        ]..sort(CreatorCommunity.compare),
        arePlansKnown: _plans.isKnown,
        hasPrices: !_plans.isKnown || (_plans.plans?.hasAnyPrice ?? false),
        activeSubscribers: () => _data?.activeSubscribers.length,
        unreachable: [
          for (final relay in _unreachable)
            if (required.contains(relay)) GroupId('', relay).host,
        ]..sort(),
      ),
    );
  }

  @override
  Future<void> close() async {
    _generation++;
    await _repository.dispose();
    return super.close();
  }
}
