// ignore_for_file: unused_element_parameter

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/models/metadata.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:override_text_scale_factor/override_text_scale_factor.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../common/common_regex.dart';
import '../../../common/functions/diverse_functions.dart';
import '../../../common/linkify/linkifiers.dart';
import '../../../common/media_handler/media_handler.dart';
import '../../../models/detailed_note_model.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../gallery_view/gallery_view.dart';
import '../app_icon.dart';
import '../common_thumbnail.dart';
import '../custom_icon_buttons.dart';
import '../data_providers.dart';
import '../link_previewer.dart';
import '../parsed_media_container.dart';
import '../profile_picture.dart';
import 'url_type_checker.dart';

typedef LinkCallback = void Function(LinkableElement link);

/// Ported ContentRenderer for yaki_pro.
///
/// Handles: plain text · @mentions (UserSchemeElement) · #hashtags (TagElement)
/// · relay links (RelayElement) · images/video/audio (MediaContainer) ·
/// Lightning invoices (InvoiceElement) · other URLs (LinkPreviewer/text).
///
/// Stripped from mobile-app: embedded note widgets, zap/poll containers,
/// smart widgets, youtube embeds, nostr-indexer URL rewriting — these depend
/// on screens that don't exist in yaki_pro.
class ContentRenderer extends HookWidget {
  const ContentRenderer({
    super.key,
    required this.text,
    this.linkifiers = defaultLinkifiers,
    this.onOpen,
    this.onClicked,
    this.options = const LinkifyOptions(),
    this.style,
    this.linkStyle,
    this.textAlign = TextAlign.start,
    this.textDirection,
    this.maxLines,
    this.minLines,
    this.overflow = TextOverflow.clip,
    this.softWrap = true,
    this.strutStyle,
    this.locale,
    this.scrollPhysics,
    this.textWidthBasis = TextWidthBasis.parent,
    this.textHeightBehavior,
    this.isScreenshot,
    this.disableNoteParsing,
    this.disableUrlParsing,
    this.inverseNoteColor,
    this.hideMedia,
  });

  final String text;
  final List<Linkifier> linkifiers;
  final LinkCallback? onOpen;
  final VoidCallback? onClicked;
  final LinkifyOptions options;
  final TextStyle? style;
  final TextStyle? linkStyle;
  final TextAlign textAlign;
  final TextDirection? textDirection;
  final int? maxLines;
  final int? minLines;
  final TextOverflow? overflow;
  final bool softWrap;
  final StrutStyle? strutStyle;
  final Locale? locale;
  final ScrollPhysics? scrollPhysics;
  final TextWidthBasis textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final bool? isScreenshot;
  final bool? disableNoteParsing;
  final bool? disableUrlParsing;
  final bool? inverseNoteColor;
  final bool? hideMedia;

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();

    final trimmed = text.trim();

    final elements = useMemoized(() => _getLinkifyElements(trimmed), [trimmed]);

    if (elements.isEmpty) return _buildEmptyContent(context);

    final instantUrlTypes = useMemoized(
      () => UrlTypeChecker.getInstantUrlTypes(elements, disableUrlParsing),
      [trimmed, disableUrlParsing],
    );

    final urlTypesFuture = useMemoized(
      () => UrlTypeChecker.getUrlTypesAsync(
        elements,
        instantUrlTypes,
        disableUrlParsing,
      ),
      [trimmed, disableUrlParsing],
    );

    final resolvedUrlTypes = useState(instantUrlTypes);

    useEffect(() {
      resolvedUrlTypes.value = instantUrlTypes;
      return null;
    }, [instantUrlTypes]);

    useEffect(() {
      var cancelled = false;
      urlTypesFuture.then((result) {
        if (!cancelled && !_mapsEqual(result, resolvedUrlTypes.value)) {
          resolvedUrlTypes.value = result;
        }
      });
      return () {
        cancelled = true;
      };
    }, [urlTypesFuture]);

    final textSpan = useMemoized(
      () => _buildMainTextSpan(
        elements,
        resolvedUrlTypes.value,
        context,
        scrollPhysics,
      ),
      [trimmed, resolvedUrlTypes.value, Theme.of(context)],
    );

