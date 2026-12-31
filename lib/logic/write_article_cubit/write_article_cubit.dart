import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../common/functions/diverse_functions.dart';
import '../../common/nostr_features/event_queries.dart';
import '../../common/nostr_features/zap_goals.dart';
import '../../models/article_model.dart';
import '../../utils/desktop_platform.dart';
import '../../repositories/nostr_functions_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';

part 'write_article_state.dart';

class WriteArticleCubit extends Cubit<WriteArticleState> {
  WriteArticleCubit({
    this.article,
    this.sendEvent,
    this.deleteDraftEvent,
    @visibleForTesting bool? isDesktop,
  }) : _isDesktop = isDesktop ?? isDesktopPlatform,
       super(
         WriteArticleState(
           title: article?.title ?? '',
           content: article?.content ?? '',
           imageLink: article?.image ?? '',
           excerpt: article?.summary ?? '',
           isSensitive: article?.isSensitive ?? false,
           isPremium: article?.isPremium ?? false,
           keywords: article?.hashTags.toSet() ?? {},
           isDraft: article?.isDraft ?? false,
           imetas: const [],
         ),
       ) {
    _draftGeneration = nostrRepository.draftGeneration;
    _draftOwner = nostrRepository.userDrafts?.pubkey;
    _editorSigner = currentSigner;
    _draftRepository = nostrRepository;
    _initAutoSave();
    _publishedSub = nostrRepository.publishedDraftController.stream.listen(
      _dropPublished,
    );
  }

  final Article? article;
  @visibleForTesting
  final Future<bool> Function(Event event, List<String> relays)? sendEvent;
  @visibleForTesting
  final Future<bool> Function(String eventId)? deleteDraftEvent;
  final bool _isDesktop;
  String? _draftAtClose;
  int _publishedAt = 0;

  /// The editor holds typing it has not passed to [setContent] yet.
  bool hasUnsavedTyping = false;
  late final StreamSubscription<({String key, String draft})> _publishedSub;
  late ArticleAutoSaveModel _autoSave;
  late final int _draftGeneration;
  late final String? _draftOwner;
  late final EventSigner? _editorSigner;
  late final Object _draftRepository;
  bool get _canChangeDraft {
    if (_isDesktop) {
      return identical(nostrRepository, _draftRepository) &&
          identical(currentSigner, _editorSigner) &&
          nostrRepository.ownsDesktopDraft(_draftGeneration, _draftOwner);
    }
    final owner = _editorSigner?.getPublicKey();
    return owner != null &&
        currentSigner?.getPublicKey() == owner &&
        nostrRepository.userDrafts?.pubkey == owner;
  }

  bool get canApplyEditorResult =>
      !isClosed &&
      (!_isDesktop ||
          (_draftOwner != null &&
              _canChangeDraft &&
              currentSigner?.getPublicKey() == _draftOwner));
  bool _isPublishing = false;
  String? _publishedAutoSave;
  late final String _identifier = article?.identifier ?? randomHexString(16);
  Event? _pendingGoal;
  String? _pendingGoalRelay;
  (String, BigInt, String, int?)? _pendingGoalKey;

  @override
  Future<void> close() {
    if (!isClosed) _draftAtClose = _savedDraft;
    _publishedSub.cancel();
    return super.close();
  }

  // Unfinished changes to an existing article are kept beside the note drafts,
  // so the one draft of a new article is left alone.
  late final String? _editKey = article == null
      ? null
      : 'yaki.article.edit.v1:${article!.isDraft ? EventKind.LONG_FORM_DRAFT : EventKind.LONG_FORM}:${article!.identifier}';

  String? get _savedDraft {
    final drafts = nostrRepository.userDrafts;
    return _editKey == null ? drafts?.articleDraft : drafts?.replies[_editKey];
  }

