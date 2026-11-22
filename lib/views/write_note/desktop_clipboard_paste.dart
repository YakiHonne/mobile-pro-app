import 'package:flutter/widgets.dart';

/// Applies a pending clipboard read only to the editor state that requested it.
enum DesktopPasteResult { pasted, empty, stale, failed }

Future<DesktopPasteResult> pasteDesktopText({
  required TextEditingController controller,
  required Future<String?> Function() readText,
  required bool Function() isCurrent,
  required void Function(String) onChanged,
}) async {
  final before = controller.value;
  try {
    final text = await readText();
    if (!isCurrent() || controller.value != before) {
      return DesktopPasteResult.stale;
    }
    if (text == null || text.isEmpty) return DesktopPasteResult.empty;
    final selection = before.selection;
    if (!selection.isValid || selection.end > before.text.length) {
      return DesktopPasteResult.stale;
    }
    final clean = text.replaceAll('‡', '');
    controller.value = TextEditingValue(
      text: before.text.replaceRange(selection.start, selection.end, clean),
      selection: TextSelection.collapsed(
        offset: selection.start + clean.length,
      ),
    );
    onChanged(controller.text);
    return DesktopPasteResult.pasted;
  } catch (_) {
    return DesktopPasteResult.failed;
  }
}
