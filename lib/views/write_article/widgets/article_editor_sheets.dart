import '../../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/models/models.dart';

import '../../../common/markdown/quill_markdown_converters.dart';
import '../../../utils/utils.dart';
import '../../../utils/desktop_platform.dart';
import '../../write_note/widgets/mention_suggestion_list.dart';

/// Prompts for a LaTeX equation, live-previewing it as the user types.
///
/// Returns the raw LaTeX, or null if dismissed. Pass [initial] to edit an
/// existing equation rather than insert a new one.
Future<String?> showMathEquationSheet(
  BuildContext context, {
  String? initial,
}) => showAdaptiveModal<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
  builder: (_) => _MathEquationSheet(initial: initial),
);

class _MathEquationSheet extends StatefulWidget {
  const _MathEquationSheet({this.initial});

  final String? initial;

  @override
  State<_MathEquationSheet> createState() => _MathEquationSheetState();
}

// Stays a StatefulWidget deliberately: creating the controller in the caller
// and disposing it after the future completes still throws "used after being
// disposed", because the sheet's exit animation rebuilds the field.
class _MathEquationSheetState extends State<_MathEquationSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final latex = _controller.text.trim();
    if (latex.isNotEmpty) {
      Navigator.of(context).pop(latex);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.initial != null;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kDefaultPadding,
            kDefaultPadding,
            kDefaultPadding,
            kDefaultPadding / 2,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  t.article_editor_math,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.x, size: 18),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        Divider(height: 1, thickness: 0.5, color: theme.dividerColor),
        Padding(
          padding: const EdgeInsets.all(kDefaultPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _controller,
                autofocus: true,
                maxLines: 3,
                minLines: 1,
                style: theme.textTheme.bodyMedium,
                decoration: InputDecoration(
                  hintText: r'E = mc^2',
                  filled: true,
                  fillColor: theme.cardColor,
                ),
                // Live preview needs a rebuild per keystroke.
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: kDefaultPadding),
              _preview(theme),
              const SizedBox(height: kDefaultPadding),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _controller.text.trim().isEmpty ? null : _submit,
                  child: Text(
                    isEditing
                        ? t.article_editor_math_save
                        : t.article_editor_math_add,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: isDesktopPlatform
          ? SingleChildScrollView(child: content)
          : content,
    );
  }

  /// Renders what the equation will look like, so the writer doesn't have to
  /// insert it to find out the LaTeX was wrong.
  Widget _preview(ThemeData theme) {
    final latex = _controller.text.trim();

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.all(kDefaultPadding / 1.5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      alignment: Alignment.center,
      child: latex.isEmpty
          ? Text(
              t.article_editor_math_preview,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.highlightColor,
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Math.tex(
                latex,
                mathStyle: MathStyle.text,
                textStyle: TextStyle(
                  fontSize: 16,
                  color: theme.primaryColorDark,
                ),
                onErrorFallback: (_) => Text(
                  t.article_editor_math_invalid,
                  style: theme.textTheme.bodySmall?.copyWith(color: Colors.red),
                ),
              ),
            ),
    );
  }
}

/// Prompts for a table's cells and size.
///
/// Returns the pipe rows an `x-embed-table` embed stores — which is also the
/// markdown that publishes — or null if dismissed. Returns an empty string from
/// the Delete action, which the caller treats as "remove this table".
/// Pass [initial] to edit an existing table rather than insert a new one.
Future<String?> showTableSheet(BuildContext context, {String? initial}) =>
    showAdaptiveModal<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (_) => _TableSheet(initial: initial),
    );

class _TableSheet extends StatefulWidget {
  const _TableSheet({this.initial});

  final String? initial;

  @override
  State<_TableSheet> createState() => _TableSheetState();
}

// Stateful for the same reason as _MathEquationSheet: the sheet's exit
// animation keeps rebuilding the fields after the future completes, so the
// controllers have to outlive the caller's await.
class _TableSheetState extends State<_TableSheet> {
  /// The controllers are the source of truth, not a parallel `List<String>`.
  /// Rebuilding fields from a value list would show stale text after a row is
  /// removed, since a TextFormField's initialValue doesn't re-apply on rebuild.
  late final List<List<TextEditingController>> _rows = _initialRows();

