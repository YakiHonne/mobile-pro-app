import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/ask_ai_cubit/ask_ai_cubit.dart';

void main() {
  // The diff is pure string work, so the editor callbacks are never reached.
  AskAiCubit newCubit() =>
      AskAiCubit(readMarkdown: () => '', writeMarkdown: (_) async {});

  test('pairs a reworded paragraph instead of splitting add+remove', () {
    final cubit = newCubit();

    final original = 'Intro paragraph.\n\nThe quick brown fox jumps over '
        'the lazy dog today.\n\nOutro paragraph.';
    final revised = 'Intro paragraph.\n\nThe quick brown fox leaps over '
        'a lazy dog now.\n\nOutro paragraph.';

    final hunks = cubit.buildParagraphDiffForTest(original, revised);
    final changed = hunks.where((h) => h.isChanged).toList();

    expect(changed.length, 1);
    expect(changed.single.originalParagraph, isNotNull);
    expect(changed.single.revisedParagraph, isNotNull);
  });

  test('unrelated add and remove stay unpaired', () {
    final cubit = newCubit();

    final original = 'Keep this.\n\nRemove this paragraph entirely.';
    final revised = 'Keep this.\n\nCompletely unrelated new paragraph '
        'about something else.';

    final hunks = cubit.buildParagraphDiffForTest(original, revised);
    final changed = hunks.where((h) => h.isChanged).toList();

    expect(changed.length, 2);
    expect(changed.any((h) => h.isPureDeletion), isTrue);
    expect(changed.any((h) => h.isPureAddition), isTrue);
  });
}
