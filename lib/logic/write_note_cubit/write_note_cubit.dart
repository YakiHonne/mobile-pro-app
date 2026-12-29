// ignore_for_file: constant_identifier_names

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/services/schedule_dvm_service.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../common/functions/diverse_functions.dart';
import '../../models/base_model.dart';
import '../../repositories/nostr_functions_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';

part 'write_note_state.dart';

class WriteNoteCubit extends Cubit<WriteNoteState> {
  WriteNoteCubit(
    BaseEventModel? quotedNote, {
    required bool isMention,
    required bool isQuote,
    this.sendEvent,
    this.scheduleEvent,
    this.resolveRelays,
    @visibleForTesting bool? isDesktop,
  }) : _isDesktop = isDesktop ?? isDesktopPlatform,
       super(
         WriteNoteState(
           medias: const [],
           imetas: const [],
           isQuotedContentAvailable: quotedNote != null,
           quotedContent: quotedNote,
           isMention: isMention,
           isQuote: isQuote,
         ),
       );

  // Injectable transports keep workflow tests offline.
  final Future<bool> Function(Event, List<String>)? sendEvent;
  final Future<bool> Function(Event, List<String>, EventSigner)? scheduleEvent;
  final Future<List<String>> Function(String)? resolveRelays;
  final bool _isDesktop;

  void addMedia(List<Map<String, String>> mediaData) {
    if (!isClosed) {
      final links = mediaData.map((e) => e['url'] ?? '').toList();
      emit(
        state.copyWith(
          medias: List.from(state.medias)..addAll(links),
          imetas: List.from(state.imetas)..addAll(mediaData),
        ),
      );
    }
  }

  void removeMedia(int index) {
    if (!isClosed) {
      emit(
        state.copyWith(
          medias: List.from(state.medias)..removeAt(index),
          imetas: List.from(state.imetas)..removeAt(index),
        ),
      );
    }
  }

  void removeQuotedNote() {
    if (!isClosed) {
      emit(state.copyWith(isQuotedContentAvailable: false));
    }
  }

  Future<void> postNote({
    required String content,
    required Function(Event) onSuccess,
    required EventSigner signer,
    Map<String, dynamic>? replyContent,
    DateTime? scheduled,
    bool isPremium = false,
    bool Function()? isCurrent,
    bool resetDraft = true,
  }) async {
    final repository = nostrRepository;
    final generation = repository.draftGeneration;
    final owner = signer.getPublicKey();
    bool sameAccount() =>
        identical(nostrRepository, repository) &&
        currentSigner?.getPublicKey() == owner &&
        (!_isDesktop ||
            (identical(currentSigner, signer) &&
                repository.ownsDesktopDraft(generation, owner)));
    // The editor's own check fails once it is closed, but the send goes on.
    bool stillCurrent() => isClosed ? sameAccount() : isCurrent?.call() ?? true;
    if (isClosed || !stillCurrent()) return;
    final sentDraft = _savedDraft(replyContent);
    final ae = state.quotedContent;

    if (content.trim().isEmpty && !state.isQuotedContentAvailable) {
      BotToastUtils.showError(t.note_editor_empty_error);
      return;
    }

    String updatedContent = content;
    final pTags = getPtags(content);

    List<List<String>>? replyData;

    if (replyContent != null) {
      if (replyContent['pTags'] != null) {
        pTags.addAll(
          (replyContent['pTags'] as List<String>?)?.where(
                (e) => e.isNotEmpty,
              ) ??
              [],
        );
      }

      final rPubkey = replyContent['pubkey'];
      if (rPubkey != null &&
          (rPubkey as String).isNotEmpty &&
          rPubkey != signer.getPublicKey()) {
        pTags.add(rPubkey);
      }

      if (replyContent['replyData'] != null) {
        replyData = replyContent['replyData'];
      }
    }

    String? qTag;

    if (state.isQuotedContentAvailable && state.isQuote) {
      qTag = getBaseEventModelId(ae!);
      updatedContent = '$updatedContent \nnostr:${ae.getScheme()}';
      if (!pTags.contains(ae.pubkey)) {
        pTags.add(ae.pubkey);
      }
    }

    updatedContent = sanitizeContent(updatedContent);

    final hashtags = getTtags(content);
    final nadresses = getNaddr(content);

    for (final naddr in nadresses) {
      if (naddr.pubkey.isNotEmpty) {
        pTags.add(naddr.pubkey);
      }
    }

    final tags = [
      getClientTag(),
      if (qTag != null) ['q', qTag],
      if (pTags.isNotEmpty) ...pTags.map((p) => ['p', p, '', 'mention']),
      if (hashtags.isNotEmpty) ...hashtags.map((t) => ['t', t.split('#')[1]]),
      if (nadresses.isNotEmpty)
        ...Nip33.coordinatesToTagsWithMentions(nadresses),
      if (replyData != null) ...replyData,
      if (isPremium) ['-'],
      if (isPremium) ['nip63'],
    ];

    for (final imeta in state.imetas) {
      if (imeta['url'] != null &&
          (state.medias.contains(imeta['url']) ||
              updatedContent.contains(imeta['url']!))) {
        final imetaTag = <String>['imeta'];
        imeta.forEach((key, value) {
          if (value.isNotEmpty &&
              (key == 'url' ||
                  key == 'm' ||
                  key == 'x' ||
                  key == 'size' ||
                  key == 'dim' ||
                  key == 'blurhash' ||
                  key == 'duration')) {
            imetaTag.add('$key $value');
          }
        });
        tags.add(imetaTag);
      }
    }

    final cancel = BotToastUtils.showLoading();

    final Event? event;
    try {
      event = await Event.genEvent(
        kind: EventKind.TEXT_NOTE,
        tags: tags,
        content: updatedContent,
        signer: signer,
        createdAt: scheduled?.toSecondsSinceEpoch() ?? 0,
      );
    } finally {
      cancel();
    }
    if (!stillCurrent()) return;

    if (event == null) {
      BotToastUtils.showError(t.note_editor_error_generating);

      return;
    }

    await _sendAndVerify(
      event: event,
      onSuccess: onSuccess,
      replyContent: replyContent,
      scheduled: scheduled,
      isPremium: isPremium,
      signer: signer,
      isCurrent: stillCurrent,
      resetDraft: resetDraft,
      sentDraft: sentDraft,
    );
  }

