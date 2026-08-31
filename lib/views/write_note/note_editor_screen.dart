// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mention_tag_text_field/mention_tag_text_field.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../common/functions/diverse_functions.dart';
import '../../common/media_handler/media_handler.dart';
import '../../logic/write_note_cubit/write_note_cubit.dart';
import '../../models/base_model.dart';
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
  });

  final BaseEventModel? quotedNote;
  final bool isMention;
  final bool isQuote;
  final Map<String, dynamic>? replyContent;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late final WriteNoteCubit _cubit;
  late final MentionTagTextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  List<Metadata> _suggestions = [];
  bool _showSuggestions = false;
  bool _isPosting = false;
  bool _isPremium = false;
  bool _checkingPremium = false;
  DateTime? _scheduled;

  @override
  void initState() {
    super.initState();
    _cubit = WriteNoteCubit(
      widget.quotedNote,
      isMention: widget.isMention,
      isQuote: widget.isQuote,
    );
    _controller = MentionTagTextEditingController();
    _controller.onMention = _onMention;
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
    _controller.dispose();
    _focusNode.dispose();
    _cubit.close();
    super.dispose();
  }

  Future<void> _onMention(String? query) async {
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
    if (mounted) {
      setState(() {
        _suggestions = results.take(8).toList();
        _showSuggestions = _suggestions.isNotEmpty;
      });
    }
  }

  void _selectMention(Metadata metadata) {
    _controller.addMention(label: metadata.getName(), data: metadata);
    setState(() => _showSuggestions = false);
  }

  Future<void> _pickMedia() async {
    final file = await MediaHandler.selectMedia(MediaType.gallery);
    if (file == null) return;
    final cancel = BotToastUtils.showLoading();
    final data = await mediaServersCubit.uploadMedia(file: file);
    cancel.call();
    if (data['url'] != null) {
      _cubit.addMedia([data]);
      appendTextToPosition(
        controller: _controller,
        textToAppend: '\n${data['url']!}\n',
      );
    }
  }

  Future<void> _pickGif() async {
    final url = await showGiphyPicker(context);
    if (url == null) return;
    appendTextToPosition(controller: _controller, textToAppend: '\n$url\n');
  }

  void _openSchedulePicker() {
    showScheduledNoteDatePicker(
      context: context,
      scheduled: _scheduled,
      onDateTimeChanged: (dt) {
        if (mounted) setState(() => _scheduled = dt);
      },
    );
  }

  String getRawText(MentionTagTextEditingController controller) {
    final text = controller.text;
    final mentions = controller.mentions;
    return text.replaceAllMapped(mentionToken, (match) {
      final removedMention = mentions.removeAt(0);
      if (removedMention is Metadata) {
        return 'nostr:${Nip19.encodePubkey(removedMention.pubkey)}';
      } else {
        return '#$removedMention';
      }
    });
  }

  Future<void> _post() async {
    if (_isPosting) return;
    final signer = currentSigner;
    if (signer == null) return;
    setState(() => _isPosting = true);
    await _cubit.postNote(
      content: getRawText(_controller),
      onSuccess: (_) => Navigator.of(context).pop(),
      signer: signer,
      replyContent: widget.replyContent,
      scheduled: _scheduled,
      isPremium: _isPremium,
    );
    if (mounted) setState(() => _isPosting = false);
  }

  Future<void> _togglePremium() async {
    if (_checkingPremium) return;
    if (_isPremium) {
      setState(() => _isPremium = false);
      return;
    }
    setState(() {
      _isPremium = true;
      _checkingPremium = true;
    });
    try {
      final allowed = await canMarkPremium(context);
      if (mounted && !allowed) setState(() => _isPremium = false);
    } finally {
      if (mounted) setState(() => _checkingPremium = false);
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
          child: Column(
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
              if (_scheduled != null)
                NoteScheduledChip(
                  scheduled: _scheduled!,
                  onEdit: _openSchedulePicker,
                  onClear: () => setState(() => _scheduled = null),
                ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: ListView(
                      padding: EdgeInsets.symmetric(
                        horizontal: kDefaultPadding / 2,
                        vertical: kDefaultPadding / 4,
                      ),
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ProfilePicture2(
                              size: 38,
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
                                        onRemove: _cubit.removeQuotedNote,
                                      );
                                    },
                                  ),
                                  ClipboardPasteMentionTextField(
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
                                      hintText: t.note_editor_placeholder,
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
                              child: NoteMediaPreviewRow(
                                medias: state.medias,
                                controller: _controller,
                                onRemove: (i) {
                                  final url = state.medias[i];
                                  _cubit.removeMedia(i);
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
              UsageGate(
                builder: (_) => NoteEnergyMapperBanner(
                  onTap: () => showEnergyMapper(context, _controller.getText),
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
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: NoteToolbar(
                    scheduled: _scheduled,
                    isPremium: _isPremium,
                    onMedia: _pickMedia,
                    onGif: _pickGif,
                    onSchedule: _openSchedulePicker,
                    onPremium: _togglePremium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
