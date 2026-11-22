import '../../../utils/theme/no_hover_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../widgets/custom_icon_buttons.dart';

class AiToolbarSection extends StatelessWidget {
  const AiToolbarSection({
    super.key,
    required this.controller,
    required this.onSecondReader,
    required this.onPreview,
    required this.expanded,
    required this.onToggleExpanded,
    required this.onAskAi,
    required this.onDeleteDraft,
    required this.onFormatted,
    required this.onTagUser,
    required this.onInsertImage,
    required this.onInsertMath,
    required this.onInsertTable,
    required this.onInsertSeparator,
    required this.onExportPdf,
  });

  final QuillController controller;
  final VoidCallback onSecondReader;
  final VoidCallback onPreview;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final VoidCallback onAskAi;
  final VoidCallback onDeleteDraft;

  /// Pushes a formatting change to the cubit — see [_HeadingPicker.onFormatted].
  final VoidCallback onFormatted;
  final VoidCallback onTagUser;
  final VoidCallback onInsertImage;
  final VoidCallback onInsertMath;
  final VoidCallback onInsertTable;
  final VoidCallback onInsertSeparator;
  final VoidCallback onExportPdf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Quill's own toolbar: this is what makes it a WYSIWYG editor rather
        // than a styled text box — the user formats via buttons, never by
        // typing markdown syntax.
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kDefaultPadding / 2,
            0,
            kDefaultPadding / 2,
            kDefaultPadding / 2,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border.all(color: theme.dividerColor, width: 0.5),
              borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(kDefaultPadding / 2),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: QuillSimpleToolbar(
                        controller: controller,
                        // Everything hidden below has no markdown equivalent,
                        // so it would be silently dropped on save — a user
                        // colouring text would watch it vanish on reload.
                        // Underline is hidden for the same reason: Quill emits
                        // <u>, which would leak raw HTML into the article.
                        config: QuillSimpleToolbarConfig(
                          // Every visible button gets a Lucide icon, matching
                          // the rest of the app.
                          buttonOptions: QuillSimpleToolbarButtonOptions(
                            // base is shared by every button, so the active
                            // state is defined once here rather than per icon.
                            base: QuillToolbarBaseButtonOptions(
                              iconTheme: QuillIconTheme(
                                iconButtonSelectedData: IconButtonData(
                                  color: Colors.white,
                                  style: IconButton.styleFrom(
                                    backgroundColor: theme.primaryColor,
                                  ),
                                ),
                              ),
                            ),
                            undoHistory: const QuillToolbarHistoryButtonOptions(
                              iconData: LucideIcons.undo2,
                            ),
                            redoHistory: const QuillToolbarHistoryButtonOptions(
                              iconData: LucideIcons.redo2,
                            ),
                            bold: const QuillToolbarToggleStyleButtonOptions(
                              iconData: LucideIcons.bold,
                            ),
                            italic: const QuillToolbarToggleStyleButtonOptions(
                              iconData: LucideIcons.italic,
                            ),
                            strikeThrough:
                                const QuillToolbarToggleStyleButtonOptions(
                                  iconData: LucideIcons.strikethrough,
                                ),
                            inlineCode:
                                const QuillToolbarToggleStyleButtonOptions(
                                  iconData: LucideIcons.code,
                                ),
                            listNumbers:
                                const QuillToolbarToggleStyleButtonOptions(
                                  iconData: LucideIcons.listOrdered,
                                ),
                            listBullets:
                                const QuillToolbarToggleStyleButtonOptions(
                                  iconData: LucideIcons.list,
                                ),
                            toggleCheckList:
                                const QuillToolbarToggleCheckListButtonOptions(
                                  iconData: LucideIcons.listChecks,
                                ),
                            codeBlock:
                                const QuillToolbarToggleStyleButtonOptions(
                                  iconData: LucideIcons.squareCode,
                                ),
                            quote: const QuillToolbarToggleStyleButtonOptions(
                              iconData: LucideIcons.quote,
                            ),
                            linkStyle: const QuillToolbarLinkStyleButtonOptions(
                              iconData: LucideIcons.link,
                            ),
                          ),

                          // Replaced by _HeadingPicker, which shows icons and
                          // expands in place instead of opening a vertical
                          // menu of text labels.
                          showHeaderStyle: false,
                          showUndo: !isDesktopPlatform || expanded,
                          showRedo: !isDesktopPlatform || expanded,
                          multiRowsDisplay: false,
                          showFontFamily: false,
                          showFontSize: false,
                          showBackgroundColorButton: false,
                          showColorButton: false,
                          showSubscript: false,
                          showSuperscript: false,
                          showSearchButton: false,
                          showClearFormat: false,
                          showIndent: false,
                          showUnderLineButton: false,
                          color: kTransparent,
                          // The remaining actions, which Quill has no native
                          // format for.
                          customButtons: [
                            QuillToolbarCustomButtonOptions(
                              // Typed dynamic deliberately: the toolbar's
                              // options resolver erases the generics, and a
                              // closure inferred from the declared types fails
                              // the runtime cast. The analyzer does not catch
                              // it — it is a crash on first tap.
                              // ignore: unnecessary_underscores
                              childBuilder: (dynamic _, dynamic __) =>
                                  _HeadingPicker(
                                    controller: controller,
                                    onFormatted: onFormatted,
                                  ),
                            ),
                            if (!isDesktopPlatform || expanded)
                              QuillToolbarCustomButtonOptions(
                                icon: const Icon(LucideIcons.atSign, size: 25),
                                tooltip: t.article_editor_tag_user,
                                onPressed: onTagUser,
                              ),
                            if (!isDesktopPlatform || expanded)
                              QuillToolbarCustomButtonOptions(
                                icon: const Icon(LucideIcons.image, size: 25),
                                tooltip: t.article_editor_image,
                                onPressed: onInsertImage,
                              ),
                            if (!isDesktopPlatform || expanded)
                              QuillToolbarCustomButtonOptions(
                                icon: const Icon(LucideIcons.sigma, size: 25),
                                tooltip: t.article_editor_math,
                                onPressed: onInsertMath,
                              ),
                            if (!isDesktopPlatform || expanded)
                              QuillToolbarCustomButtonOptions(
                                icon: const Icon(LucideIcons.table, size: 25),
                                tooltip: t.article_editor_table,
                                onPressed: onInsertTable,
                              ),
                            if (!isDesktopPlatform || expanded)
                              QuillToolbarCustomButtonOptions(
                                icon: const Icon(LucideIcons.minus, size: 25),
                                tooltip: t.article_editor_separator,
                                onPressed: onInsertSeparator,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const VerticalDivider(
                      indent: kDefaultPadding / 2,
                      endIndent: kDefaultPadding / 2,
                    ),
                    if (isDesktopPlatform)
                      IconButton(
                        tooltip: t.note_editor_preview,
                        onPressed: onPreview,
                        icon: const Icon(LucideIcons.eye),
                      ),
                    if (!isDesktopPlatform || expanded)
                      CustomIconButton(
                        onClicked: onExportPdf,
                        icon: LucideIcons.fileDown,
                        size: 25,
                        backgroundColor: kTransparent,
                        borderRadius: kDefaultPadding / 2,
                      ),
                    CustomIconButton(
                      onClicked: onDeleteDraft,
                      icon: FeatureIcons.trash,
                      size: 25,
                      backgroundColor: kTransparent,
                      iconColor: isDesktopPlatform
                          ? theme.primaryColorDark
                          : Colors.red,
                      borderRadius: kDefaultPadding / 2,
                    ),
                    if (isDesktopPlatform)
                      IconButton(
                        tooltip: expanded ? 'Less' : 'More',
                        onPressed: onToggleExpanded,
                        icon: Icon(
                          expanded ? Icons.expand_less : Icons.expand_more,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),

        if (!isDesktopPlatform || expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kDefaultPadding / 2,
              0,
              kDefaultPadding / 2,
              kDefaultPadding / 2,
            ),
            child: _AiButtonRow(
              onSecondReader: onSecondReader,
              onAskAi: onAskAi,
            ),
          ),
      ],
    );
  }
}

/// Heading picker: one icon that expands the six levels horizontally in place.
///
/// Replaces Quill's own dropdown, which opens a vertical menu of text labels
/// ("Heading 1"…) and can't be restyled — its options expose only the trigger
/// icon, not the menu — and whose own fallback list is just h1/h2/h3.
class _HeadingPicker extends StatefulWidget {
  const _HeadingPicker({required this.controller, required this.onFormatted});

