import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:yaki_pro/models/app_client_model.dart';
import 'package:yaki_pro/models/article_model.dart';
import 'package:yaki_pro/models/curation_model.dart';
import 'package:yaki_pro/models/detailed_note_model.dart';
import 'package:yaki_pro/models/picture_model.dart';
import 'package:yaki_pro/models/tag_parsing.dart';
import 'package:yaki_pro/models/video_model.dart';

const _pubkey =
    '0000000000000000000000000000000000000000000000000000000000000001';
const _createdAt = 1700000000;

Event _event(int kind, List<List<String>> tags) => Event.partial(
  pubkey: _pubkey,
  kind: kind,
  createdAt: _createdAt,
  content: 'content',
  tags: tags,
);

final _createdAtDate = DateTime.fromMillisecondsSinceEpoch(_createdAt * 1000);

const _timestampTags = [
  ['published_at', 'not-a-number'],
  ['published_at', '99999999999999999999999'],
  ['published_at', '1e400'],
  ['published_at', 'NaN'],
  ['published_at', ''],
  ['published_at'],
];

const _malformedTags = <List<String>>[
  [],
  ['d'],
  ['t'],
  ['p'],
  ['e'],
  ['a'],
  ['K'],
  ['P'],
  ['A'],
  ['E'],
  ['k'],
  ['zap'],
  ['zap', 'pk'],
  ['zap', 'pk', 'relay'],
  ['zap', 'pk', 'relay', 'not-int'],
  ['imeta'],
  ['web', 'a'],
  ['web', 'a', 'b'],
  ['alt'],
  ['duration'],
  ..._timestampTags,
];

void main() {
  group('parseTagTimestamp', () {
    test('parses seconds and milliseconds', () {
      expect(
        parseTagTimestamp('1700000000'),
        DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
      expect(
        parseTagTimestamp('1700000000000'),
        DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
    });

    test('rejects invalid and out-of-range values', () {
      for (final raw in [
        null,
        '',
        'abc',
        'NaN',
        'Infinity',
        '1e400',
        '99999999999999999999999',
        '9999999999',
        '-99999999999999999999',
        '9007199254740993000',
      ]) {
        expect(
          parseTagTimestamp(raw),
          raw == '9999999999' ? isNotNull : isNull,
        );
      }
    });
  });

  group('malformed tags do not throw', () {
    final builders = <String, Object Function(Event)>{
      'Article': Article.fromEvent,
      'Curation': (e) => Curation.fromEvent(e, 'wss://relay.example'),
      'DetailedNoteModel': DetailedNoteModel.fromEvent,
      'AppClientModel': AppClientModel.fromEvent,
      'PictureModel': PictureModel.fromEvent,
      'VideoModel': VideoModel.fromEvent,
    };
    final kinds = {
      'Article': EventKind.LONG_FORM,
      'Curation': EventKind.CURATION_ARTICLES,
      'DetailedNoteModel': EventKind.TEXT_NOTE,
      'AppClientModel': EventKind.APP_CUSTOM,
      'PictureModel': 20,
      'VideoModel': EventKind.VIDEO_HORIZONTAL,
    };

    builders.forEach((name, build) {
      test('$name: each malformed tag alone', () {
        for (final tag in _malformedTags) {
          expect(
            () => build(_event(kinds[name]!, [tag])),
            returnsNormally,
            reason: 'tag $tag',
          );
        }
      });

      test('$name: all malformed tags together', () {
        expect(
          () => build(_event(kinds[name]!, _malformedTags)),
          returnsNormally,
        );
      });
    });
  });

  group('invalid published_at keeps createdAt', () {
    for (final tag in _timestampTags) {
      test('$tag', () {
        final article = Article.fromEvent(_event(EventKind.LONG_FORM, [tag]));
        expect(article.publishedAt, _createdAtDate);

        final curation = Curation.fromEvent(
          _event(EventKind.CURATION_ARTICLES, [tag]),
          'wss://relay.example',
        );
        expect(curation.publishedAt, _createdAtDate);

        expect(
          AppClientModel.fromEvent(
            _event(EventKind.APP_CUSTOM, [tag]),
          ).publishedAt,
          _createdAtDate,
        );
        expect(
          VideoModel.fromEvent(
            _event(EventKind.VIDEO_HORIZONTAL, [tag]),
          ).publishedAt,
          _createdAtDate,
        );
      });
    }

    test('valid published_at is honoured', () {
      final article = Article.fromEvent(
        _event(EventKind.LONG_FORM, [
          ['published_at', '1600000000'],
        ]),
      );
      expect(article.publishedAt.millisecondsSinceEpoch, 1600000000000);
    });
  });

  group('zap splits', () {
    test('curation and video read well-formed zap tags', () {
      final tags = [
        ['zap', 'pk', 'relay', '40'],
      ];
      expect(
        Curation.fromEvent(
          _event(EventKind.CURATION_ARTICLES, tags),
          'wss://relay.example',
        ).zapsSplits.single.percentage,
        40,
      );
      expect(
        VideoModel.fromEvent(
          _event(EventKind.VIDEO_HORIZONTAL, tags),
        ).zapsSplits.single.percentage,
        40,
      );
    });

    test('short zap tags are skipped', () {
      final tags = [
        ['zap', 'pk'],
        ['zap', 'pk', 'relay'],
      ];
      expect(
        Curation.fromEvent(
          _event(EventKind.CURATION_ARTICLES, tags),
          'wss://relay.example',
        ).zapsSplits,
        isEmpty,
      );
      expect(
        VideoModel.fromEvent(
          _event(EventKind.VIDEO_HORIZONTAL, tags),
        ).zapsSplits,
        isEmpty,
      );
    });
  });

  group('Article map round-trip', () {
    test('zapsSplits survive toJson/fromJson', () {
      final article = Article.fromEvent(
        _event(EventKind.LONG_FORM, [
          ['d', 'id'],
          ['zap', 'pk1', 'relay', '60'],
          ['zap', 'pk2', 'relay', '40'],
        ]),
      );
      expect(article.zapsSplits, hasLength(2));

      final restored = Article.fromJson(article.toJson());
      expect(restored.zapsSplits, article.zapsSplits);
      expect(restored.zapsSplits.first.percentage, 60);
    });

    test('legacy maps without zapSplits still load', () {
      final map = Article.fromEvent(
        _event(EventKind.LONG_FORM, [
          ['d', 'id'],
        ]),
      ).toMap()..remove('zapSplits');

      expect(Article.fromMap(map).zapsSplits, isEmpty);
    });

    test('malformed zapSplits entries are skipped', () {
      final map = Article.fromEvent(
        _event(EventKind.LONG_FORM, [
          ['d', 'id'],
        ]),
      ).toMap();
      map['zapSplits'] = [
        {'pubkey': 'pk', 'percentage': 25},
        {'pubkey': 1},
        'junk',
        null,
      ];

      expect(Article.fromMap(map).zapsSplits, [
        const ZapSplit(pubkey: 'pk', percentage: 25),
      ]);
      map['zapSplits'] = 'not-a-list';
      expect(Article.fromMap(map).zapsSplits, isEmpty);
    });
  });
}
