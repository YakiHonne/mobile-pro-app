import 'package:flutter/widgets.dart';

enum KeyPasteResult { pasted, empty, stale, failed }

/// Applies a read only while the requesting login field and session are current.
Future<KeyPasteResult> pasteDesktopLoginKey({
  required TextEditingController controller,
  required Future<String?> Function() readText,
  required bool Function() isCurrent,
}) async {
  final before = controller.value;
  bool current() => isCurrent() && controller.value == before;
  try {
    final text = await readText();
    if (!current()) return KeyPasteResult.stale;
    if (text == null || text.isEmpty) return KeyPasteResult.empty;
    controller.text = text;
    return KeyPasteResult.pasted;
  } catch (_) {
    return current() ? KeyPasteResult.failed : KeyPasteResult.stale;
  }
}