    return _OptimizedSelectableText(
      textSpan: textSpan,
      textAlign: textAlign,
      textDirection: textDirection,
      maxLines: maxLines,
      minLines: minLines,
      strutStyle: strutStyle,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      onTap: onClicked,
      scrollPhysics: scrollPhysics,
    );
  }

  List<LinkifyElement> _getLinkifyElements(String content) {
    try {
      return linkify(
        content,
        options: options,
        linkifiers: linkifiers,
      ).where((e) => e.text.isNotEmpty).toList();
    } catch (e) {
      return [TextElement(content)];
    }
  }

  Widget _buildEmptyContent(BuildContext context) {
    return Text('', style: style ?? Theme.of(context).textTheme.bodyMedium);
  }

  TextSpan _buildMainTextSpan(
    List<LinkifyElement> elements,
    Map<int, UrlType> urlTypes,
    BuildContext context,
    ScrollPhysics? scrollPhysics,
  ) {
    return TextSpan(
      children: _buildSpanChildren(elements, urlTypes, context, scrollPhysics),
    );
  }

  List<InlineSpan> _buildSpanChildren(
    List<LinkifyElement> elements,
    Map<int, UrlType> urlTypes,
    BuildContext context,
    ScrollPhysics? scrollPhysics,
  ) {
    if (elements.isEmpty) return [_buildNoContentSpan(context)];

    final filteredData = _FilteredElementsData.fromElements(elements, urlTypes);
    final indexToGroup = _buildIndexToGroupMap(filteredData.urlTypes);
    final spans = <InlineSpan>[];

    for (int i = 0; i < filteredData.elements.length; i++) {
      final element = filteredData.elements[i];

      if (element is LinkableElement) {
        final mediaGroup = indexToGroup[i];
        if (mediaGroup != null && mediaGroup.keys.first == i) {
          _addMediaContainer(mediaGroup, filteredData.elements, spans, i);
        } else if (mediaGroup == null) {
          _addOptimizedSpecializedWidget(
            element,
            filteredData.urlTypes,
            i,
            spans,
            context,
            scrollPhysics,
          );
        }
      } else {
        spans.add(_buildTextSpan(element.text, context));
      }
    }

    return spans;
  }

  Map<int, Map<int, UrlType>> _buildIndexToGroupMap(
    Map<int, UrlType> urlTypes,
  ) {
    final groups = _groupConsecutiveMedia(urlTypes);
    final result = <int, Map<int, UrlType>>{};
    for (final group in groups) {
      for (final index in group.keys) {
        result[index] = group;
      }
    }
    return result;
  }

  void _addMediaContainer(
    Map<int, UrlType> mediaGroup,
    List<LinkifyElement> elements,
    List<InlineSpan> spans,
    int index,
  ) {
    final mediaEntries = <MapEntry<String, UrlType>>[];
    for (final entry in mediaGroup.entries) {
      final element = elements[entry.key] as LinkableElement;
      final url = UrlTypeChecker.getElementUrl(element);
      mediaEntries.add(MapEntry(url, entry.value));
    }

    _addNewlineIfNeeded(spans, elements, index);
    spans.add(
      WidgetSpan(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: kDefaultPadding / 4),
          child: MediaContainer(
            media: mediaEntries,
            hideMedia: hideMedia ?? false,
            invertColor: inverseNoteColor ?? false,
          ),
        ),
      ),
    );
    _addTrailingNewlineIfNeeded(spans, elements, index);
  }

  void _addOptimizedSpecializedWidget(
    LinkableElement element,
    Map<int, UrlType> urlTypes,
    int index,
    List<InlineSpan> spans,
    BuildContext context,
    ScrollPhysics? scrollPhysics,
  ) {
    if (element is InvoiceElement) {
      spans.add(_buildOptimizedInvoiceWidget(element: element));
    } else if (element is RelayElement) {
      spans.add(_buildOptimizedRelayWidget(element: element));
    } else if (element is UserSchemeElement) {
      spans.add(_buildOptimizedMetadataWidget(element: element));
    } else if (element is ZapPollElement) {
      spans.add(
        _buildOptimizedNoteSchemeSpan(element: element, context: context),
      );
    } else if (element is NoteElement) {
      spans.add(
        _buildOptimizedNoteWidget(
          element: element,
          context: context,
          scrollPhysics: scrollPhysics,
        ),
      );
    } else if (element is ArtCurSchemeElement) {
      spans.add(
        _buildOptimizedArtCurWidget(
          element: element,
          index: index,
          urlTypes: urlTypes,
          context: context,
        ),
      );
    } else if (element is Neventlement) {
      spans.add(
        _buildOptimizedNeventWidget(
          element: element,
          index: index,
          urlTypes: urlTypes,
          context: context,
        ),
      );
    } else if (element is TagElement) {
      spans.add(_buildOptimizedTagSpan(element: element));
    } else {
      spans.add(_buildOptimizedUrlWidget(element: element, context: context));
    }
  }

  InlineSpan _buildOptimizedNoteWidget({
    required NoteElement element,
    required BuildContext context,
    ScrollPhysics? scrollPhysics,
  }) {
    final noteId = element.url;
    return disableNoteParsing != null
        ? _buildDefaultTextSpan(element, context)
        : WidgetSpan(
            child: OverrideTextScaleFactor(
              key: ValueKey('note_$noteId'),
              child: SingleEventProvider(
                id: noteId,
                isReplaceable: false,
                child: (event) => _buildNote(
                  event: event,
                  context: context,
                  text: noteId,
                  scrollPhysics: scrollPhysics,
                ),
              ),
            ),
          );
  }

  Widget _buildNote({
    Event? event,
    required String text,
    required BuildContext context,
    DetailedNoteModel? model,
    ScrollPhysics? scrollPhysics,
  }) {
    if (event == null && model == null) {
      return _unsupportedEventContainer(context, text, true, isNote: true);
    }
    final note = model ?? DetailedNoteModel.fromEvent(event!);
    return NoteContainer(
      note: note,
      inverseNoteColor: inverseNoteColor,
      vMargin: kDefaultPadding / 4,
      disableVisualParsing: true,
      scrollPhysics: scrollPhysics,
    );
  }

  InlineSpan _buildOptimizedNeventWidget({
    required Neventlement element,
    required int index,
    required Map<int, UrlType> urlTypes,
    required BuildContext context,
  }) {
    if (element.url.isEmpty) return _buildDefaultTextSpan(element, context);
    return WidgetSpan(
      child: OverrideTextScaleFactor(
        child: _OptimizedNeventWidget(
          key: ValueKey('nevent_${element.text}'),
          element: element,
          contentRenderer: this,
        ),
      ),
    );
  }

  InlineSpan _buildOptimizedArtCurWidget({
    required ArtCurSchemeElement element,
    required int index,
    required Map<int, UrlType> urlTypes,
    required BuildContext context,
  }) {
    if (element.url.isEmpty) return _buildDefaultTextSpan(element, context);
    return WidgetSpan(
      child: OverrideTextScaleFactor(
        child: SingleEventProvider(
          key: ValueKey('artcur_${element.url}'),
          id: element.url,
          isReplaceable: true,
          child: (event) => getBaseEventWidget(
            event: event,
            text: element.text,
            context: context,
            isEventSupported: element.kind != 'unknown',
          ),
        ),
      ),
    );
  }

  Widget getBaseEventWidget({
    required String text,
    required BuildContext context,
    Event? event,
    bool isMuted = false,
    bool isEventSupported = true,
    Widget? noModelWidget,
  }) {
    final model = getBaseEventModel(event);

    if (model == null) {
      return noModelWidget ??
          _unsupportedEventContainer(context, text, isEventSupported);
    }

    if (model is DetailedNoteModel) {
      return _buildNote(text: text, context: context, model: model);
    }

    return ParsedMediaContainer(baseEventModel: model);
  }

  Container _unsupportedEventContainer(
    BuildContext context,
    String text,
    bool isEventSupported, {
    bool isNote = false,
  }) {
    final textWidget = Text(
      isEventSupported ? t.content_loading : t.content_unsupported_kind,
      style: Theme.of(
        context,
      ).textTheme.labelLarge!.copyWith(color: Theme.of(context).highlightColor),
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        color: Theme.of(context).cardColor,
        border: Border.all(width: 0.5, color: Theme.of(context).dividerColor),
      ),
      padding: const EdgeInsets.all(kDefaultPadding / 2),
      margin: const EdgeInsets.symmetric(vertical: kDefaultPadding / 4),
      child: Row(
        spacing: kDefaultPadding / 4,
        children: [
          if (isEventSupported)
            Expanded(
              child: Row(
                children: [
                  Flexible(child: textWidget),
                  const SizedBox(width: kDefaultPadding / 2),
                  SpinKitCircle(
                    color: Theme.of(context).highlightColor,
                    size: 15,
                  ),
                ],
              ),
            )
          else
            Expanded(child: textWidget),
          CustomIconButton(
            onClicked: () {
              Clipboard.setData(ClipboardData(text: text));
              BotToastUtils.showSuccess(t.content_id_copied);
            },
            icon: FeatureIcons.copy,
            size: 15,
            backgroundColor: kTransparent,
            vd: -4,
          ),
          if (!isEventSupported)
            CustomIconButton(
              onClicked: () => openWebPage(url: 'https://njump.me/$text'),
              icon: FeatureIcons.shareGlobal,
              size: 15,
              backgroundColor: kTransparent,
              vd: -4,
            ),
        ],
      ),
    );
  }

  TextSpan _buildDefaultTextSpan(
    LinkableElement element,
    BuildContext context, {
    String? text,
  }) {
    return TextSpan(
      text: text ?? element.text,
      recognizer: TapGestureRecognizer()..onTap = () => onOpen?.call(element),
      style: linkStyle ?? Theme.of(context).textTheme.bodyMedium,
    );
  }

  WidgetSpan _buildOptimizedInvoiceWidget({required InvoiceElement element}) {
    return WidgetSpan(
      child: OverrideTextScaleFactor(
        child: _InvoiceContainer(
          key: ValueKey('invoice_${element.url}'),
          invoice: element.url,
          inverseNoteColor: inverseNoteColor,
        ),
      ),
    );
  }

  WidgetSpan _buildOptimizedRelayWidget({required RelayElement element}) {
    return WidgetSpan(
      child: _RelayContainer(
        relay: element.url,
        onOpen: () => onOpen?.call(element),
        linkStyle: linkStyle,
      ),
    );
  }

  WidgetSpan _buildOptimizedMetadataWidget({
    required UserSchemeElement element,
  }) {
    return WidgetSpan(
      child: MetadataProvider(
        key: ValueKey('metadata_${element.url}'),
        pubkey: element.url,
        child: (metadata, nip05) => OptimizedMetadataContainer(
          metadata: metadata,
          onOpen: () => onOpen?.call(element),
          linkStyle: linkStyle,
        ),
      ),
    );
  }

  WidgetSpan _buildOptimizedTagSpan({required TagElement element}) {
    return WidgetSpan(
      child: _TagContainer(
        tag: element.text,
        onOpen: () => onOpen?.call(element),
        linkStyle: linkStyle,
      ),
    );
  }

  TextSpan _buildOptimizedNoteSchemeSpan({
    required LinkableElement element,
    required BuildContext context,
  }) {
    return TextSpan(
      text: element.text,
      style:
          linkStyle ??
          Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).primaryColor,
          ),
      recognizer: TapGestureRecognizer()..onTap = () => onOpen?.call(element),
    );
  }

  InlineSpan _buildOptimizedUrlWidget({
    required LinkableElement element,
    required BuildContext context,
  }) {
    final url = UrlTypeChecker.getElementUrl(element);

    if (!urlRegExp.hasMatch(url) ||
        (disableUrlParsing != null && disableUrlParsing!)) {
      return TextSpan(
        text: element.text,
        style: linkStyle,
        recognizer: TapGestureRecognizer()..onTap = () => onOpen?.call(element),
      );
    }

    if (audioUrlRegex.hasMatch(url)) {
      return WidgetSpan(
        child: AudioDisplayer(
          key: ValueKey('audio_$url'),
          url: url,
          inverseNoteColor: inverseNoteColor,
        ),
      );
    }

    return WidgetSpan(
      child: LinkPreviewer(
        key: ValueKey('url_$url'),
        url: url,
        onOpen: () =>
            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        urlType: UrlType.text,
        checkType: true,
        disableUrlParsing: disableUrlParsing,
      ),
    );
  }

  TextSpan _buildTextSpan(String text, BuildContext context) {
    return TextSpan(
      text: text,
      style: style ?? Theme.of(context).textTheme.bodyMedium,
    );
  }

  TextSpan _buildNoContentSpan(BuildContext context) {
    return TextSpan(
      text: '',
      style: style ?? Theme.of(context).textTheme.bodyMedium,
    );
  }

  void _addNewlineIfNeeded(
    List<InlineSpan> spans,
    List<LinkifyElement> elements,
    int index,
  ) {
    if (index != 0 && !elements[index - 1].text.endsWith('\n')) {
      spans.add(const TextSpan(text: '\n'));
    }
  }

  void _addTrailingNewlineIfNeeded(
    List<InlineSpan> spans,
    List<LinkifyElement> elements,
    int index,
  ) {
    if (!elements[index].text.endsWith('\n') &&
        index + 1 <= elements.length - 1) {
      final nextText = elements[index + 1].text;
      if (!newLineRegex.hasMatch(nextText)) {
        spans.add(const TextSpan(text: '\n'));
      }
    }
  }

  bool _mapsEqual(Map<int, UrlType> a, Map<int, UrlType> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }
}

