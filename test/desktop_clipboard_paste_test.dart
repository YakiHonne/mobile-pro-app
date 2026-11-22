import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/views/write_note/desktop_clipboard_paste.dart';

void main() {
  test(
    'text, cancellation, failure and stale reads preserve editor state',
    () async {
      final controller = TextEditingController(text: 'unsent text');
      addTearDown(controller.dispose);
      controller.selection = const TextSelection(
        baseOffset: 7,
        extentOffset: 11,
      );
      var changes = 0;
      Future<DesktopPasteResult> paste(
        Future<String?> Function() read, {
        bool Function()? current,
      }) => pasteDesktopText(
        controller: controller,
        readText: read,
        isCurrent: current ?? () => true,
        onChanged: (_) => changes++,
      );
      expect(await paste(() async => null), DesktopPasteResult.empty);
      expect(
        await paste(() async => throw StateError('clipboard')),
        DesktopPasteResult.failed,
      );
      expect(controller.text, 'unsent text');
      final pending = Completer<String?>();
      final result = paste(() => pending.future);
      controller.selection = const TextSelection.collapsed(offset: 0);
      pending.complete('late');
      expect(await result, DesktopPasteResult.stale);
      expect(controller.text, 'unsent text');
      final disposed = Completer<String?>();
      var current = true;
      final stale = paste(() => disposed.future, current: () => current);
      current = false;
      disposed.complete('late');
      expect(await stale, DesktopPasteResult.stale);
      expect(await paste(() async => 'new‡ '), DesktopPasteResult.pasted);
      expect(controller.text, 'new unsent text');
      expect(changes, 1);
    },
  );
}
