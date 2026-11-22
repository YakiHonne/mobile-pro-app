import 'adaptive_modal.dart';
import 'package:flutter/material.dart';

import '../../utils/utils.dart';
import 'dotted_container.dart';

/// Modal bottom sheet that renders a Nostr note with rich inline formatting.
///
/// Uses [ContentRenderer] which handles: plain text · @mentions · #hashtags ·
/// relay links · image/video/audio URLs · Lightning invoices · link previews.
Future<void> showParsedContentDisplay(
  BuildContext context, {
  required String content,
}) {
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    builder: (_) => _ParsedContentSheet(content: content),
  );
}

class _ParsedContentSheet extends StatelessWidget {
  const _ParsedContentSheet({required this.content});
  final String content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: DraggableScrollableSheet(
        initialChildSize: 1,
        minChildSize: 0.6,
        maxChildSize: 1,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            ModalBottomSheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kDefaultPadding,
                kDefaultPadding / 4,
                kDefaultPadding,
                kDefaultPadding / 2,
              ),
              child: Text(
                t.note_editor_preview,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(kDefaultPadding),
                  child: ParsedContentDisplay(content: content),
                ),
              ),
            ),
            SizedBox(height: kDefaultPadding / 2),
          ],
        ),
      ),
    );
  }
}

/// Renders Nostr note content using [ContentRenderer].
class ParsedContentDisplay extends StatelessWidget {
  const ParsedContentDisplay({super.key, required this.content});
  final String content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ParsedText(
      text: content,
      enableTruncation: false,
      useDetailedNote: true,
      style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
    );
  }
}
