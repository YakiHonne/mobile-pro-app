/// Reads a clipboard value without applying it to an editor that has changed.
enum ArticlePasteRead { ready, empty, stale, failed }

Future<(ArticlePasteRead, String?)> readArticlePaste({
  required Future<String?> Function() readText,
  required bool Function() isCurrent,
}) async {
  try {
    final text = await readText();
    if (!isCurrent()) return (ArticlePasteRead.stale, null);
    if (text == null || text.isEmpty) return (ArticlePasteRead.empty, null);
    return (ArticlePasteRead.ready, text);
  } catch (_) {
    return (
      isCurrent() ? ArticlePasteRead.failed : ArticlePasteRead.stale,
      null,
    );
  }
}
