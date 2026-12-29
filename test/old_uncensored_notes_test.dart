import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:yaki_pro/models/extended_model.dart';
import 'package:yaki_pro/repositories/nostr_functions_repository.dart';
import 'package:yaki_pro/utils/utils.dart';

const _labels = ['UNCENSORED NOTE', 'SEALED UNCENSORED NOTE'];
const _rating = ['yaki_flash_news', 'value'];

class _FakeCore implements NostrCore {
  _FakeCore(this.events);

  final List<Event> events;

  @override
  List<String> activeRelays() => ['wss://relay.example'];

  @override
  String addSubscription(
    List<Filter> filters,
    List<String> relays, {
    EventCallBack? eventCallBack,
    EOSECallBack? eoseCallBack,
    Function(bool)? onConnectionStatus,
    bool removeRemoteSignerRelay = true,
  }) {
    for (final event in events) {
      eventCallBack?.call(event, 'wss://relay.example');
    }
    eoseCallBack?.call(
      'id',
      OKEvent('id', true, ''),
      'wss://relay.example',
      [],
    );
    return 'id';
  }

  @override
  void closeSubscription(String subscriptionId, String relay) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Event _event(
  String content,
  List<List<String>> tags, {
  int kind = EventKind.TEXT_NOTE,
}) => Event.partial(
  pubkey: 'b' * 64,
  kind: kind,
  content: content,
  tags: [
    ['e', 'parent'],
    ...tags,
  ],
)..id = content;

void main() {
  for (final platform in [
    TargetPlatform.iOS,
    TargetPlatform.android,
    TargetPlatform.macOS,
  ]) {
    group(platform.name, () {
      setUp(() => debugDefaultTargetPlatformOverride = platform);
      tearDown(() => debugDefaultTargetPlatformOverride = null);

      test('old labelled notes are left out, the rest is loaded', () async {
        nc = _FakeCore([
          for (final label in _labels)
            _event(label, [
              ['l', label],
            ]),
          _event('reply', []),
          _event('other label', [
            ['l', 'smart-widget'],
            ['l'],
          ]),
          _event('paid note', [
            ['l', 'FLASH NEWS'],
            _rating,
          ]),
          _event('reaction', [], kind: EventKind.REACTION),
        ]);

        final loaded = await NostrFunctionsRepository.getContentStats(
          noteIds: ['parent'],
          aTags: [],
        ).map((event) => event.content).toList();

        expect(loaded, ['reply', 'other label', 'paid note', 'reaction']);
      });
    });
  }

  test('old labelled notes are not replies', () {
    for (final label in _labels) {
      final note = ExtendedEvent.fromEv(
        _event('note', [
          ['l', label],
        ]),
      );
      expect(note.isReply(), isFalse, reason: label);
    }
    expect(ExtendedEvent.fromEv(_event('reply', [])).isReply(), isTrue);
  });

  test('old ratings are told apart from normal reactions', () {
    bool isUnRate(List<List<String>> tags, int kind) =>
        ExtendedEvent.fromEv(_event('+', tags, kind: kind)).isUnRate();

    expect(isUnRate([_rating], EventKind.REACTION), isTrue);
    expect(isUnRate([], EventKind.REACTION), isFalse);
    expect(isUnRate([_rating], EventKind.TEXT_NOTE), isFalse);
  });
}
