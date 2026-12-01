import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../common/functions/diverse_functions.dart';
import '../../models/article_model.dart';
import '../../utils/desktop_platform.dart';
import '../../repositories/nostr_functions_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';

part 'write_article_state.dart';

class WriteArticleCubit extends Cubit<WriteArticleState> {
  WriteArticleCubit({this.article, this.sendEvent})
    : super(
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
  }

  final Article? article;
  @visibleForTesting
  final Future<bool> Function(Event event, List<String> relays)? sendEvent;
  late ArticleAutoSaveModel _autoSave;
  late final int _draftGeneration;
  late final String? _draftOwner;
  late final EventSigner? _editorSigner;
  late final Object _draftRepository;
  bool get _canChangeDraft =>
      !isDesktopPlatform ||
      (identical(nostrRepository, _draftRepository) &&
          identical(currentSigner, _editorSigner) &&
          nostrRepository.ownsDesktopDraft(_draftGeneration, _draftOwner));

  bool get canApplyEditorResult =>
      !isClosed &&
      (!isDesktopPlatform ||
          (_draftOwner != null &&
              _canChangeDraft &&
              currentSigner?.getPublicKey() == _draftOwner));

  void _initAutoSave() {
    final drafts = nostrRepository.userDrafts;
    if (article == null && drafts != null && drafts.articleDraft.isNotEmpty) {
      _loadDraft(drafts.articleDraft);
    } else {
      _autoSave = ArticleAutoSaveModel(
        content: article?.content ?? '',
        title: article?.title ?? '',
        description: article?.summary ?? '',
        isSensitive: article?.isSensitive ?? false,
        tags: article?.hashTags ?? [],
      );
    }
  }

  void _loadDraft(String json) {
    _autoSave = ArticleAutoSaveModel.fromJson(json);
    if (!isClosed) {
      emit(
        state.copyWith(
          title: _autoSave.title,
          content: _autoSave.content,
          excerpt: _autoSave.description,
          isSensitive: _autoSave.isSensitive,
          keywords: _autoSave.tags.toSet(),
        ),
      );
    }
  }

  void _persistAutoSave() {
    if (!_canChangeDraft) return;
    final isEmpty =
        _autoSave.title.trim().isEmpty && _autoSave.content.trim().isEmpty;
    nostrRepository.saveArticleDraft(
      article: isEmpty ? '' : _autoSave.toJson(),
    );
  }

  // ── State mutations ──────────────────────────────────────────────────────

  void setTitle(String title) {
    if (isClosed) return;
    emit(state.copyWith(title: title));
    _autoSave = _autoSave.copyWith(title: title);
    _persistAutoSave();
  }

  void setContent(String content) {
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

  // ponytail: not autosaved, unlike isSensitive; persist it if users lose the
  // toggle across drafts often enough to complain.
  void togglePremium() {
    if (!isClosed) emit(state.copyWith(isPremium: !state.isPremium));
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
    nostrRepository.deleteArticleDraft();
    _autoSave = ArticleAutoSaveModel(
      content: '',
      title: '',
      description: '',
      isSensitive: false,
      tags: [],
    );
    if (!isClosed) {
      emit(
        state.copyWith(
          title: '',
          content: '',
          excerpt: '',
          isSensitive: false,
          keywords: {},
        ),
      );
    }
    BotToastUtils.showSuccess(t.article_editor_draft_deleted);
  }

  // ── Publish ──────────────────────────────────────────────────────────────

  bool _canPublishFor(EventSigner signer) =>
      !isClosed &&
      (!isDesktopPlatform ||
          (_canChangeDraft &&
              _draftOwner != null &&
              identical(signer, _editorSigner) &&
              signer.getPublicKey() == _draftOwner &&
              currentSigner?.getPublicKey() == _draftOwner));

  Future<void> publish({
    required bool isDraft,
    required EventSigner signer,
    required Function(Article?) onSuccess,
  }) async {
    if (!_canPublishFor(signer)) return;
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

    final cancel = BotToastUtils.showLoading();

    try {
      final content = state.content;
      final sentDraft = nostrRepository.userDrafts?.articleDraft;

      final tags = <List<String>>[
        getClientTag(),
        ['d', article?.identifier ?? randomHexString(16)],
        ['title', state.title],
        ['image', state.imageLink],
        ['summary', state.excerpt],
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

      final event = await Event.genEvent(
        content: content,
        kind: isDraft ? EventKind.LONG_FORM_DRAFT : EventKind.LONG_FORM,
        signer: signer,
        tags: tags,
      );

      cancel.call();
      if (!_canPublishFor(signer)) return;

      if (event == null) {
        BotToastUtils.showError(t.article_editor_error_generating);
        return;
      }

      final isSuccessful =
          await (sendEvent?.call(event, relays) ??
              NostrFunctionsRepository.sendEvent(
                event: event,
                relays: relays,
                setProgress: true,
                relyOnUnsentEvents: !isDesktopPlatform,
              ));

      if (!_canPublishFor(signer)) return;
      if (isSuccessful) {
        // Keep edits made while the transport was in flight, including the
        // editor itself, so a success callback cannot navigate them away.
        if (isDesktopPlatform &&
            nostrRepository.userDrafts?.articleDraft != sentDraft) {
          return;
        }
        if (_canChangeDraft) nostrRepository.saveArticleDraft(article: '');
        if (!isDesktopPlatform &&
            !isDraft &&
            article != null &&
            article!.isDraft) {
          await NostrFunctionsRepository.deleteEvent(eventId: article!.id);
          if (!_canPublishFor(signer)) return;
        }
        BotToastUtils.showSuccess(
          isDesktopPlatform
              ? t.desktopRelayAccepted
              : (isDraft
                    ? t.article_editor_draft_saved
                    : t.article_editor_published),
        );
        onSuccess(!isDraft ? Article.fromEvent(event) : null);
      } else {
        BotToastUtils.showError(
          isDesktopPlatform
              ? t.desktopSendUnconfirmed
              : t.article_editor_error_sending,
        );
      }
    } catch (e) {
      cancel.call();
      if (_canPublishFor(signer)) {
        BotToastUtils.showError(
          isDesktopPlatform
              ? t.desktopSendUnconfirmed
              : t.article_editor_error_sending,
        );
      }
    }
  }
}
