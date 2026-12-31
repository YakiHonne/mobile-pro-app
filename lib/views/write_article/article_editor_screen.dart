import '../widgets/adaptive_modal.dart';
// ignore_for_file: use_build_context_synchronously, experimental_member_use

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart';
// Aliased: it re-exports pdf/widgets.dart, whose Document, Header, SizedBox and
// EdgeInsets all collide with Material's and Quill's.
import 'package:htmltopdfwidgets/htmltopdfwidgets.dart' as pw;
import 'package:markdown/markdown.dart' as md;
import 'package:markdown_quill/markdown_quill.dart' show EmbeddableTable;
import 'package:nostr_core_enhanced/nostr/nips/nip_019.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../common/markdown/quill_markdown_converters.dart';
import '../../common/media_handler/media_handler.dart';
import '../../logic/ask_ai_cubit/ask_ai_cubit.dart';
import '../../logic/second_reader_cubit/second_reader_cubit.dart';
import '../../logic/write_article_cubit/write_article_cubit.dart';
import '../../models/article_model.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';
import '../../utils/desktop_platform.dart';
import '../ask_ai/ask_ai_screen.dart';
import '../second_reader/second_reader_screen.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import '../widgets/response_snackbar.dart';
import '../widgets/desktop_editor_viewport.dart';
import 'article_publish_sheet.dart';
import 'desktop_article_paste.dart';
import 'widgets/ai_toolbar_section.dart';
import 'widgets/article_editor_header.dart';
import 'widgets/article_editor_sheets.dart';
import 'widgets/article_preview_sheet.dart';

/// The article editor: real WYSIWYG on top of flutter_quill.
///
/// Markdown stays the source of truth — articles are Nostr long-form events
/// (kind 30023) — so the document is converted in on load and back out on every
/// save. That boundary lives in common/markdown/quill_markdown_converters.dart.
class ArticleEditorScreen extends StatefulWidget {
  const ArticleEditorScreen({
    super.key,
    this.article,
    this.pickAndUploadImage,
    this.createAskAiCubit,
  });

  final Article? article;

  /// Overrides the image flow in synthetic widget fixtures.
  @visibleForTesting
  final Future<Map<String, String>?> Function()? pickAndUploadImage;

  @visibleForTesting
  final AskAiCubit Function(
    String Function(),
    Future<void> Function(String),
    bool Function(),
  )?
  createAskAiCubit;

  static Route<void> route({Article? article}) =>
      MaterialPageRoute(builder: (_) => ArticleEditorScreen(article: article));

  @override
  State<ArticleEditorScreen> createState() => _ArticleEditorScreenState();
}

class _ArticleEditorScreenState extends State<ArticleEditorScreen> {
  late final WriteArticleCubit _cubit;
  late final AskAiCubit _askAiCubit;
  late final QuillController _controller;
  final TextEditingController _titleController = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();
  StreamSubscription<DocChange>? _docSub;
  late final StreamSubscription<WriteArticleState> _cubitSub;
  late String _lastMarkdown;
  Timer? _debounce;
  late final AppLifecycleListener _lifecycle;
  int _pasteRequest = 0;
  bool _showArticleTools = false;

  @override
  void initState() {
    super.initState();
    _cubit = WriteArticleCubit(article: widget.article);
    _titleController.text = _cubit.state.title;

    // Built once and never rebuilt from cubit state: re-deriving the document
    // from state.content on every emit would fight the editor while typing.
    _controller = QuillController(
      document: markdownToQuillDocument(_cubit.state.content),
      selection: const TextSelection.collapsed(offset: 0),
      // Quill marks the clipboard API experimental; it is the only hook that
      // can insert a Delta on paste, so revisit this on a package upgrade.
      config: QuillControllerConfig(
        clipboardConfig: QuillClipboardConfig(
          onClipboardPaste: _onClipboardPaste,
        ),
      ),
    );
    _lastMarkdown = quillDocumentToMarkdown(_controller.document);
    _docSub = _controller.changes.listen((_) => _onDocumentChanged());
    // The cubit empties itself when this text was published elsewhere.
    _cubitSub = _cubit.stream.listen((state) {
      if (state.content.isEmpty && _lastMarkdown.trim().isNotEmpty) {
        _setMarkdown('');
        _titleController.text = state.title;
      }
    });
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _saveNow());

