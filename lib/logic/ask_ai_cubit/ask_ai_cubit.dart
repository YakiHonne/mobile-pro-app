import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../repositories/http_functions_repository.dart';
import '../subscription_cubit/usage_limit.dart';

part 'ask_ai_state.dart';

class AskAiCubit extends Cubit<AskAiState> {
  AskAiCubit({
    required this.readMarkdown,
    required this.writeMarkdown,
    bool Function()? isEditorActive,
    @visibleForTesting
    Future<Map<String, dynamic>?> Function(String, String)? request,
    @visibleForTesting Future<UsageLimit?> Function()? checkLimit,
    @visibleForTesting void Function()? refreshUsage,
  }) : _request = request ?? _defaultRequest,
       _checkLimit = checkLimit,
       _isEditorActive = isEditorActive ?? _alwaysActive,
       _refreshUsage = refreshUsage ?? refreshUsageAfterCall,
       super(const AskAiState());

  static Future<Map<String, dynamic>?> _defaultRequest(
    String message,
    String article,
  ) => HttpFunctionsRepository.yakiProAskAI(message: message, article: article);
  static bool _alwaysActive() => true;
  final Future<Map<String, dynamic>?> Function(String, String) _request;
  final Future<UsageLimit?> Function()? _checkLimit;
  final bool Function() _isEditorActive;
  final void Function() _refreshUsage;
  int _generation = 0;
  String? _sourceMarkdown;
  bool _current(int generation) =>
      !isClosed && generation == _generation && _isEditorActive();

  void cancelPending() {
    _generation++;
    if (!isClosed && state.isLoading) emit(state.copyWith(isLoading: false));
  }

  @override
  Future<void> close() {
    _generation++;
    return super.close();
  }

  /// Reads the editor's current content as markdown.
  final String Function() readMarkdown;

  /// Replaces the editor's whole content with the given markdown.
  final Future<void> Function(String) writeMarkdown;

  @override
  void emit(AskAiState state) {
    if (!isClosed) super.emit(state);
  }

  Future<void> send(String message) async {
    if (message.trim().isEmpty || state.isLoading || !_isEditorActive()) return;

    final generation = ++_generation;
    final currentMarkdown = readMarkdown();
    _sourceMarkdown = currentMarkdown;
    final userMsg = ChatMessage(role: ChatRole.user, text: message);

    emit(
      state.copyWith(
        isLoading: true,
        messages: [...state.messages, userMsg],
        aiContent: () => null,
        hunks: [],
        error: () => null,
        applied: false,
      ),
    );

    try {
      final result = await _request(message, currentMarkdown);
      if (!_current(generation)) {
        if (!isClosed && generation == _generation) cancelPending();
        return;
      }

      final explanation = result?['explanation'] as String?;
      final aiContent = result?['content'] as String?;

      if (aiContent == null || aiContent.isEmpty) {
        await _emitFailure(generation);
        return;
      }

      final hunks = _buildParagraphDiff(currentMarkdown, aiContent);
      final hasChanges = hunks.any((h) => h.isChanged);

      final updatedMessages = explanation != null
          ? [
              ...state.messages,
              ChatMessage(role: ChatRole.ai, text: explanation),
            ]
          : state.messages;

      emit(
        state.copyWith(
          isLoading: false,
          view: hasChanges ? AskAiView.diff : AskAiView.chat,
          messages: updatedMessages,
          aiContent: () => aiContent,
          hunks: hunks,
        ),
      );
      _refreshUsage();
    } catch (_) {
      await _emitFailure(generation);
    }
  }

  /// On a quota rejection the refreshed usage raises the sheet's quota banner,
  /// so this only clears the loading state — reporting it here too would say
  /// the same thing twice.
  Future<void> _emitFailure(int generation) async {
    if (!_current(generation)) return;
    UsageLimit? limit;
    try {
      limit = _checkLimit != null
          ? await _checkLimit()
          : await checkUsageLimit(
              kUsageKeyAskAi,
              isCurrent: () => _current(generation),
            );
    } catch (_) {
      // A failed usage refresh is a generic request failure.
    }
    if (!_current(generation)) return;
    emit(
      state.copyWith(
        isLoading: false,
        error: () => limit == null ? 'error' : null,
      ),
    );
  }