  final QuillController controller;

  /// Pushes the change to the cubit. formatSelection on a collapsed caret may
  /// not emit a DocChange, and the publish flow reads cubit state — so without
  /// this a heading applied just before tapping Next would be lost.
  final VoidCallback onFormatted;

  @override
  State<_HeadingPicker> createState() => _HeadingPickerState();
}

class _HeadingPickerState extends State<_HeadingPicker> {
  /// Body text first, then the six heading levels — one uniform set, so
  /// clearing a heading is a choice in the same row rather than a special case.
  /// `Attribute.header` carries a null value, which is how Quill spells "no
  /// heading".
  static const _levels = <(Attribute<int?>, IconData)>[
    (Attribute.header, LucideIcons.type),
    (Attribute.h1, LucideIcons.heading1),
    (Attribute.h2, LucideIcons.heading2),
    (Attribute.h3, LucideIcons.heading3),
    (Attribute.h4, LucideIcons.heading4),
    (Attribute.h5, LucideIcons.heading5),
    (Attribute.h6, LucideIcons.heading6),
  ];

  bool _expanded = false;
  int? _lastLevel;

  @override
  void initState() {
    super.initState();
    // The active level changes as the caret moves, not just when a button is
    // tapped, so the icon has to follow the selection — collapsed too, which is
    // the state it is in most of the time.
    widget.controller.addListener(_onSelectionChanged);
    _lastLevel = _current?.value as int?;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onSelectionChanged);
    super.dispose();
  }