  void _writeDraft(String draft) {
    final key = _editKey;
    if (key == null) {
      nostrRepository.saveArticleDraft(article: draft);
    } else if (draft.isNotEmpty) {
      nostrRepository.saveNoteReply(
        note: jsonEncode({
          // At least as new as the version it changes, also with a slow clock.
          'savedAt': [
            currentUnixTimestampSeconds(),
            article!.createdAt.toSecondsSinceEpoch(),
            _publishedAt,
          ].reduce(max),
          'article': draft,
        }),
        replyId: key,
      );
    } else if (_savedDraft != null) {
      nostrRepository.deleteNoteReplyDraft(id: key);
    }
  }

  ArticleAutoSaveModel get _original => ArticleAutoSaveModel(
    content: article?.content ?? '',
    title: article?.title ?? '',
    description: article?.summary ?? '',
    isSensitive: article?.isSensitive ?? false,
    isPremium: article?.isPremium ?? false,
    tags: article?.hashTags ?? [],
  );

  void _initAutoSave() {
    _autoSave = _original;
    final saved = _savedDraft;
    if (saved == null || saved.isEmpty) return;
    if (article == null) {
      _loadDraft(saved);
      return;
    }
    try {
      final edit = jsonDecode(saved) as Map<String, dynamic>;
      // A version saved elsewhere since then is newer than these changes.
      if (article!.createdAt.toSecondsSinceEpoch() <=
          (edit['savedAt'] as int)) {
        _loadDraft(edit['article'] as String);
      }
    } catch (_) {
      lg.w('Unreadable article changes were ignored');
    }
  }

  void _loadDraft(String json) {
    final saved = ArticleAutoSaveModel.fromJson(json);
    // An article made paid elsewhere must not turn public again by itself.
    _autoSave = saved.copyWith(
      isPremium: saved.isPremium || (article?.isPremium ?? false),
    );
    if (!isClosed) {
      emit(
        state.copyWith(
          title: _autoSave.title,
          content: _autoSave.content,
          excerpt: _autoSave.description,
          isSensitive: _autoSave.isSensitive,
          isPremium: _autoSave.isPremium,
          keywords: _autoSave.tags.toSet(),
        ),
      );
    }
  }

  void _persistAutoSave() {
    if (!_canChangeDraft) return;
    final isEmpty =
        _autoSave.title.trim().isEmpty && _autoSave.content.trim().isEmpty;
    final json = _autoSave.toJson();
    final isUnchanged = article != null && json == _original.toJson();
    final draft = isEmpty || isUnchanged ? '' : json;
    // The editor writes its text once more while closing; what was already
    // published must not come back as a draft.
    if (draft == _publishedAutoSave && (_savedDraft ?? '').isEmpty) {
      return;
    }
    _writeDraft(draft);
  }

  // ── State mutations ──────────────────────────────────────────────────────

  void setTitle(String title) {
    if (isClosed) return;
    emit(state.copyWith(title: title));
    _autoSave = _autoSave.copyWith(title: title);
    _persistAutoSave();
  }

  void setContent(String content) {
    hasUnsavedTyping = false;
    if (isClosed) return;
    emit(state.copyWith(content: content));
    _autoSave = _autoSave.copyWith(content: content);
    _persistAutoSave();
  }

  void setExcerpt(String excerpt) {
    if (isClosed) return;
    emit(state.copyWith(excerpt: excerpt));
    _autoSave = _autoSave.copyWith(description: excerpt);
    _persistAutoSave();
  }

  void setImage(String url) {
    if (!isClosed) emit(state.copyWith(imageLink: url));
  }

  void clearImage() {
    if (!isClosed) emit(state.copyWith(imageLink: ''));
  }

  void toggleSensitive() {
    if (isClosed) return;
    emit(state.copyWith(isSensitive: !state.isSensitive));
    _autoSave = _autoSave.copyWith(isSensitive: state.isSensitive);
    _persistAutoSave();
  }

  void togglePremium() {
    if (isClosed) return;
    emit(state.copyWith(isPremium: !state.isPremium));
    _autoSave = _autoSave.copyWith(isPremium: state.isPremium);
    _persistAutoSave();
  }