  void showDiff() => emit(state.copyWith(view: AskAiView.diff));
  void showChat() => emit(state.copyWith(view: AskAiView.chat));

  Future<void> toggleHunk(int index, bool accepted) async {
    final updated = [
      for (var i = 0; i < state.hunks.length; i++)
        i == index
            ? state.hunks[i].copyWith(accepted: accepted, decided: true)
            : state.hunks[i],
    ];
    emit(state.copyWith(hunks: updated));
    // Use updated list directly — state hasn't refreshed yet at this point
    final allDecided = updated
        .where((h) => h.isChanged)
        .every((h) => h.decided);
    if (allDecided) await applyChanges();
  }

  Future<void> acceptAll() async {
    emit(
      state.copyWith(
        hunks: state.hunks
            .map((h) => h.copyWith(accepted: true, decided: true))
            .toList(),
      ),
    );
    await applyChanges();
  }

  void rejectAll() {
    // Reject all = keep original everywhere, no write needed — just signal done.
    emit(state.copyWith(applied: true, view: AskAiView.chat));
  }

  Future<void> applyChanges() async {
    if (isClosed || !_isEditorActive() || _sourceMarkdown == null) return;
    if (readMarkdown() != _sourceMarkdown) {
      emit(
        state.copyWith(
          view: AskAiView.chat,
          error: () => 'stale_editor',
          hunks: [],
        ),
      );
      return;
    }
    final generation = _generation;
    final paragraphs = <String>[];
    for (final hunk in state.hunks) {
      if (!hunk.isChanged) {
        // unchanged — keep original
        if (hunk.originalParagraph != null) {
          paragraphs.add(hunk.originalParagraph!);
        }
        continue;
      }
      if (!hunk.accepted) {
        // rejected — keep original (or nothing if it was a pure addition)
        if (hunk.originalParagraph != null) {
          paragraphs.add(hunk.originalParagraph!);
        }
      } else {
        // accepted:
        // - pure removal (no revised) → drop the block
        // - changed or pure addition → use revised
        if (hunk.isPureDeletion) {
          // drop it
        } else if (hunk.revisedParagraph != null) {
          paragraphs.add(hunk.revisedParagraph!);
        }
      }
    }

    await writeMarkdown(paragraphs.join('\n\n'));
    if (_current(generation)) {
      emit(state.copyWith(applied: true, view: AskAiView.chat));
    }
  }

  void clear() {
    _generation++;
    _sourceMarkdown = null;
    emit(const AskAiState());
  }

  @visibleForTesting
  List<DiffHunk> buildParagraphDiffForTest(String original, String revised) =>
      _buildParagraphDiff(original, revised);

  // ── Paragraph-level diff ──────────────────────────────────────────────────
  //
  // 1. Find LCS of unchanged (identical) paragraphs — these anchor the diff.
  // 2. Between each pair of anchors, align removed vs added paragraphs by
  //    word-overlap similarity (not just position) → "changed" hunks pair a
  //    rewritten paragraph with its old version. Unmatched leftovers become
  //    pure add/remove.
  // 3. Common blocks become unchanged hunks (not shown in the diff UI).

