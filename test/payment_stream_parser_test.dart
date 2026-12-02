import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/common/functions/payment_stream_parser.dart';

Stream<List<int>> _chunks(List<List<int>> chunks) =>
    Stream.fromIterable(chunks);

void main() {
  group('parseSseJsonEvents', () {
    test('reassembles a data line split across chunks', () async {
      final bytes = utf8.encode('data: {"status":"paid"}\n\n');
      final events = await parseSseJsonEvents(
        _chunks([bytes.sublist(0, 9), bytes.sublist(9, 17), bytes.sublist(17)]),
      ).toList();

      expect(events, [
        {'status': 'paid'},
      ]);
    });

    test('keeps a multi-byte character split across chunks intact', () async {
      final bytes = utf8.encode('data: {"note":"héllo ⚡"}\n');
      final bolt = bytes.indexOf(0xE2);
      final events = await parseSseJsonEvents(
        _chunks([bytes.sublist(0, bolt + 1), bytes.sublist(bolt + 1)]),
      ).toList();

      expect(events.single['note'], 'héllo ⚡');
    });

    test('emits several events delivered in one chunk', () async {
      final events = await parseSseJsonEvents(
        _chunks([
          utf8.encode('data: {"a":1}\n\n: ping\ndata: {"b":2}\r\n\r\n'),
        ]),
      ).toList();

      expect(events, [
        {'a': 1},
        {'b': 2},
      ]);
    });

    test('skips malformed and non-object payloads', () async {
      final events = await parseSseJsonEvents(
        _chunks([
          utf8.encode('data: {broken\ndata: [1,2]\ndata:\ndata: {"ok":true}\n'),
        ]),
      ).toList();

      expect(events, [
        {'ok': true},
      ]);
    });

    test('propagates transport errors to the listener', () async {
      final controller = StreamController<List<int>>();
      final received = <Map<String, dynamic>>[];
      final done = Completer<Object>();

      parseSseJsonEvents(controller.stream).listen(
        received.add,
        onError: done.complete,
      );
      controller.add(utf8.encode('data: {"a":1}\n'));
      controller.addError(StateError('connection reset'));

      expect(await done.future, isA<StateError>());
      expect(received, [
        {'a': 1},
      ]);
      await controller.close();
    });
  });

  group('parseNextSubscription', () {
    test('reads unix seconds as a number', () {
      expect(
        parseNextSubscription(1700000000),
        DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000),
      );
      expect(
        parseNextSubscription(1700000000.0),
        DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000),
      );
    });

    test('reads unix seconds sent as a string', () {
      expect(
        parseNextSubscription('1700000000'),
        DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000),
      );
    });

    test('returns null instead of throwing on anything else', () {
      expect(parseNextSubscription(null), isNull);
      expect(parseNextSubscription('soon'), isNull);
      expect(parseNextSubscription({'a': 1}), isNull);
    });
  });
}