  void addKeyword(String keyword) {
    final kw = keyword.trim();
    if (kw.isEmpty || state.keywords.contains(kw)) return;
    final updated = {...state.keywords, kw};
    if (!isClosed) emit(state.copyWith(keywords: updated));
    _autoSave = _autoSave.copyWith(tags: updated.toList());
    _persistAutoSave();
  }

  void removeKeyword(String keyword) {
    if (!state.keywords.contains(keyword)) return;
    final updated = Set<String>.from(state.keywords)..remove(keyword);
    if (!isClosed) emit(state.copyWith(keywords: updated));
    _autoSave = _autoSave.copyWith(tags: updated.toList());
    _persistAutoSave();
  }

  void addImeta(Map<String, String> data) {
    if (!isClosed) {
      emit(state.copyWith(imetas: List.from(state.imetas)..add(data)));
    }
  }

  void deleteDraft() {
    if (!_canChangeDraft) return;
    _writeDraft('');
    nostrRepository.flushUserDraft();
    _resetToOriginal();
    BotToastUtils.showSuccess(t.article_editor_draft_deleted);
  }

  void _resetToOriginal() {
    _autoSave = _original;
    if (isClosed) return;
    emit(
      state.copyWith(
        title: _autoSave.title,
        content: _autoSave.content,
        imageLink: article?.image ?? '',
        excerpt: _autoSave.description,
        isSensitive: _autoSave.isSensitive,
        isPremium: _autoSave.isPremium,
        keywords: _autoSave.tags.toSet(),
      ),
    );
  }

  // An existing article stays: publishing it again replaces it.
  void _dropPublished(({String key, String draft}) published) {
    if (article != null ||
        _isPublishing ||
        hasUnsavedTyping ||
        !_canChangeDraft ||
        published.key != _newArticleKey ||
        published.draft != _autoSave.toJson()) {
      return;
    }
    _resetToOriginal();
  }

  static const _newArticleKey = 'article';

  // ── Publish ──────────────────────────────────────────────────────────────

  // Stays true after close: a publish already started must still be reported.
  bool _canPublishFor(EventSigner signer) =>
      currentSigner?.getPublicKey() == signer.getPublicKey() &&
      (!_isDesktop ||
          (_canChangeDraft &&
              _draftOwner != null &&
              identical(signer, _editorSigner) &&
              signer.getPublicKey() == _draftOwner));

