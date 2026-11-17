import 'dart:async';

import 'package:nostr_core_enhanced/models/user_drafts.dart';
import 'package:flutter/foundation.dart';

/// Keeps pending writes bound to their original account and rejects stale loads.
class AccountDraftCoordinator {
  AccountDraftCoordinator({
    required this.load,
    required this.save,
    this.delay = const Duration(milliseconds: 500),
  });

  final Future<UserDrafts?> Function(String) load;
  final Future<void> Function(UserDrafts) save;
  final Duration delay;
  int _generation = 0;
  String? _account;
  Timer? _timer;
  UserDrafts? _pending;
  Future<void> _tail = Future.value();
  final Map<String, Future<void>> _accountTails = {};
  final Map<String, UserDrafts> _failed = {};
  bool get hasFailedSaves => _failed.isNotEmpty;
  final ValueNotifier<int> failureRevision = ValueNotifier(0);
  bool failedFor(String? account) =>
      account != null && _failed.containsKey(account);

  int get generation => _generation;
  String? get account => _account;
  bool owns(int generation, String? account) =>
      account != null && account == _account && generation == _generation;

  Future<UserDrafts?> select(String? account) async {
    if (account == _account && account != null) return null;
    _flushPending();
    _account = account;
    final generation = ++_generation;
    if (account == null) return null;
    await (_accountTails[account] ?? Future<void>.value());
    if (!owns(generation, account)) return null;
    final failed = _failed[account];
    if (failed != null) return _copy(failed);
    UserDrafts? result;
    try {
      result = await load(account);
    } catch (_) {
      if (owns(generation, account)) {
        _account = null;
        _generation++;
      }
      rethrow;
    }
    if (!owns(generation, account)) return null;
    if (result != null && result.pubkey != account) {
      throw StateError('Draft owner mismatch');
    }
    return result ??
        UserDrafts(
          pubkey: account,
          replies: {},
          noteDraft: '',
          articleDraft: '',
          smartWidgetsDraft: {},
        );
  }

  void schedule(UserDrafts drafts) {
    if (drafts.pubkey != _account) throw StateError('Draft owner changed');
    _pending = _copy(drafts);
    _timer?.cancel();
    _timer = Timer(delay, _flushPending);
  }

  void _flushPending() {
    _timer?.cancel();
    _timer = null;
    final snapshot = _pending;
    _pending = null;
    if (snapshot == null) return;
    _tail = _tail.then((_) async {
      try {
        await save(snapshot);
        if (_failed.remove(snapshot.pubkey) != null) failureRevision.value++;
      } catch (error) {
        _failed[snapshot.pubkey] = snapshot;
        failureRevision.value++;
      }
    });
    _accountTails[snapshot.pubkey] = _tail;
  }

  /// Retry only the selected account with its latest in-memory snapshot.
  Future<void> retry(UserDrafts drafts) async {
    schedule(drafts);
    _flushPending();
    await _accountTails[drafts.pubkey];
    if (_failed.containsKey(drafts.pubkey)) {
      throw StateError('Draft save failed');
    }
  }

  Future<void> flush() async {
    _flushPending();
    await _tail;
    if (_failed.isNotEmpty) throw StateError('Draft save failed');
  }

  static UserDrafts _copy(UserDrafts draft) => UserDrafts(
    pubkey: draft.pubkey,
    replies: Map.of(draft.replies),
    noteDraft: draft.noteDraft,
    articleDraft: draft.articleDraft,
    smartWidgetsDraft: Map.of(draft.smartWidgetsDraft),
  );
}