  List<DiffHunk> _buildParagraphDiff(String original, String revised) {
    final orig = _splitParagraphs(original);
    final prop = _splitParagraphs(revised);

    // LCS: returns list of [indexA, indexB] pairs
    final common = _lcs(orig, prop);

    final hunks = <DiffHunk>[];
    var oi = 0, pi = 0;

    void drainSlices(int toOi, int toPi) {
      final removed = orig.sublist(oi, toOi);
      final added = prop.sublist(pi, toPi);
      for (final (ri, ai) in _alignBySimilarity(removed, added)) {
        hunks.add(
          DiffHunk(
            originalParagraph: ri != null ? removed[ri] : null,
            revisedParagraph: ai != null ? added[ai] : null,
          ),
        );
      }
    }

    for (final pair in common) {
      final ai = pair[0], bi = pair[1];
      drainSlices(ai, bi);
      // Unchanged block
      hunks.add(
        DiffHunk(originalParagraph: orig[ai], revisedParagraph: orig[ai]),
      );
      oi = ai + 1;
      pi = bi + 1;
    }

    // Remaining after last common block
    drainSlices(orig.length, prop.length);

    return hunks;
  }

  List<List<int>> _lcs(List<String> a, List<String> b) {
    final m = a.length, n = b.length;
    final dp = List.generate(m + 1, (_) => List.filled(n + 1, 0));
    for (var i = 1; i <= m; i++) {
      for (var j = 1; j <= n; j++) {
        dp[i][j] = a[i - 1] == b[j - 1]
            ? dp[i - 1][j - 1] + 1
            : (dp[i - 1][j] >= dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1]);
      }
    }
    final pairs = <List<int>>[];
    var i = m, j = n;
    while (i > 0 && j > 0) {
      if (a[i - 1] == b[j - 1]) {
        pairs.add([i - 1, j - 1]);
        i--;
        j--;
      } else if (dp[i - 1][j] >= dp[i][j - 1]) {
        i--;
      } else {
        j--;
      }
    }
    return pairs.reversed.toList();
  }

  // Aligns removed vs added paragraphs by word-overlap similarity, using the
  // same DP shape as _lcs but with a soft match score instead of equality.
  // Keeps matches non-crossing so a reworded/reordered-by-one paragraph still
  // pairs with its old version instead of splitting into a stray add+remove.
  static const _similarityThreshold = 0.35;

  double _paragraphSimilarity(String a, String b) {
    final wa = a.toLowerCase().split(RegExp(r'\s+')).toSet();
    final wb = b.toLowerCase().split(RegExp(r'\s+')).toSet();
    if (wa.isEmpty || wb.isEmpty) return 0;
    final union = wa.union(wb).length;
    if (union == 0) return 0;
    return wa.intersection(wb).length / union;
  }

  List<(int?, int?)> _alignBySimilarity(List<String> a, List<String> b) {
    final m = a.length, n = b.length;
    final score = List.generate(
      m,
      (i) => List.generate(n, (j) => _paragraphSimilarity(a[i], b[j])),
    );
    final dp = List.generate(m + 1, (_) => List.filled(n + 1, 0.0));
    for (var i = 1; i <= m; i++) {
      for (var j = 1; j <= n; j++) {
        final matched = score[i - 1][j - 1] >= _similarityThreshold
            ? dp[i - 1][j - 1] + score[i - 1][j - 1]
            : -1.0;
        final skip = dp[i - 1][j] >= dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1];
        dp[i][j] = matched > skip ? matched : skip;
      }
    }

    final pairs = <(int?, int?)>[];
    var i = m, j = n;
    while (i > 0 && j > 0) {
      if (score[i - 1][j - 1] >= _similarityThreshold &&
          dp[i][j] == dp[i - 1][j - 1] + score[i - 1][j - 1]) {
        pairs.add((i - 1, j - 1));
        i--;
        j--;
      } else if (dp[i - 1][j] >= dp[i][j - 1]) {
        pairs.add((i - 1, null));
        i--;
      } else {
        pairs.add((null, j - 1));
        j--;
      }
    }
    while (i > 0) {
      pairs.add((i - 1, null));
      i--;
    }
    while (j > 0) {
      pairs.add((null, j - 1));
      j--;
    }
    return pairs.reversed.toList();
  }

  List<String> _splitParagraphs(String text) => text
      .split(RegExp(r'\n{2,}'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
}