/// Optimized tappable text widget
class _OptimizedTappableText extends StatefulWidget {
  const _OptimizedTappableText({
    required this.text,
    required this.onTap,
    this.style,
  });

  final String text;
  final VoidCallback onTap;
  final TextStyle? style;

  @override
  State<_OptimizedTappableText> createState() => _OptimizedTappableTextState();
}

class _OptimizedTappableTextState extends State<_OptimizedTappableText> {
  late final TapGestureRecognizer _recognizer;

  @override
  void initState() {
    super.initState();
    _recognizer = TapGestureRecognizer()..onTap = widget.onTap;
  }

  @override
  void dispose() {
    _recognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        text: widget.text,
        style: widget.style,
        recognizer: _recognizer,
      ),
    );
  }
}

// ── SelectableText wrapper ────────────────────────────────────────────────────

class _OptimizedSelectableText extends StatefulWidget {
  const _OptimizedSelectableText({
    required this.textSpan,
    this.textAlign = TextAlign.start,
    this.textDirection,
    this.maxLines,
    this.minLines,
    this.strutStyle,
    this.textWidthBasis = TextWidthBasis.parent,
    this.textHeightBehavior,
    this.onTap,
    this.scrollPhysics,
  });

  final TextSpan textSpan;
  final TextAlign textAlign;
  final TextDirection? textDirection;
  final int? maxLines;
  final int? minLines;
  final StrutStyle? strutStyle;
  final TextWidthBasis textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final VoidCallback? onTap;
  final ScrollPhysics? scrollPhysics;

