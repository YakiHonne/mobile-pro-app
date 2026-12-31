import '../widgets/adaptive_modal.dart';
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mention_tag_text_field/mention_tag_text_field.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../common/functions/diverse_functions.dart';
import '../../common/media_handler/media_handler.dart';
import '../../logic/write_note_cubit/write_note_cubit.dart';
import '../../models/base_model.dart';
import '../../repositories/nostr_data_repository.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';
import '../energy_mapper/energy_mapper_screen.dart';
import '../pricing/premium_gate.dart';
import '../widgets/giphy/giphy_view.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import '../widgets/parsed_content_display.dart';
import '../widgets/profile_picture.dart';
import '../widgets/usage_gate.dart';
import 'clipboard_paste_mention_text_field.dart';
import 'widgets/energy_mapper_banner.dart';
import 'widgets/media_preview_row.dart';
import 'widgets/mention_suggestion_list.dart';
import 'widgets/note_app_bar.dart';
import '../widgets/desktop_editor_viewport.dart';
import 'widgets/note_toolbar.dart';
import 'widgets/quoted_note_chip.dart';
import 'widgets/scheduled_chip.dart';

class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({
    super.key,
    this.quotedNote,
    this.isMention = false,
    this.isQuote = false,
    this.replyContent,
    this.pickAndUploadMedia,
    this.checkPremium,
    this.createCubit,
    this.mediaPreviewBuilder,
  });

  final BaseEventModel? quotedNote;
  final bool isMention;
  final bool isQuote;
  final Map<String, dynamic>? replyContent;

  @visibleForTesting
  final Future<Map<String, String>?> Function()? pickAndUploadMedia;

  @visibleForTesting
  final Future<bool> Function()? checkPremium;

  @visibleForTesting
  final WriteNoteCubit Function()? createCubit;

  @visibleForTesting
  final Widget Function(List<String>)? mediaPreviewBuilder;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late final WriteNoteCubit _cubit;
  late final MentionTagTextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  late final NostrDataRepository _draftRepository;
  late final int _draftGeneration;
  late final String? _draftOwner;
  String? _lastSavedDraft;
  String? _recoveryKey;
  String? _lastRecovery;
  late final AppLifecycleListener _lifecycle;
  late final StreamSubscription<({String key, String draft})> _publishedSub;
  late final String? _editorOwner;
  late final EventSigner? _editorSigner;
  int _mentionRequest = 0;
  int _mediaRequest = 0;

  bool get _isCurrentEditor =>
      mounted &&
      (!isDesktopPlatform ||
          (_editorOwner != null &&
              identical(currentSigner, _editorSigner) &&
              currentSigner?.getPublicKey() == _editorOwner &&
              identical(nostrRepository, _draftRepository) &&
              _draftOwner == _editorOwner &&
              _draftRepository.ownsDesktopDraft(
                _draftGeneration,
                _draftOwner,
              )));

  // Fixed at start: a note can finish sending after the editor is closed, when
  // `widget` is no longer available.
  late final String? _replyDraftId;
  late final bool _supportsDraft;
  late final bool _isContextDraft;

  String get _recoveryDraftKey {
    final context = jsonEncode([
      _replyDraftId,
      widget.quotedNote?.id,
      widget.quotedNote?.pubkey,
      widget.quotedNote?.getScheme(),
      widget.isMention,
      widget.isQuote,
    ]);
    return 'yaki.desktop.note.v1:${base64Url.encode(utf8.encode(context))}';
  }

  bool get _ownsDraft =>
      _supportsDraft &&
      identical(nostrRepository, _draftRepository) &&
      _draftOwner != null &&
      (!isDesktopPlatform || identical(currentSigner, _editorSigner)) &&
      currentSigner?.getPublicKey() == _draftOwner &&
      _draftRepository.ownsDesktopDraft(_draftGeneration, _draftOwner);

  List<Metadata> _suggestions = [];
  bool _showSuggestions = false;
  bool _isPosting = false;
  bool _isPremium = false;
  bool _checkingPremium = false;
  bool _retryingDraft = false;
  DateTime? _scheduled;

  @override
  void initState() {
    super.initState();
    final replyId = widget.replyContent?['id'];
    _replyDraftId = replyId is String && replyId.isNotEmpty ? replyId : null;
    _supportsDraft =
        (widget.replyContent == null || _replyDraftId != null) &&
        (!(widget.isQuote || widget.isMention) || widget.quotedNote != null);
    _isContextDraft =
        widget.quotedNote != null || widget.isMention || widget.isQuote;
    _cubit =
        widget.createCubit?.call() ??
        WriteNoteCubit(
          widget.quotedNote,
          isMention: widget.isMention,
          isQuote: widget.isQuote,
        );
    _draftRepository = nostrRepository;
    _draftGeneration = _draftRepository.draftGeneration;
    _draftOwner = _draftRepository.userDrafts?.pubkey;
    _editorSigner = currentSigner;
    _editorOwner = currentSigner?.getPublicKey();
    _controller = MentionTagTextEditingController();
    if (_ownsDraft) {
      final drafts = _draftRepository.userDrafts!;
      final id = _replyDraftId;
      final legacy = _isContextDraft
          ? ''
          : (id == null ? drafts.noteDraft : drafts.replies[id] ?? '');
      _lastSavedDraft = legacy;
      final baseKey = _recoveryDraftKey;
      // Unknown or stale records remain untouched. A separate slot allows new
      // work to keep autosaving even when an older client changed the text.
      final prefix = '$baseKey:alternate:';
      final suffixes =
          drafts.replies.keys
              .where((key) => key.startsWith(prefix))
              .map((key) => int.tryParse(key.substring(prefix.length)))
              .whereType<int>()
              .where((number) => number > 0)
              .toList()
            ..sort();
      final candidates = <String>[
        baseKey,
        ...suffixes.map((number) => '$prefix$number'),
      ];
      Map<String, dynamic>? recovery;
      String? encoded;
      for (final key in candidates.reversed) {
        final value = drafts.replies[key];
        final decoded = _decodeRecovery(value);
        if (decoded != null && (_isContextDraft || decoded['text'] == legacy)) {
          _recoveryKey = key;
          recovery = decoded;
          encoded = value;
          break;
        }
      }
      if (_recoveryKey == null) {
        if (!drafts.replies.containsKey(baseKey)) {
          _recoveryKey = baseKey;
        } else {
          var suffix = 1;
          while (drafts.replies.containsKey('$baseKey:alternate:$suffix')) {
            suffix++;
          }
          _recoveryKey = '$baseKey:alternate:$suffix';
        }
      }
      if (recovery != null) {
        _controller.text = recovery['text'] as String;
        _scheduled = DateTime.tryParse(recovery['scheduled'] as String? ?? '');
        _isPremium = recovery['premium'] == true;
        final media = (recovery['media'] as List)
            .map((e) => Map<String, String>.from(e as Map))
            .toList();
        _cubit.addMedia(media);
        if (recovery['quoted'] == false) _cubit.removeQuotedNote();
        _lastRecovery = encoded;
      } else {
        _controller.text = legacy;
      }
    }
    _controller.onMention = _onMention;
    _controller.addListener(_saveDraft);
    _publishedSub = _draftRepository.publishedDraftController.stream.listen(
      _dropPublished,
    );
    _lifecycle = AppLifecycleListener(
      onStateChange: (_) => _draftRepository.flushUserDraft(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.mentionTagDecoration = MentionTagDecoration(
      maxWords: null,
      mentionTextStyle: Theme.of(
        context,
      ).textTheme.bodyMedium!.copyWith(color: Theme.of(context).primaryColor),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _publishedSub.cancel();
    _draftRepository.flushUserDraft();
    _controller.removeListener(_saveDraft);
    _controller.dispose();
    _focusNode.dispose();
    _cubit.close();
    super.dispose();
  }

  Map<String, dynamic>? _decodeRecovery(String? encoded) {
    if (encoded == null) return null;
    try {
      final value = jsonDecode(encoded);
      if (value is! Map<String, dynamic> ||
          value['version'] != 1 ||
          value['text'] is! String ||
          value['premium'] is! bool ||
          value['quoted'] is! bool ||
          (value['scheduled'] != null && value['scheduled'] is! String) ||
          value['media'] is! List ||
          !(value['media'] as List).every(
            (e) =>
                e is Map &&
                e.keys.every((k) => k is String) &&
                e.values.every((v) => v is String),
          )) {
        return null;
      }
      return value;
    } catch (_) {
      return null;
    }
  }

  void _saveDraft() {
    if (!_ownsDraft) return;
    final text = getRawText(_controller);
    final id = _replyDraftId;
    if (!_isContextDraft && text != _lastSavedDraft) {
      if (id == null) {
        _draftRepository.saveNote(note: text);
      } else {
        _draftRepository.saveNoteReply(note: text, replyId: id);
      }
      _lastSavedDraft = text;
    }
    final key = _recoveryKey;
    if (key == null) return;
    final encoded = jsonEncode({
      'version': 1,
      'text': text,
      'scheduled': _scheduled?.toIso8601String(),
      // The toggle is optimistic; never persist it before it is verified.
      'premium': _isPremium && !_checkingPremium,
      'quoted': _cubit.state.isQuotedContentAvailable,
      'media': _cubit.state.imetas,
    });
    if (encoded != _lastRecovery) {
      _draftRepository.saveNoteReply(note: encoded, replyId: key);
      _lastRecovery = encoded;
    }
  }

  void _clearRecoveredDraft(String? sentRecovery, String? sentLegacy) {
    if (!_ownsDraft) return;
    final key = _recoveryKey;
    final drafts = _draftRepository.userDrafts!;
    final id = _replyDraftId;
    final legacy = id == null ? drafts.noteDraft : drafts.replies[id] ?? '';
    if (_lastRecovery != sentRecovery ||
        (key != null && drafts.replies[key] != sentRecovery) ||
        (!_isContextDraft &&
            (_lastSavedDraft != sentLegacy || legacy != sentLegacy))) {
      return;
    }
    if (key != null && sentRecovery != null) {
      _draftRepository.deleteNoteReplyDraft(id: key);
    }
    if (!_isContextDraft) {
      if (id == null) {
        _draftRepository.deleteNoteDraft();
      } else {
        _draftRepository.deleteNoteReplyDraft(id: id);
      }
    }
    _draftRepository.flushUserDraft();
    final sent = sentRecovery ?? sentLegacy;
    if (key != null && sent != null) {
      _draftRepository.publishedDraftController.add((key: key, draft: sent));
    }
  }

  void _dropPublished(({String key, String draft}) published) {
    if (_isPosting ||
        !_ownsDraft ||
        published.key != _recoveryKey ||
        published.draft != (_lastRecovery ?? _lastSavedDraft)) {
      return;
    }
    setState(() {
      _scheduled = null;
      _isPremium = false;
    });
    while (_cubit.state.medias.isNotEmpty) {
      _cubit.removeMedia(0);
    }
    _controller.clear();
  }

  Future<void> _onMention(String? query) async {
    final request = ++_mentionRequest;
    if (query == null || !query.startsWith('@')) {
      if (mounted) setState(() => _showSuggestions = false);
      return;
    }
    final search = query.substring(1);
    List<Metadata> results = await metadataCubit
        .searchCacheMetadatasFromContactList(search);
    if (results.isEmpty) {
      results = await metadataCubit.searchCacheMetadatas(search);
    }
    if (_isCurrentEditor && request == _mentionRequest) {
      setState(() {
        _suggestions = results.take(8).toList();
        _showSuggestions = _suggestions.isNotEmpty;
      });
    }
  }

  void _selectMention(Metadata metadata) {
    if (!_isCurrentEditor) return;
    _controller.addMention(label: metadata.getName(), data: metadata);
    setState(() => _showSuggestions = false);
  }

  Future<void> _pickMedia() async {
    if (isDesktopPlatform && widget.pickAndUploadMedia == null) {
      BotToastUtils.showError(t.desktop_media_files_unavailable);
      return;
    }
    final request = ++_mediaRequest;
    final Map<String, String>? data;
    try {
      if (widget.pickAndUploadMedia != null) {
        data = await widget.pickAndUploadMedia!();
      } else {
        final file = await MediaHandler.selectMedia(MediaType.gallery);
        if (file == null || !_isCurrentEditor || request != _mediaRequest) {
          return;
        }
        final cancel = BotToastUtils.showLoading();
        try {
          data = await mediaServersCubit.uploadMedia(file: file);
        } finally {
          cancel();
        }
      }
    } catch (_) {
      if (!isDesktopPlatform) rethrow;
      if (_isCurrentEditor && request == _mediaRequest) {
        BotToastUtils.showError(t.media_upload_failed);
      }
      return;
    }
    if (!_isCurrentEditor || request != _mediaRequest || data == null) return;
    if (data['url'] != null) {
      _cubit.addMedia([data]);
      _saveDraft();
      appendTextToPosition(
        controller: _controller,
        textToAppend: '\n${data['url']!}\n',
      );
    }
  }

  Future<void> _pickGif() async {
    if (isDesktopPlatform) {
      BotToastUtils.showError(t.desktop_media_files_unavailable);
      return;
    }
    final url = await showGiphyPicker(context);
    if (url == null || !_isCurrentEditor) return;
    appendTextToPosition(controller: _controller, textToAppend: '\n$url\n');
  }

  void _openSchedulePicker() {
    if (!_isCurrentEditor) return;
    if (isDesktopPlatform) {
      final now = DateTime.now();
      final initial = _scheduled != null && _scheduled!.isAfter(now)
          ? _scheduled!
          : now;
      showAdaptiveModal<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (sheetContext) => SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .9,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t.note_editor_schedule,
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 520,
                    height: 200,
                    child: CupertinoDatePicker(
                      initialDateTime: initial,
                      minimumDate: now.subtract(const Duration(seconds: 1)),
                      onDateTimeChanged: (value) {
                        if (_isCurrentEditor) {
                          setState(() => _scheduled = value);
                          _saveDraft();
                        }
                      },
                    ),
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () {
                        if (_isCurrentEditor) {
                          setState(() => _scheduled = null);
                          _saveDraft();
                        }
                        Navigator.of(sheetContext).pop();
                      },
                      child: Text(t.clear),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      child: Text(t.energy_mapper_close),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      return;
    }
    showScheduledNoteDatePicker(
      context: context,
      // A restored note can hold a time that has passed; the picker rejects it.
      scheduled: _scheduled?.isAfter(DateTime.now()) == true
          ? _scheduled
          : null,
      onDateTimeChanged: (dt) {
        if (!mounted) return;
        setState(() => _scheduled = dt);
        _saveDraft();
      },
    );
  }

  String getRawText(MentionTagTextEditingController controller) {
    final text = controller.text;
    final mentions = List.of(controller.mentions);
    return text.replaceAllMapped(mentionToken, (match) {
      if (mentions.isEmpty) return match.group(0)!;
      final removedMention = mentions.removeAt(0);
      if (removedMention is Metadata) {
        return 'nostr:${Nip19.encodePubkey(removedMention.pubkey)}';
      } else {
        return '#$removedMention';
      }
    });
  }

  Future<void> _post() async {
    if (_isPosting || _checkingPremium || !_isCurrentEditor) return;
    final signer = currentSigner;
    if (signer == null) return;
    if (_scheduled != null && !_scheduled!.isAfter(DateTime.now())) {
      BotToastUtils.showError(t.scheduleYourPostDesc);
      _openSchedulePicker();
      return;
    }
    final sentRecovery = _lastRecovery;
    final sentLegacy = _lastSavedDraft;
    setState(() => _isPosting = true);
    try {
      await _cubit.postNote(
        content: getRawText(_controller),
        onSuccess: (_) {
          _clearRecoveredDraft(sentRecovery, sentLegacy);
          if (_isCurrentEditor) Navigator.of(context).pop();
        },
        signer: signer,
        replyContent: widget.replyContent,
        scheduled: _scheduled,
        isPremium: _isPremium,
        isCurrent: () => _isCurrentEditor,
      );
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  Future<void> _togglePremium() async {
    if (_checkingPremium) return;
    if (_isPremium) {
      setState(() => _isPremium = false);
      _saveDraft();
      return;
    }
    setState(() {
      _isPremium = true;
      _checkingPremium = true;
    });
    var allowed = false;
    try {
      allowed = await (widget.checkPremium?.call() ?? canMarkPremium(context));
    } finally {
      if (mounted) {
        setState(() {
          _checkingPremium = false;
          if (!allowed) _isPremium = false;
        });
        if (_isCurrentEditor) _saveDraft();
      }
    }
  }

  Future<void> _retryDraftSave() async {
    if (!_ownsDraft || _retryingDraft) return;
    setState(() => _retryingDraft = true);
    try {
      await _draftRepository.retryDesktopDraftSave(
        _draftGeneration,
        _draftOwner,
      );
    } catch (_) {
      // The visible warning remains until a save succeeds.
    } finally {
      if (mounted) setState(() => _retryingDraft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final myMeta = nostrRepository.currentMetadata;

    return BlocProvider.value(
      value: _cubit,
      child: YakiGlassScaffold(
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: DesktopEditorViewport(
            builder: (editorHeight) => Column(
              children: [
                NoteAppBar(
                  scheduled: _scheduled,
                  isPosting: _isPosting,
                  onClose: () => Navigator.of(context).pop(),
                  onPreview: () {
                    final content = getRawText(_controller);
                    if (content.trim().isEmpty) return;
                    showParsedContentDisplay(context, content: content);
                  },
                  onPublish: _post,
                ),
                if (isDesktopPlatform)
                  ValueListenableBuilder<int>(
                    valueListenable: _draftRepository.desktopDraftFailures,
                    builder: (context, _, _) {
                      if (!_ownsDraft ||
                          !_draftRepository.desktopDraftSaveFailed(
                            _draftOwner,
                          )) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            Text(t.desktopNoteDraftSaveFailed),
                            TextButton(
                              onPressed: _retryingDraft
                                  ? null
                                  : _retryDraftSave,
                              child: Text(t.sub_retry),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                if (_scheduled != null)
                  NoteScheduledChip(
                    scheduled: _scheduled!,
                    onEdit: _openSchedulePicker,
                    onClear: () {
                      setState(() => _scheduled = null);
                      _saveDraft();
                    },
                  ),
                _editorRegion(
                  editorHeight,
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isDesktopPlatform ? double.infinity : 720,
                      ),
                      child: ListView(
                        padding: EdgeInsets.symmetric(
                          horizontal: kDefaultPadding / 2,
                          vertical: isDesktopPlatform
                              ? kDefaultPadding * 0.75
                              : kDefaultPadding / 4,
                        ),
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ProfilePicture2(
                                size: isDesktopPlatform ? 35 : 38,
                                pubkey: myMeta.pubkey,
                                image: myMeta.picture,
                                padding: 0,
                                strokeWidth: 0,
                                strokeColor: Colors.transparent,
                                onClicked: () {},
                              ),
                              const SizedBox(width: kDefaultPadding / 2),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (isDesktopPlatform)
                                      const SizedBox(
                                        height: kDefaultPadding / 3,
                                      ),
                                    BlocBuilder<WriteNoteCubit, WriteNoteState>(
                                      buildWhen: (p, c) =>
                                          p.isQuotedContentAvailable !=
                                          c.isQuotedContentAvailable,
                                      builder: (context, state) {
                                        if (!state.isQuotedContentAvailable ||
                                            state.quotedContent == null) {
                                          return const SizedBox.shrink();
                                        }
                                        return QuotedNoteChip(
                                          model: state.quotedContent!,
                                          onRemove: () {
                                            _cubit.removeQuotedNote();
                                            _saveDraft();
                                          },
                                        );
                                      },
                                    ),
                                    ClipboardPasteMentionTextField(
                                      isCurrent: () => _isCurrentEditor,
                                      controller: _controller,
                                      focusNode: _focusNode,
                                      autofocus: true,
                                      maxLines: null,
                                      minLines: 6,
                                      textCapitalization:
                                          TextCapitalization.sentences,
                                      mentionTagDecoration:
                                          _controller.mentionTagDecoration,
                                      onMention: _onMention,
                                      onChanged: (_) {},
                                      style: theme.textTheme.bodyMedium!,
                                      decoration: InputDecoration(
                                        hintText: isDesktopPlatform
                                            ? t.note_desktop_write_something
                                            : t.note_editor_placeholder,
                                        hintStyle: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: theme.highlightColor,
                                            ),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        contentPadding: EdgeInsets.zero,
                                        filled: false,
                                        fillColor: Colors.transparent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          BlocBuilder<WriteNoteCubit, WriteNoteState>(
                            buildWhen: (p, c) => p.medias != c.medias,
                            builder: (context, state) {
                              if (state.medias.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(
                                  top: kDefaultPadding / 2 + 2,
                                ),
                                child:
                                    widget.mediaPreviewBuilder?.call(
                                      state.medias,
                                    ) ??
                                    NoteMediaPreviewRow(
                                      medias: state.medias,
                                      controller: _controller,
                                      onRemove: (i) {
                                        final url = state.medias[i];
                                        _cubit.removeMedia(i);
                                        _saveDraft();
                                        _controller.text = _controller.text
                                            .replaceFirst(url, '');
                                      },
                                    ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (!isDesktopPlatform)
                  UsageGate(
                    builder: (_) => NoteEnergyMapperBanner(
                      onTap: () =>
                          showEnergyMapper(context, _controller.getText),
                    ),
                  ),
                if (_showSuggestions)
                  MentionSuggestionList(
                    suggestions: _suggestions,
                    onSelect: _selectMention,
                  ),
                const Divider(height: 1, thickness: 0.5),
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isDesktopPlatform ? double.infinity : 720,
                    ),
                    child: NoteToolbar(
                      scheduled: _scheduled,
                      isPremium: _isPremium,
                      onMedia: _pickMedia,
                      onGif: _pickGif,
                      onSchedule: _openSchedulePicker,
                      onPremium: _togglePremium,
                      desktopEnergyMapper: UsageGate(
                        builder: (_) => NoteEnergyMapperBanner(
                          compact: true,
                          onTap: () =>
                              showEnergyMapper(context, _controller.getText),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _editorRegion(double? height, Widget child) => height == null
      ? Expanded(child: child)
      : SizedBox(height: height, child: child);
}