  Future<void> publish({
    required bool isDraft,
    required EventSigner signer,
    required Function(Article?) onSuccess,
    bool removeZapGoal = false,
    ZapGoalDraft? zapGoal,
  }) async {
    if (isClosed || !_canPublishFor(signer)) return;
    if (state.title.trim().isEmpty || state.content.trim().isEmpty) {
      BotToastUtils.showError(t.article_editor_empty_error);
      return;
    }

    final isPremium = state.isPremium && !isDraft;

    List<String> relays = currentUserRelayList.writes;

    if (isPremium) {
      final infos = relayInfoCubit.state.relayInfos;
      relays = currentUserRelayList.urls
          .where((url) => infos[url]?.nips.contains('63') == true)
          .toList();

      if (relays.isEmpty) {
        BotToastUtils.showError(t.note_editor_no_premium_relays);
        return;
      }
    }

    if (_isPublishing) {
      return;
    }
    _isPublishing = true;

    final cancel = BotToastUtils.showLoading();
    var loadingClosed = false;
    void closeLoading() {
      if (!loadingClosed) {
        loadingClosed = true;
        cancel.call();
      }
    }

    try {
      final version = await articleVersionForEdit(signer, isDraft: isDraft);
      if (!_canPublishFor(signer)) {
        return;
      }

      final goalTags = [...version.tags];
      final changeGoal = !isDraft && (removeZapGoal || zapGoal != null);
      if (changeGoal) {
        goalTags.clear();
      }
      if (!isDraft && zapGoal != null) {
        final goalTag = await _publishGoal(zapGoal, signer);
        if (goalTag == null || !_canPublishFor(signer)) {
          return;
        }
        goalTags.add(goalTag);
      }

      final content = state.content;
      // Once closed, the saved draft may already belong to a reopened editor.
      final sentDraft = isClosed ? _draftAtClose : _savedDraft;
      final sentAutoSave = _autoSave.toJson();

      final tags = <List<String>>[
        getClientTag(),
        ['d', _identifier],
        ['title', state.title],
        ['image', state.imageLink],
        ['summary', state.excerpt],
        ...goalTags,
        [
          'published_at',
          article != null
              ? article!.publishedAt.toSecondsSinceEpoch().toString()
              : currentUnixTimestampSeconds().toString(),
        ],
        if (state.isSensitive) ...[
          ['content-warning', ''],
          ['L', 'content-warning'],
        ],
        ...state.keywords.map((t) => ['t', t]),
        if (isPremium) ...[
          ['-'],
          ['nip63'],
        ],
      ];

      for (final imeta in state.imetas) {
        if (imeta['url'] != null &&
            (content.contains(imeta['url']!) ||
                state.imageLink == imeta['url'])) {
          final imetaTag = <String>['imeta'];
          imeta.forEach((key, value) {
            if (value.isNotEmpty &&
                (key == 'url' ||
                    key == 'm' ||
                    key == 'x' ||
                    key == 'size' ||
                    key == 'dim' ||
                    key == 'blurhash')) {
              imetaTag.add('$key $value');
            }
          });
          tags.add(imetaTag);
        }
      }

      final now = currentUnixTimestampSeconds();
      final event = await Event.genEvent(
        content: content,
        createdAt: version.timestamp >= now ? version.timestamp + 1 : now,
        kind: isDraft ? EventKind.LONG_FORM_DRAFT : EventKind.LONG_FORM,
        signer: signer,
        tags: tags,
      );

      closeLoading();
      if (!_canPublishFor(signer)) return;

      if (event == null) {
        BotToastUtils.showError(t.article_editor_error_generating);
        return;
      }

      final publishRelays = changeGoal && !isPremium && relays.isEmpty
          ? featureWriteRelays()
          : relays;
      final isSuccessful =
          await (sendEvent?.call(event, publishRelays) ??
              NostrFunctionsRepository.sendEvent(
                event: event,
                relays: publishRelays,
                setProgress: true,
                relyOnUnsentEvents: !_isDesktop && !changeGoal,
              ));

      if (!_canPublishFor(signer)) return;
      if (isSuccessful) {
        if (changeGoal) {
          for (final tag in version.tags) {
            if (!goalTags.any((goal) => goal[1] == tag[1])) {
              unawaited(
                ZapGoals.delete(tag[1], signer, tag.skip(2))
                    .then((ok) {
                      if (!ok) {
                        BotToastUtils.showError(t.relaysNotReached);
                      }
                    })
                    .catchError((Object error) {
                      lg.w('Could not delete article zap goal: $error');
                    }),
              );
            }
          }
        }
        nostrRepository.refreshSelfArticlesController.add(true);
        // Keep edits made while the transport was in flight, including the
        // editor itself, so a success callback cannot navigate them away.
        final draftChanged = _savedDraft != sentDraft;
        _publishedAt = event.createdAt;
        final kept = _savedDraft ?? '';
        if (article != null &&
            draftChanged &&
            kept.isNotEmpty &&
            _canChangeDraft) {
          // Words typed while sending count as newer than what was sent.
          _writeDraft((jsonDecode(kept) as Map)['article'] as String);
        }
        if (_isDesktop && !isClosed && draftChanged) return;
        if (!draftChanged && _canChangeDraft) {
          _publishedAutoSave = sentAutoSave;
          _writeDraft('');
          nostrRepository.flushUserDraft();
          if (article == null) {
            nostrRepository.publishedDraftController.add((
              key: _newArticleKey,
              draft: sentAutoSave,
            ));
          }
        }
        if (!_isDesktop && !isDraft && article != null && article!.isDraft) {
          await (deleteDraftEvent?.call(article!.id) ??
              NostrFunctionsRepository.deleteEvent(eventId: article!.id));
          if (!_canPublishFor(signer)) return;
        }
        BotToastUtils.showSuccess(
          _isDesktop
              ? t.desktopRelayAccepted
              : (isDraft
                    ? t.article_editor_draft_saved
                    : t.article_editor_published),
        );
        if (!isClosed) onSuccess(!isDraft ? Article.fromEvent(event) : null);
      } else {
        BotToastUtils.showError(
          _isDesktop
              ? t.desktopSendUnconfirmed
              : changeGoal
              ? t.relaysNotReached
              : t.article_editor_error_sending,
        );
      }
    } catch (e) {
      closeLoading();
      if (_canPublishFor(signer)) {
        BotToastUtils.showError(
          _isDesktop
              ? t.desktopSendUnconfirmed
              : t.article_editor_error_sending,
        );
      }
    } finally {
      closeLoading();
      _isPublishing = false;
    }
  }

