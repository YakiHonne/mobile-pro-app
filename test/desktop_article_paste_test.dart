import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/views/write_article/desktop_article_paste.dart';

void main() {
  test(
    'clipboard reads distinguish empty, failure and stale completion',
    () async {
      var current = true;
      Future<(ArticlePasteRead, String?)> read(
        Future<String?> Function() source,
      ) => readArticlePaste(readText: source, isCurrent: () => current);

      expect(await read(() async => null), (ArticlePasteRead.empty, null));
      expect(await read(() async => throw StateError('read')), (
        ArticlePasteRead.failed,
        null,
      ));
      expect(await read(() async => '# synthetic'), (
        ArticlePasteRead.ready,
        '# synthetic',
      ));
      final pending = Completer<String?>();
      final result = read(() => pending.future);
      current = false;
      pending.complete('# late');
      expect(await result, (ArticlePasteRead.stale, null));
      expect(await read(() async => throw StateError('read')), (
        ArticlePasteRead.stale,
        null,
      ));
    },
  );
}