  @override
  State<_OptimizedSelectableText> createState() =>
      _OptimizedSelectableTextState();
}

class _OptimizedSelectableTextState extends State<_OptimizedSelectableText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    _extractRecognizers(widget.textSpan);
  }

  @override
  void didUpdateWidget(_OptimizedSelectableText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.textSpan != widget.textSpan) {
      _disposeRecognizers();
      _extractRecognizers(widget.textSpan);
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _extractRecognizers(InlineSpan span) {
    if (span is TextSpan) {
      if (span.recognizer is TapGestureRecognizer) {
        _recognizers.add(span.recognizer! as TapGestureRecognizer);
      }
      span.children?.forEach(_extractRecognizers);
    }
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    return SelectableText.rich(
      widget.textSpan,
      textAlign: widget.textAlign,
      textDirection: widget.textDirection,
      maxLines: widget.maxLines,
      minLines: widget.minLines,
      strutStyle: widget.strutStyle,
      textWidthBasis: widget.textWidthBasis,
      textHeightBehavior: widget.textHeightBehavior,
      onTap: widget.onTap,
      scrollPhysics: widget.scrollPhysics,
    );
  }
}

// ── Tag chip ──────────────────────────────────────────────────────────────────

class _TagContainer extends StatelessWidget {
  const _TagContainer({
    required this.tag,
    required this.onOpen,
    this.linkStyle,
  });