  Future<({List<List<String>> tags, int timestamp})> articleVersionForEdit(
    EventSigner signer, {
    required bool isDraft,
  }) async {
    final original = article;
    if (original == null || original.pubkey != signer.getPublicKey()) {
      return (tags: const <List<String>>[], timestamp: 0);
    }
    final timestamp = original.createdAt.toSecondsSinceEpoch();
    if (isDraft) {
      return (tags: original.goalTags, timestamp: timestamp);
    }

    final hints = {...original.relays};
    try {
      hints.addAll(
        await getEventSeenOnRelays(id: original.id, isReplaceable: false),
      );
    } catch (error) {
      lg.w('Could not load article relay hints: $error');
    }
    try {
      final result = await loadLatestEvent(
        kind: EventKind.LONG_FORM,
        pubkey: original.pubkey,
        identifier: original.identifier,
        relays: featureRelays(hints),
      );
      final remote = result.event;
      if (remote != null &&
          (original.isDraft ||
              remote.createdAt > timestamp ||
              (remote.createdAt == timestamp &&
                  remote.id.compareTo(original.id) <= 0))) {
        return (
          tags: remote.tags
              .where((tag) => tag.length >= 2 && tag.first == 'goal')
              .toList(),
          timestamp: remote.createdAt,
        );
      }
    } catch (error) {
      lg.w('Could not refresh article goal tags: $error');
    }
    return (tags: original.goalTags, timestamp: timestamp);
  }

  Future<List<String>?> _publishGoal(
    ZapGoalDraft draft,
    EventSigner signer,
  ) async {
    final pubkey = signer.getPublicKey();
    if (!ZapGoals.canCreate(draft.sats, pubkey)) {
      BotToastUtils.showError(t.zapGoalUpgrade);
      return null;
    }
    final key = (pubkey, draft.sats, draft.description, draft.closedAt);
    if (_pendingGoalKey != key) {
      final metadata =
          metadataCubit.state.metadataCache[pubkey] ??
          (pubkey == currentSigner?.getPublicKey()
              ? nostrRepository.currentMetadata
              : await nc.db.loadMetadata(pubkey));
      if (metadata == null || !await ZapGoals.hasCompatibleWallet(metadata)) {
        BotToastUtils.showError(t.zapGoalWalletRequired);
        return null;
      }
      _pendingGoal = await ZapGoals.sign(
        draft,
        signer,
        featureWriteRelays(),
        articleAddress: '${EventKind.LONG_FORM}:$pubkey:$_identifier',
      );
      _pendingGoalKey = key;
      _pendingGoalRelay = null;
    }
    final goal = _pendingGoal;
    if (goal == null) {
      _pendingGoalKey = null;
      BotToastUtils.showError(t.article_editor_error_generating);
      return null;
    }
    _pendingGoalRelay ??= await NostrFunctionsRepository.sendEventToRelay(
      event: goal,
      relays: ZapGoal.parse(goal)?.relays ?? featureWriteRelays(),
    );
    if (_pendingGoalRelay == null) {
      BotToastUtils.showError(t.relaysNotReached);
      return null;
    }
    return ['goal', goal.id, _pendingGoalRelay!];
  }
}