  void _onSelectionChanged() {
    if (!mounted) return;
    // The controller notifies on every keystroke; only rebuild when the heading
    // level actually changed.
    final level = _current?.value as int?;
    if (level != _lastLevel) {
      setState(() => _lastLevel = level);
    }
  }

  /// The heading attribute covering the caret, or null for body text.
  Attribute<dynamic>? get _current {
    final attr = widget.controller
        .getSelectionStyle()
        .attributes[Attribute.header.key];
    return attr?.value == null ? null : attr;
  }

  void _apply(Attribute<int?> level) {
    // Attribute.header's value is null, so selecting the body-text entry clears
    // the heading through the same call as setting one.
    widget.controller.formatSelection(level);
    widget.onFormatted();
    setState(() => _lastLevel = _current?.value as int?);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = _current;

    Widget button({
      required IconData icon,
      required bool selected,
      required VoidCallback onTap,
    }) => IconButton(
      onPressed: onTap,
      icon: Icon(icon, size: 25),
      visualDensity: VisualDensity.compact,
      style: selected
          ? IconButton.styleFrom(
              backgroundColor: theme.primaryColor,
              foregroundColor: Colors.white,
            ).copyWith(
              overlayColor: noHoverOverlay(
                Theme.of(context).colorScheme.onSurface,
              ),
            )
          : null,
    );

    if (!_expanded) {
      return button(
        // Shows which level is active without expanding. orElse matters: the
        // header value comes from the Delta, so a pasted or externally-written
        // draft can carry a level outside 1-6, and a bare firstWhere would
        // throw inside build() and replace the toolbar with an error box.
        icon: current == null
            ? LucideIcons.type
            : _levels
                  .firstWhere(
                    (l) => l.$1.value == current.value,
                    orElse: () => (Attribute.header, LucideIcons.type),
                  )
                  .$2,
        selected: current != null,
        onTap: () => setState(() => _expanded = true),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          icon: LucideIcons.chevronLeft,
          selected: false,
          onTap: () => setState(() => _expanded = false),
        ),
        for (final (attribute, icon) in _levels)
          button(
            icon: icon,
            selected: current?.value == attribute.value,
            onTap: () => _apply(attribute),
          ),
      ],
    );
  }
}

class _AiButtonRow extends StatelessWidget {
  const _AiButtonRow({required this.onSecondReader, required this.onAskAi});

  final VoidCallback onSecondReader;
  final VoidCallback onAskAi;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: kDefaultPadding / 4,
      children: [
        Expanded(
          child: _AiButton(
            label: '✦ ${t.second_reader_title}',
            onTap: onSecondReader,
          ),
        ),
        Expanded(
          child: _AiButton(label: '✦ ${t.ask_ai_title}', onTap: onAskAi),
        ),
      ],
    );
  }
}

class _AiButton extends StatelessWidget {
  const _AiButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: kDefaultPadding / 2),
        decoration: BoxDecoration(
          color: theme.primaryColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          border: Border.all(
            color: theme.primaryColor.withValues(alpha: 0.3),
            width: 0.5,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: theme.primaryColor,
          ),
        ),
      ),
    );
  }
}