  final String tag;
  final VoidCallback onOpen;
  final TextStyle? linkStyle;

  @override
  Widget build(BuildContext context) {
    return OverrideTextScaleFactor(
      child: GestureDetector(
        onTap: onOpen,
        behavior: HitTestBehavior.translucent,
        child: Container(
          decoration: BoxDecoration(
            color: kNavyBlue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(kDefaultPadding / 3),
            border: Border.all(
              width: 0.5,
              color: kNavyBlue.withValues(alpha: 0.2),
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: kDefaultPadding / 4,
            vertical: 2,
          ),
          child: Text(
            tag,
            style: (linkStyle ?? Theme.of(context).textTheme.bodyMedium)
                ?.copyWith(color: kNavyBlue),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

// ── Relay chip ────────────────────────────────────────────────────────────────

class _RelayContainer extends StatelessWidget {
  const _RelayContainer({
    required this.relay,
    required this.onOpen,
    this.linkStyle,
  });

  final String relay;
  final VoidCallback onOpen;
  final TextStyle? linkStyle;

  @override
  Widget build(BuildContext context) {
    return OverrideTextScaleFactor(
      child: GestureDetector(
        onTap: onOpen,
        behavior: HitTestBehavior.translucent,
        child: Container(
          decoration: BoxDecoration(
            color: kGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(kDefaultPadding / 3),
            border: Border.all(
              width: 0.5,
              color: kGreen.withValues(alpha: 0.2),
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: kDefaultPadding / 4,
            vertical: 2,
          ),
          child: Text(
            relay,
            style: (linkStyle ?? Theme.of(context).textTheme.bodyMedium)
                ?.copyWith(color: kGreen),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

// ── OptimizedMetadataContainer ────────────────────────────────────────────────

class OptimizedMetadataContainer extends StatelessWidget {
  const OptimizedMetadataContainer({
    super.key,
    required this.metadata,
    required this.onOpen,
    this.linkStyle,
  });

  final Metadata metadata;
  final VoidCallback onOpen;
  final TextStyle? linkStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = metadata.getName();

    return OverrideTextScaleFactor(
      child: GestureDetector(
        onTap: onOpen,
        behavior: HitTestBehavior.translucent,
        child: Container(
          decoration: BoxDecoration(
            color: theme.primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(kDefaultPadding / 3),
            border: Border.all(
              width: 0.5,
              color: theme.primaryColor.withValues(alpha: 0.2),
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: kDefaultPadding / 4,
            vertical: 2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ProfilePicture3(
                size: 16,
                pubkey: metadata.pubkey,
                image: metadata.picture,
                padding: 0,
                strokeWidth: 0,
                strokeColor: kTransparent,
                onClicked: onOpen,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  '@$name',
                  style: (linkStyle ?? theme.textTheme.bodyMedium)?.copyWith(
                    color: theme.primaryColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Invoice container ─────────────────────────────────────────────────────────

class _InvoiceContainer extends StatelessWidget {
  const _InvoiceContainer({
    super.key,
    required this.invoice,
    this.inverseNoteColor,
  });

  final String invoice;
  final bool? inverseNoteColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final amount = getlnbcValue(invoice).toInt();
    final bg = inverseNoteColor != null
        ? theme.scaffoldBackgroundColor
        : theme.cardColor;

    if (amount == -1) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(kDefaultPadding / 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          color: bg,
        ),
        child: Text(t.invoice_invalid, style: theme.textTheme.labelLarge),
      );
    }

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding / 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        color: bg,
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Row(
        children: [
          AppIcon(LucideIcons.zap, color: theme.primaryColor, size: 20),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.invoice_label, style: theme.textTheme.labelLarge),
                Text(
                  '$amount SATS',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.primaryColor,
                  ),
                ),
              ],
            ),
          ),
          CustomIconButton(
            onClicked: () {
              Clipboard.setData(ClipboardData(text: invoice));
              BotToastUtils.showSuccess(t.invoice_copied);
            },
            icon: FeatureIcons.copy,
            size: 17,
            backgroundColor: kTransparent,
          ),
        ],
      ),
    );
  }
}

// ── Media container ───────────────────────────────────────────────────────────

class MediaContainer extends HookWidget {
  const MediaContainer({
    super.key,
    required this.media,
    required this.hideMedia,
    required this.invertColor,
  });

  final List<MapEntry<String, UrlType>> media;
  final bool hideMedia;
  final bool invertColor;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();

    return RepaintBoundary(
      child: media.length > 1
          ? GalleryImageView(
              media: {for (final e in media) e.key: e.value},
              seperatorColor: Theme.of(context).scaffoldBackgroundColor,
              width: MediaQuery.of(context).size.width,
              onDownload: MediaUtils.shareImage,
              height: 180,
              isHidden: hideMedia,
              invertColor: invertColor,
            )
          : _buildSingleMedia(context),
    );
  }

  Widget _buildSingleMedia(BuildContext context) {
    final item = media.first;
    return item.value == UrlType.image
        ? GestureDetector(
            onTap: () => openGallery(
              source: MapEntry(item.key, UrlType.image),
              context: context,
              index: 0,
            ),
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).dividerColor,
                  width: 0.5,
                ),
                borderRadius: BorderRadius.circular(kDefaultPadding / 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(kDefaultPadding / 2),
                child: CommonThumbnail(
                  image: item.key,
                  height: 0,
                  radius: kDefaultPadding / 2,
                  useDefaultNoMedia: false,
                  compressImage: true,
                ),
              ),
            ),
          )
        : CustomVideoPlayer(
            link: item.key,
            removePadding: false,
            autoPlay: false,
          );
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────────

List<Map<int, UrlType>> _groupConsecutiveMedia(Map<int, UrlType> data) {
  final mediaTypes =
      data.entries
          .where((e) => e.value == UrlType.image || e.value == UrlType.video)
          .toList()
        ..sort((a, b) => a.key.compareTo(b.key));

  if (mediaTypes.isEmpty) return [];

  final result = <Map<int, UrlType>>[];
  var currentGroup = <int, UrlType>{};
  int? previousIndex;

  for (final entry in mediaTypes) {
    if (previousIndex == null || entry.key - previousIndex == 1) {
      currentGroup[entry.key] = entry.value;
    } else {
      if (currentGroup.isNotEmpty) result.add(Map.from(currentGroup));
      currentGroup = {entry.key: entry.value};
    }
    previousIndex = entry.key;
  }

  if (currentGroup.isNotEmpty) result.add(currentGroup);
  return result;
}

// ── NoteContainer ─────────────────────────────────────────────────────────────

class NoteContainer extends StatelessWidget {
  const NoteContainer({
    super.key,
    required this.note,
    this.inverseNoteColor,
    this.disableVisualParsing,
    this.vMargin,
    this.hMargin,
    this.scrollPhysics,
  });

  final DetailedNoteModel note;
  final bool? inverseNoteColor;
  final bool? disableVisualParsing;
  final double? vMargin;
  final double? hMargin;
  final ScrollPhysics? scrollPhysics;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2,
        vertical: kDefaultPadding / 2,
      ),
      margin: EdgeInsets.symmetric(
        vertical: vMargin ?? 0,
        horizontal: hMargin ?? 0,
      ),
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kDefaultPadding / 1.5),
        color: inverseNoteColor != null
            ? Theme.of(context).scaffoldBackgroundColor
            : Theme.of(context).cardColor,
        border: Border.all(color: Theme.of(context).dividerColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfileInfoHeader(createdAt: note.createdAt, pubkey: note.pubkey),
          const SizedBox(height: kDefaultPadding / 4),
          OverrideTextScaleFactor(
            child: ContentRenderer(
              text: note.content,
              disableNoteParsing: disableVisualParsing,
              scrollPhysics: scrollPhysics,
            ),
          ),
        ],
      ),
    );
  }
}

// ── ProfileInfoHeader ─────────────────────────────────────────────────────────

class ProfileInfoHeader extends StatelessWidget {
  const ProfileInfoHeader({
    super.key,
    required this.pubkey,
    required this.createdAt,
  });

  final String pubkey;
  final DateTime createdAt;

  @override
  Widget build(BuildContext context) {
    return MetadataProvider(
      key: ValueKey(pubkey),
      pubkey: pubkey,
      child: (metadata, isNip05Valid) {
        return Row(
          children: [
            ProfilePicture2(
              image: metadata.picture,
              pubkey: metadata.pubkey,
              size: 20,
              padding: 0,
              strokeWidth: 0,
              strokeColor: kTransparent,
              onClicked: () {},
            ),
            const SizedBox(width: kDefaultPadding / 4),
            _buildContent(context, metadata, isNip05Valid),
          ],
        );
      },
    );
  }

  Expanded _buildContent(
    BuildContext context,
    Metadata metadata,
    bool isNip05Valid,
  ) {
    final theme = Theme.of(context);
    return Expanded(
      child: Row(
        children: [
          Flexible(
            child: Text(
              metadata.getName(),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.primaryColorDark,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isNip05Valid) ...[
            const SizedBox(width: kDefaultPadding / 4),
            AppIcon(FeatureIcons.verified, size: 15, color: theme.primaryColor),
          ],
          const SizedBox(width: kDefaultPadding / 4),
          Text(
            dateFormat2.format(createdAt),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.highlightColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ── _OptimizedNeventWidget ────────────────────────────────────────────────────

class _OptimizedNeventWidget extends HookWidget {
  const _OptimizedNeventWidget({
    super.key,
    required this.element,
    required this.contentRenderer,
  });

  final Neventlement element;
  final ContentRenderer contentRenderer;

  @override
  Widget build(BuildContext context) {
    final entity = useMemoized(
      () => Nip19.decodeShareableEntity(element.text),
      [element.text],
    );
    final id = entity['special'];
    final kind = entity['kind'];

    return SingleEventProvider(
      id: id,
      isReplaceable: isReplaceable(kind),
      child: (event) => contentRenderer.getBaseEventWidget(
        event: event,
        text: element.text,
        context: context,
      ),
    );
  }
}

// ── _FilteredElementsData ─────────────────────────────────────────────────────

class _FilteredElementsData {
  _FilteredElementsData(this.elements, this.urlTypes);

  factory _FilteredElementsData.fromElements(
    List<LinkifyElement> originalElements,
    Map<int, UrlType> originalTypes,
  ) {
    final filteredElements = List<LinkifyElement>.from(originalElements);
    final newTypes = Map<int, UrlType>.from(originalTypes);

    for (int i = filteredElements.length - 1; i >= 0; i--) {
      final element = filteredElements[i];
      if (element is! LinkableElement && _shouldRemove(element, newTypes, i)) {
        filteredElements.removeAt(i);
        _adjustIndices(newTypes, i);
      }
    }

    return _FilteredElementsData(filteredElements, newTypes);
  }

  final List<LinkifyElement> elements;
  final Map<int, UrlType> urlTypes;

  static bool _shouldRemove(
    LinkifyElement element,
    Map<int, UrlType> types,
    int i,
  ) {
    final trimmed = element.text.trim();
    if (trimmed.isEmpty || trimmed == '\n' || trimmed == '\n\n') {
      final prev = types[i - 1];
      final next = types[i + 1];
      return (prev == UrlType.image || prev == UrlType.video) &&
          (next == UrlType.image || next == UrlType.video);
    }
    return false;
  }

  static void _adjustIndices(Map<int, UrlType> types, int removed) {
    final keys = types.keys.where((k) => k > removed).toList();
    for (final k in keys) {
      types[k - 1] = types[k]!;
      types.remove(k);
    }
  }
}