  List<List<TextEditingController>> _initialRows() {
    final parsed = widget.initial == null || widget.initial!.isEmpty
        ? const <List<String>>[]
        : parseTableRows(widget.initial!);
    // A fresh table starts 2x2: a header row and one body row.
    final grid = parsed.isEmpty
        ? const [
            ['', ''],
            ['', ''],
          ]
        : parsed;
    return [
      for (final row in grid)
        [for (final cell in row) TextEditingController(text: cell)],
    ];
  }

  @override
  void dispose() {
    for (final row in _rows) {
      for (final controller in row) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  int get _columnCount => _rows.isEmpty ? 0 : _rows.first.length;

  void _addRow() => setState(
    () => _rows.add([
      for (var c = 0; c < _columnCount; c++) TextEditingController(),
    ]),
  );

  void _removeRow() {
    if (_rows.length <= 1) return;
    setState(() {
      for (final controller in _rows.removeLast()) {
        controller.dispose();
      }
    });
  }

  // Columns are added to every row at once: parseTableRows tolerates a ragged
  // grid when rendering, but ragged markdown doesn't publish as a table.
  void _addColumn() => setState(() {
    for (final row in _rows) {
      row.add(TextEditingController());
    }
  });

  void _removeColumn() {
    if (_columnCount <= 1) return;
    setState(() {
      for (final row in _rows) {
        row.removeLast().dispose();
      }
    });
  }

  void _submit() => Navigator.of(context).pop(
    buildTableMarkdown([
      for (final row in _rows) [for (final c in row) c.text],
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.initial != null;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ConstrainedBox(
        // isScrollControlled lets the sheet grow to the full screen, so without
        // a cap a tall grid pushes the buttons past the bottom edge instead of
        // making the grid scroll. Leave room for the keyboard, which the
        // viewInsets padding above has already shifted the sheet by.
        constraints: BoxConstraints(
          maxHeight: isDesktopPlatform
              ? (MediaQuery.of(context).size.height * 0.8 -
                        MediaQuery.of(context).viewInsets.bottom)
                    .clamp(0.0, double.infinity)
              : MediaQuery.of(context).size.height * 0.8 -
                    MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _desktopScrollable(
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kDefaultPadding,
                  kDefaultPadding,
                  kDefaultPadding,
                  kDefaultPadding / 2,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.article_editor_table,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x, size: 18),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 0.5, color: theme.dividerColor),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kDefaultPadding,
                  kDefaultPadding,
                  kDefaultPadding,
                  kDefaultPadding / 2,
                ),
                child: _sizeControls(theme),
              ),
              if (isDesktopPlatform)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: _tableGrid(theme),
                )
              else
                Flexible(child: _tableGrid(theme)),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kDefaultPadding,
                  0,
                  kDefaultPadding,
                  kDefaultPadding,
                ),
                child: isDesktopPlatform
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isEditing)
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(''),
                              child: Text(t.article_editor_table_delete),
                            ),
                          TextButton(
                            onPressed: _submit,
                            child: Text(
                              isEditing
                                  ? t.article_editor_table_save
                                  : t.article_editor_table_add,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          // Only when editing: the row steppers stop at one row, so
                          // removing the table is the one thing they can't do. An empty
                          // result is the caller's cue to delete it.
                          if (isEditing) ...[
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(''),
                              child: Text(t.article_editor_table_delete),
                            ),
                            const SizedBox(width: kDefaultPadding / 2),
                          ],
                          Expanded(
                            child: TextButton(
                              onPressed: _submit,
                              child: Text(
                                isEditing
                                    ? t.article_editor_table_save
                                    : t.article_editor_table_add,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tableGrid(ThemeData theme) => SingleChildScrollView(
    padding: const EdgeInsets.all(kDefaultPadding),
    child: SingleChildScrollView(
      // The grid can outgrow the sheet in either direction.
      scrollDirection: Axis.horizontal,
      child: Column(
        children: [
          for (var r = 0; r < _rows.length; r++)
            Padding(
              padding: const EdgeInsets.only(bottom: kDefaultPadding / 2),
              child: Row(
                children: [
                  for (var c = 0; c < _rows[r].length; c++)
                    Padding(
                      padding: const EdgeInsets.only(
                        right: kDefaultPadding / 2,
                      ),
                      child: SizedBox(
                        width: isDesktopPlatform ? 160 : 30.w,
                        child: TextField(
                          controller: _rows[r][c],
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: r == 0
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            filled: true,
                            fillColor: theme.cardColor,
                            hintText: r == 0
                                ? t.article_editor_table_header
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );

  Widget _desktopScrollable(Widget child) =>
      isDesktopPlatform ? SingleChildScrollView(child: child) : child;

  /// Row and column steppers. The first row is the header and the grid must
  /// stay rectangular, so both counts stop at 1 rather than 0.
  Widget _sizeControls(ThemeData theme) {
    Widget stepper(
      String label,
      int count,
      VoidCallback? remove,
      VoidCallback add,
    ) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (isDesktopPlatform)
          Flexible(child: Text(label, style: theme.textTheme.bodySmall))
        else
          Text(label, style: theme.textTheme.bodySmall),
        Row(
          children: [
            IconButton(
              onPressed: remove,
              icon: const Icon(LucideIcons.minus, size: 14),
              visualDensity: VisualDensity.compact,
            ),
            SizedBox(
              width: 28,
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ),
            IconButton(
              onPressed: add,
              icon: const Icon(LucideIcons.plus, size: 14),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ],
    );

    final rows = stepper(
      t.article_editor_table_rows,
      _rows.length,
      _rows.length > 1 ? _removeRow : null,
      _addRow,
    );
    final columns = stepper(
      t.article_editor_table_columns,
      _columnCount,
      _columnCount > 1 ? _removeColumn : null,
      _addColumn,
    );
    if (isDesktopPlatform) {
      return Column(children: [rows, columns]);
    }
    return Row(
      children: [
        Expanded(child: rows),
        const SizedBox(width: kDefaultPadding),
        Expanded(child: columns),
      ],
    );
  }
}

/// Picks a user to tag, reusing the note composer's search and suggestion list.
///
/// Returns the chosen [Metadata], or null if dismissed.
Future<Metadata?> showUserPickerSheet(BuildContext context) =>
    showAdaptiveModal<Metadata>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (_) => const _UserPickerSheet(),
    );

class _UserPickerSheet extends StatefulWidget {
  const _UserPickerSheet();

  @override
  State<_UserPickerSheet> createState() => _UserPickerSheetState();
}

class _UserPickerSheetState extends State<_UserPickerSheet> {
  final _searchController = TextEditingController();
  List<Metadata> _suggestions = [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Same two-step lookup as the note composer: contacts first, everyone after.
  Future<void> _search(String query) async {
    if (query.trim().isEmpty) {
      if (mounted) setState(() => _suggestions = []);
      return;
    }
    var results = await metadataCubit.searchCacheMetadatasFromContactList(
      query,
    );
    if (results.isEmpty) {
      results = await metadataCubit.searchCacheMetadatas(query);
    }
    if (mounted) setState(() => _suggestions = results.take(8).toList());
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.all(kDefaultPadding),
          child: TextField(
            controller: _searchController,
            autofocus: true,
            onChanged: _search,
            decoration: InputDecoration(
              hintText: t.article_editor_tag_user_search,
              prefixIcon: const Icon(LucideIcons.search, size: 18),
              filled: true,
              fillColor: Theme.of(context).cardColor,
            ),
          ),
        ),
        if (_suggestions.isNotEmpty)
          MentionSuggestionList(
            suggestions: _suggestions,
            onSelect: (metadata) => Navigator.of(context).pop(metadata),
          ),
        const SizedBox(height: kDefaultPadding),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: isDesktopPlatform
          ? SingleChildScrollView(child: content)
          : content,
    );
  }
}