  Future<void> _sendAndVerify({
    required Event event,
    Function(Event)? onSuccess,
    Map<String, dynamic>? replyContent,
    DateTime? scheduled,
    bool isPremium = false,
    required EventSigner signer,
    required bool Function() isCurrent,
    required bool resetDraft,
    required String? sentDraft,
  }) async {
    if (!isCurrent()) return;
    String? pubkey;
    if (state.isQuotedContentAvailable) {
      pubkey = state.quotedContent!.pubkey;
    }
    if (replyContent != null) {
      pubkey = replyContent['pubkey'] as String?;
    }

    final List<String> relays;
    if (resolveRelays != null) {
      relays = await resolveRelays!(pubkey ?? '');
    } else if (isPremium) {
      final infos = relayInfoCubit.state.relayInfos;
      final userUrls = currentUserRelayList.urls.toList();
      final nip63Relays = userUrls
          .where((url) => infos[url]?.nips.contains('63') == true)
          .toList();

      if (nip63Relays.isEmpty) {
        BotToastUtils.showError(t.note_editor_no_premium_relays);
        return;
      }

      relays = nip63Relays;
    } else if (pubkey != null) {
      relays = await broadcastRelays(pubkey);
    } else {
      relays = currentUserRelayList.writes;
    }

    if (!isCurrent()) return;
    if (relays.isEmpty) {
      BotToastUtils.showError(t.note_editor_no_relays);
      return;
    }

    final bool isSuccessful;

    try {
      if (scheduled != null) {
        isSuccessful =
            await (scheduleEvent?.call(event, relays, signer) ??
                submitEventScheduled(
                  event: event,
                  relays: relays,
                  signer: signer,
                  isCurrent: isCurrent,
                ));
      } else {
        isSuccessful =
            await (sendEvent?.call(event, relays) ??
                NostrFunctionsRepository.sendEvent(
                  event: event,
                  relays: relays,
                  setProgress: true,
                  relyOnUnsentEvents: !_isDesktop,
                  destinationPubkey: pubkey,
                ));
      }
    } catch (_) {
      if (isCurrent()) {
        BotToastUtils.showError(
          _isDesktop ? t.desktopSendUnconfirmed : t.note_editor_error_sending,
        );
      }
      if (!_isDesktop) rethrow;
      return;
    }

    if (!isCurrent()) return;
    lg.i(isSuccessful);
    if (isSuccessful) {
      BotToastUtils.showSuccess(
        _isDesktop
            ? t.desktopRelayAccepted
            : scheduled != null
            ? t.note_editor_schedule_success
            : t.note_editor_publish_success,
      );
      // Relay acceptance does not confirm that a scheduled job was created.
      if (_isDesktop && scheduled != null) return;
      if (resetDraft &&
          nostrRepository.userDrafts?.pubkey == signer.getPublicKey() &&
          _savedDraft(replyContent) == sentDraft) {
        _resetDraft(replyContent);
      }
      onSuccess?.call(event);
    } else {
      BotToastUtils.showError(
        _isDesktop ? t.desktopSendUnconfirmed : t.note_editor_error_sending,
      );
    }
  }

  Future<bool> submitEventScheduled({
    required Event event,
    required List<String> relays,
    required EventSigner signer,
    required bool Function() isCurrent,
  }) async {
    if (!isCurrent()) return false;

    final result = await NostrFunctionsRepository.scheduleDvm.schedule(
      signer: signer,
      event: event,
      relays: relays,
    );

    if (!isCurrent()) return false;

    if (result.status == ScheduleDvmStatus.unavailable ||
        result.status == ScheduleDvmStatus.signingFailed) {
      BotToastUtils.showError(t.note_editor_error_sending);
    }

    return result.isSuccess;
  }

  String? _savedDraft(Map<String, dynamic>? replyContent) {
    final drafts = nostrRepository.userDrafts;
    return replyContent == null
        ? drafts?.noteDraft
        : drafts?.replies[replyContent['id']];
  }

  void _resetDraft(Map<String, dynamic>? replyContent) {
    if (replyContent != null) {
      final replyId = replyContent['id'] as String?;
      if (replyId != null && replyId.isNotEmpty) {
        nostrRepository.deleteNoteReplyDraft(id: replyId);
      }
    } else {
      nostrRepository.deleteNoteDraft();
    }
  }
}