    String readMarkdown() => quillDocumentToMarkdown(_controller.document);
    bool isEditorActive() => mounted && _cubit.canApplyEditorResult;
    Future<void> writeMarkdown(String markdown) async {
      if (!isEditorActive()) return;
      _setMarkdown(markdown);
      _cubit.setContent(markdown);
    }

    _askAiCubit =
        widget.createAskAiCubit?.call(
          readMarkdown,
          writeMarkdown,
          isEditorActive,
        ) ??
        AskAiCubit(
          readMarkdown: readMarkdown,
          writeMarkdown: writeMarkdown,
          isEditorActive: isEditorActive,
        );
  }

  @override
  void deactivate() {
    // Leaving the editor (Next, back, or a sheet) must not lose the last 400ms
    // of typing: the publish flow reads cubit state, not the document.
    _saveNow();
    super.deactivate();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _debounce?.cancel();
    _docSub?.cancel();
    _cubitSub.cancel();
    _controller.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    _titleController.dispose();
    _cubit.close();
    _askAiCubit.close();
    super.dispose();
  }

  // Desktop captures each change before an identity transition can invalidate
  // its draft owner. Mobile retains its existing debounced autosave path.
  void _onDocumentChanged() {
    _debounce?.cancel();
    if (isDesktopPlatform) {
      _flushToCubit();
    } else {
      _cubit.hasUnsavedTyping = true;
      _debounce = Timer(const Duration(milliseconds: 400), _flushToCubit);
    }
  }

  void _flushToCubit() {
    _debounce?.cancel();
    // Reading an untouched document back can differ from the original text and
    // would count as an edit.
    final markdown = quillDocumentToMarkdown(_controller.document);
    if (markdown == _lastMarkdown) {
      _cubit.hasUnsavedTyping = false;
      return;
    }
    _lastMarkdown = markdown;
    _cubit.setContent(markdown);
  }

  void _saveNow() {
    _flushToCubit();
    nostrRepository.flushUserDraft();
  }

  // Replaces the whole document. Collapsing the selection first matters: Quill
  // keeps the old selection against the new document otherwise, which throws
  // once the offset lands past the shorter content.
  void _setMarkdown(String markdown) {
    _debounce?.cancel();
    _controller
      ..document = markdownToQuillDocument(markdown)
      ..updateSelection(
        const TextSelection.collapsed(offset: 0),
        ChangeSource.local,
      );
    _lastMarkdown = quillDocumentToMarkdown(_controller.document);
    // `changes` belongs to the replaced document.
    _docSub?.cancel();
    _docSub = _controller.changes.listen((_) => _onDocumentChanged());
  }

  /// Pastes markdown from the clipboard as formatted content.
  ///
  /// Quill's own `pasteMarkdown()` only fires for a markdown *file* on the
  /// clipboard, so copying markdown as text lands as literal characters. This
  /// converts it through the same boundary the editor loads drafts with, which
  /// also keeps tables and `$$math$$` intact.
  ///
  /// Returns false for anything that doesn't look like markdown so Quill's
  /// default plain-text paste still runs.
  Future<bool> _onClipboardPaste() async {
    final selection = _controller.selection;
    if (!selection.isValid) return false;

    String? text;
    if (isDesktopPlatform) {
      final request = ++_pasteRequest;
      final document = _controller.document;
      final before = document.toDelta().toJson().toString();
      final (result, value) = await readArticlePaste(
        readText: () async =>
            (await Clipboard.getData(Clipboard.kTextPlain))?.text,
        isCurrent: () =>
            mounted &&
            _cubit.canApplyEditorResult &&
            request == _pasteRequest &&
            identical(_controller.document, document) &&
            _controller.selection == selection &&
            document.toDelta().toJson().toString() == before,
      );
      if (result == ArticlePasteRead.failed && mounted) {
        BotToastUtils.showError(t.somethingWentWrong);
      }
      if (result == ArticlePasteRead.stale ||
          result == ArticlePasteRead.failed) {
        return true;
      }
      text = value;
    } else {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    }
    if (text == null || text.isEmpty) return false;

    final delta = markdownPasteToDelta(text);
    if (delta == null) return false;

    _controller.replaceText(
      selection.start,
      selection.end - selection.start,
      delta,
      TextSelection.collapsed(offset: selection.end),
    );
    return true;
  }

  /// The caret, clamped into the document — a stale or past-the-end offset
  /// would otherwise throw RangeError on insert.
  int get _insertIndex => _controller.selection.baseOffset.clamp(
    0,
    _controller.document.length - 1,
  );

  /// A real embed, not the raw text '---': as text it round-trips back through
  /// markdown into a `divider` embed on the next draft open, and the two paths
  /// must agree.
  void _insertSeparator() {
    // replaceText, not document.insert: the button fires with the cursor live,
    // and document.insert leaves the controller's selection at a stale offset
    // that throws RangeError on the next keystroke.
    final index = _insertIndex;
    _controller.replaceText(
      index,
      0,
      const BlockEmbed('divider', 'hr'),
      TextSelection.collapsed(offset: index + 1),
    );
  }

  int _imageRequest = 0;

  Future<void> _insertImage() async {
    if (isDesktopPlatform && widget.pickAndUploadImage == null) {
      BotToastUtils.showError(t.desktop_media_files_unavailable);
      return;
    }
    final request = ++_imageRequest;
    final Map<String, String>? data;
    try {
      if (widget.pickAndUploadImage != null) {
        data = await widget.pickAndUploadImage!();
      } else {
        final file = await MediaHandler.selectMedia(MediaType.image);
        if (file == null ||
            !mounted ||
            !_cubit.canApplyEditorResult ||
            request != _imageRequest) {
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
      if (mounted && _cubit.canApplyEditorResult && request == _imageRequest) {
        BotToastUtils.showError(t.media_upload_failed);
      }
      return;
    }
    if (!mounted ||
        !_cubit.canApplyEditorResult ||
        request != _imageRequest ||
        data == null) {
      return;
    }
    final url = data['url'];
    if (url == null || url.isEmpty) return;

    // A real embed, not raw text: inserting '![](url)' as characters gets
    // auto-linked and escaped into '![]([https://x\.com...](...))'.
    final index = _insertIndex;
    _controller.replaceText(
      index,
      0,
      BlockEmbed.image(url),
      TextSelection.collapsed(offset: index + 1),
    );
    // Preserve the imeta association, so published events keep their image
    // metadata tags.
    _cubit.addImeta(data);
  }

  /// Tags a user picked from the search sheet.
  ///
  /// An embed, not the raw `nostr:npub…` text, so the editor shows the avatar
  /// and name. It serialises back to the NIP-27 form the note composer writes
  /// and the reader resolves.
  Future<void> _insertMention() async {
    final user = await showUserPickerSheet(context);
    if (user == null || !mounted || !_cubit.canApplyEditorResult) return;

    final index = _insertIndex;
    _controller.replaceText(
      index,
      0,
      BlockEmbed(kMentionEmbedType, Nip19.encodePubkey(user.pubkey)),
      TextSelection.collapsed(offset: index + 1),
    );
  }

  Future<void> _insertMath() async {
    final latex = await showMathEquationSheet(context);
    if (latex == null ||
        latex.isEmpty ||
        !mounted ||
        !_cubit.canApplyEditorResult) {
      return;
    }

    // An embed, not raw text, so the equation renders live in the editor.
    // The markdown spelling lives in latexToMarkdown() — the reader only
    // matches the backtick-wrapped form, which bare '$$..$$' is not.
    final index = _insertIndex;
    _controller.replaceText(
      index,
      0,
      BlockEmbed(kLatexEmbedType, latex),
      TextSelection.collapsed(offset: index + 1),
    );
  }

  /// Inserts a table, defaulting to 2x2 with an empty header.
  Future<void> _insertTable() async {
    final data = await showTableSheet(context);
    if (data == null ||
        data.isEmpty ||
        !mounted ||
        !_cubit.canApplyEditorResult) {
      return;
    }

    final index = _insertIndex;
    _controller.replaceText(
      index,
      0,
      BlockEmbed(EmbeddableTable.tableType, data),
      TextSelection.collapsed(offset: index + 1),
    );
  }

  /// Opens the equation or table editor when a tap lands on that embed.
  ///
  /// Routed through the editor's own tap callback rather than a GestureDetector
  /// inside the embed builder: Quill's editor claims taps to place the caret,
  /// so a child recognizer can lose the gesture arena and never fire.
  bool _onEditorTapUp(
    TapUpDetails details,
    TextPosition Function(Offset offset) getPosition,
  ) {
    final offset = getPosition(details.globalPosition).offset;
    final leaf = _controller.document.querySegmentLeafNode(offset).leaf;
    if (leaf is! Embed) return false;
    switch (leaf.value.type) {
      case kLatexEmbedType:
        _editMath(leaf.value.data.toString(), leaf.documentOffset);
      case EmbeddableTable.tableType:
        _editTable(leaf.value.data.toString(), leaf.documentOffset);
      default:
        return false;
    }
    // Consume the tap so the caret doesn't also move into the embed.
    return true;
  }

  /// Reopens the table sheet for an existing embed and swaps it in place.
  ///
  /// The offset guard is the same one [_editMath] needs, for the same reason:
  /// the sheet is awaited, so a debounced autosave or draft reload can rebuild
  /// the document underneath it and leave the offset pointing at prose.
  Future<void> _editTable(String data, int offset) async {
    final updated = await showTableSheet(context, initial: data);
    if (updated == null || updated == data) return;

    if (offset < 0 || offset >= _controller.document.length) return;
    final leaf = _controller.document.querySegmentLeafNode(offset).leaf;
    if (leaf is! Embed || leaf.value.type != EmbeddableTable.tableType) return;

    // The sheet returns an empty string for its Delete action: replacing the
    // embed with nothing removes the table.
    _controller.replaceText(
      offset,
      1,
      updated.isEmpty ? '' : BlockEmbed(EmbeddableTable.tableType, updated),
      TextSelection.collapsed(offset: offset + (updated.isEmpty ? 0 : 1)),
    );
  }

  /// Reopens the equation sheet for an existing embed and swaps it in place.
  Future<void> _editMath(String latex, int offset) async {
    final updated = await showMathEquationSheet(context, initial: latex);
    if (updated == null || updated == latex) return;

    // The offset was captured when the embed was tapped, and the sheet is
    // awaited: a debounced autosave or a draft reload can rebuild the document
    // in the meantime. An in-range check is not enough — after a rebuild the
    // offset still lands somewhere, just not on this equation, and writing
    // there would eat a character of the user's prose. Confirm the leaf is
    // still a latex embed before replacing it.
    if (offset < 0 || offset >= _controller.document.length) return;
    final leaf = _controller.document.querySegmentLeafNode(offset).leaf;
    if (leaf is! Embed || leaf.value.type != kLatexEmbedType) return;

    _controller.replaceText(
      offset,
      1,
      BlockEmbed(kLatexEmbedType, updated),
      TextSelection.collapsed(offset: offset + 1),
    );
  }

  /// Exports the article as a PDF and hands it to the system share sheet.
  ///
  /// Converts the *markdown*, not the live Delta: markdown is what actually
  /// publishes, so the PDF matches the article a reader gets rather than the
  /// editor's in-memory state. It also means images survive — htmltopdfwidgets
  /// fetches and embeds them, which a Delta-based converter would skip.
  Future<void> _exportPdf() async {
    if (isDesktopPlatform) {
      BotToastUtils.showError(t.desktop_file_export_unavailable);
      return;
    }
    final title = _titleController.text.trim();
    // Generating and fetching images takes long enough to need feedback.
    final cancel = BotToastUtils.showLoading();

    try {
      final markdown = quillDocumentToMarkdown(_controller.document);

      final widgets = await pw.HTMLToPdf().convertMarkdown(
        pdfExportMarkdown(markdown),
        // GitHub-flavored so tables and strikethrough render, matching how the
        // article itself is parsed.
        extensionSet: md.ExtensionSet.gitHubFlavored,
      );

      final pdf = pw.Document()
        ..addPage(
          pw.MultiPage(
            pageFormat: pw.PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(32),
            build: (_) => [
              if (title.isNotEmpty) ...[
                pw.Header(level: 0, text: title),
                pw.SizedBox(height: 12),
              ],
              ...widgets,
            ],
          ),
        );

      final dir = await getTemporaryDirectory();
      // Sanitised: the title becomes a filename, and '/' would fork a path.
      final safeTitle = title
          .replaceAll(RegExp(r'[^\w\s-]'), '')
          .trim()
          .replaceAll(' ', '_');
      final file = File(
        '${dir.path}/${safeTitle.isEmpty ? 'article' : safeTitle}.pdf',
      );
      await file.writeAsBytes(await pdf.save());

      await shareContent(
        files: [XFile(file.path)],
        subject: title.isEmpty ? null : title,
      );
    } catch (e) {
      lg.e('ArticleEditorScreen._exportPdf: $e');
      BotToastUtils.showError(t.article_editor_export_error);
    } finally {
      cancel();
    }
  }

  Future<void> _onNext() async {
    _flushToCubit();
    if ((!isDesktopPlatform && _cubit.state.title.trim().isEmpty) ||
        _cubit.state.content.trim().isEmpty) {
      BotToastUtils.showError(t.article_editor_empty_error);
      return;
    }
    await showAdaptiveModal<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(kDefaultPadding),
        ),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      builder: (modalContext) {
        final inDesktopModal = DesktopModalSurface.contains(modalContext);
        return DraggableScrollableSheet(
          initialChildSize: inDesktopModal ? 1 : 0.85,
          minChildSize: inDesktopModal ? 1 : 0.5,
          maxChildSize: inDesktopModal ? 1 : 0.95,
          expand: false,
          builder: (_, scrollController) => BlocProvider.value(
            value: _cubit,
            child: ArticlePublishSheet(
              onPublished: () => Navigator.of(context).pop(),
              scrollController: scrollController,
            ),
          ),
        );
      },
    );
    if (mounted && isDesktopPlatform) {
      _titleController.text = _cubit.state.title;
    }
  }

  void _showPreview() {
    _flushToCubit();
    showAdaptiveModal<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (_) =>
          BlocProvider.value(value: _cubit, child: const ArticlePreviewSheet()),
    );
  }

  void _openSecondReader() {
    if (!_cubit.canApplyEditorResult) return;
    _flushToCubit();
    showSecondReader(
      context,
      _cubit.state.content,
      owner: currentSigner?.getPublicKey(),
      isEditorActive: () => mounted && _cubit.canApplyEditorResult,
      onFixWithAi: (prefill) {
        if (!mounted || !_cubit.canApplyEditorResult) return;
        _askAiCubit.showChat();
        showAskAi(context, _askAiCubit, prefill: prefill);
      },
    );
  }

  void _openAskAi() {
    _flushToCubit();
    _askAiCubit.showChat();
    showAskAi(context, _askAiCubit);
  }

  void _deleteDraft() {
    showCupertinoCustomDialogue(
      context: context,
      useRootNavigator: !isDesktopPlatform,
      title: t.content_delete_draft_title,
      description: widget.article == null
          ? t.article_editor_delete_draft_desc
          : t.article_editor_discard_changes_desc,
      setDescriptionMaxLine: true,
      buttonText: t.content_delete_draft,
      buttonTextColor: Colors.red,
      onClicked: () {
        _debounce?.cancel();
        _cubit.deleteDraft();
        _setMarkdown(_cubit.state.content);
        _titleController.text = _cubit.state.title;
        _askAiCubit.clear();
        SecondReaderCubit.clearAllReactions();
        Navigator.of(context, rootNavigator: !isDesktopPlatform).pop();
      },
    );
  }

  /// One heading level, on the app's own font scale.
  ///
  /// Headings get breathing room above and none below, so a heading sits with
  /// the paragraph it introduces rather than floating between blocks.
  DefaultTextBlockStyle _headerStyle(ThemeData theme, TextStyle? source) =>
      DefaultTextBlockStyle(
        theme.textTheme.bodyLarge!.copyWith(
          fontSize: source?.fontSize,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
        HorizontalSpacing.zero,
        const VerticalSpacing(kDefaultPadding / 2, 0),
        VerticalSpacing.zero,
        null,
      );

  /// Inline code, on the app's theme.
  ///
  /// Quill's default hardcodes `Colors.grey.shade100` for the background, which
  /// is near-invisible on a light scaffold and glaring on a dark one. The
  /// primary colour at low alpha reads as a tint in either.
  ///
  /// The header1-6 overrides are not optional: [InlineCodeStyle] falls back to
  /// Quill's own defaults per heading level, so setting only `style` would
  /// leave inline code inside a heading unthemed.
  InlineCodeStyle _inlineCodeStyle(ThemeData theme) {
    final base = theme.textTheme.bodyLarge!.copyWith(
      fontFamily: 'monospace',
      color: theme.primaryColor,
    );
    final text = theme.textTheme;

    TextStyle sized(TextStyle? source) =>
        base.copyWith(fontSize: source?.fontSize, fontWeight: FontWeight.w600);

    return InlineCodeStyle(
      style: base,
      backgroundColor: theme.primaryColor.withValues(alpha: 0.08),
      radius: const Radius.circular(kDefaultPadding / 4),
      header1: sized(text.headlineLarge),
      header2: sized(text.headlineMedium),
      header3: sized(text.headlineSmall),
      header4: sized(text.titleLarge),
      header5: sized(text.titleMedium),
      header6: sized(text.titleSmall),
    );
  }

  /// Code blocks, on the app's theme.
  ///
  /// Quill's default hardcodes a `Colors.grey.shade50` background (effectively
  /// white on every theme) with `Colors.blue.shade900` text.
  DefaultTextBlockStyle _codeBlockStyle(ThemeData theme) =>
      DefaultTextBlockStyle(
        theme.textTheme.bodyMedium!.copyWith(height: 1.4),
        HorizontalSpacing.zero,
        const VerticalSpacing(kDefaultPadding / 2, kDefaultPadding / 2),
        VerticalSpacing.zero,
        BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(kDefaultPadding / 3),
          border: Border.all(color: theme.dividerColor, width: 0.5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return BlocProvider.value(
      value: _cubit,
      child: YakiGlassScaffold(
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: DesktopEditorViewport(
            builder: (editorHeight) => Column(
              children: [
                ArticleEditorHeader(
                  onClose: () => Navigator.of(context).pop(),
                  onNext: _onNext,
                  onPreview: _showPreview,
                ),
                if (!isDesktopPlatform)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: kDefaultPadding,
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: TextField(
                        controller: _titleController,
                        onChanged: _cubit.setTitle,
                        style: text.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 2,
                        minLines: 1,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: t.article_editor_title_placeholder,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: true,
                          fillColor: theme.scaffoldBackgroundColor,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: kDefaultPadding / 2,
                          ),
                          hintStyle: TextStyle(
                            fontSize: text.headlineSmall?.fontSize,
                            fontWeight: FontWeight.w800,
                            color: theme.highlightColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                _editorRegion(
                  editorHeight,
                  ColoredBox(
                    color: theme.scaffoldBackgroundColor,
                    child: QuillEditor.basic(
                      controller: _controller,
                      focusNode: _focusNode,
                      scrollController: _scrollController,
                      config: QuillEditorConfig(
                        placeholder: t.article_editor_body_placeholder,
                        embedBuilders: const [
                          QuillImageEmbedBuilder(),
                          QuillDividerEmbedBuilder(),
                          QuillLatexEmbedBuilder(),
                          QuillMentionEmbedBuilder(),
                          QuillTableEmbedBuilder(),
                        ],
                        // Tapping an equation or table reopens it for editing.
                        onTapUp: _onEditorTapUp,
                        padding: EdgeInsets.fromLTRB(
                          kDefaultPadding,
                          isDesktopPlatform
                              ? kDefaultPadding * 0.75
                              : kDefaultPadding / 2,
                          kDefaultPadding,
                          kDefaultPadding * 4,
                        ),
                        customStyles: DefaultStyles(
                          paragraph: DefaultTextBlockStyle(
                            text.bodyLarge!,
                            HorizontalSpacing.zero,
                            VerticalSpacing.zero,
                            VerticalSpacing.zero,
                            null,
                          ),
                          // All six levels, on the app's own scale: Quill only
                          // styles h1-h3 by default and leaves h4-h6 at its
                          // built-in sizes, which don't match the theme.
                          h1: _headerStyle(theme, text.headlineLarge),
                          h2: _headerStyle(theme, text.headlineMedium),
                          h3: _headerStyle(theme, text.headlineSmall),
                          h4: _headerStyle(theme, text.titleLarge),
                          h5: _headerStyle(theme, text.titleMedium),
                          h6: _headerStyle(theme, text.titleSmall),
                          placeHolder: DefaultTextBlockStyle(
                            text.bodyLarge!.copyWith(
                              color: theme.highlightColor,
                            ),
                            HorizontalSpacing.zero,
                            VerticalSpacing.zero,
                            VerticalSpacing.zero,
                            null,
                          ),
                          inlineCode: _inlineCodeStyle(theme),
                          code: _codeBlockStyle(theme),
                        ),
                        onLaunchUrl: (url) => openWebPage(url: url),
                      ),
                    ),
                  ),
                ),
                AiToolbarSection(
                  controller: _controller,
                  onSecondReader: _openSecondReader,
                  onPreview: _showPreview,
                  expanded: _showArticleTools,
                  onToggleExpanded: () =>
                      setState(() => _showArticleTools = !_showArticleTools),
                  onAskAi: _openAskAi,
                  onDeleteDraft: _deleteDraft,
                  onFormatted: _flushToCubit,
                  onTagUser: _insertMention,
                  onInsertImage: _insertImage,
                  onInsertMath: _insertMath,
                  onInsertTable: _insertTable,
                  onInsertSeparator: _insertSeparator,
                  onExportPdf: _exportPdf,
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
