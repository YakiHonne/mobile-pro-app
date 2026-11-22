import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/n01_link_fixture.dart';
import 'support/n01_forwarding_fixture.dart';

String link(String c) => 'yaki-fixture:note/${c * 64}';
Future<void> tick() => Future<void>.delayed(Duration.zero);

void main() {
  test(
    'bounded startup FIFO, strict syntax and in-flight deduplication',
    () async {
      final seen = <String>[];
      final gate = Completer<void>();
      final queue = N01LinkFixture((id, current) async {
        seen.add(id);
        if (seen.length == 1) await gate.future;
      }, capacity: 2);
      expect(queue.receive(link('a')), Intake.accepted);
      expect(queue.receive(link('a')), Intake.duplicate);
      expect(queue.receive(link('b')), Intake.accepted);
      expect(queue.receive(link('c')), Intake.full);
      for (final bad in [
        '',
        'nostr:note1x',
        '${link('a')}?x=1',
        link('A'),
        ' ${link('a')}',
        'yaki-fixture://note/${'a' * 64}',
      ]) {
        expect(queue.receive(bad), Intake.invalid);
      }
      queue.setReady();
      expect(queue.receive(link('a')), Intake.duplicate);
      expect(queue.receive(link('c')), Intake.accepted);
      gate.complete();
      await tick();
      await tick();
      expect(seen, ['a' * 64, 'b' * 64, 'c' * 64]);
      expect(queue.outcomes, [
        Delivery.delivered,
        Delivery.delivered,
        Delivery.delivered,
      ]);
      expect(
        queue.receive(link('a')),
        Intake.accepted,
      ); // no permanent deduplication
      await tick();
      queue.dispose();
    },
  );

  test(
    'transition and disposal invalidate active work and clear queued work',
    () async {
      final gate = Completer<void>();
      final applied = <String>[];
      final queue = N01LinkFixture((id, current) async {
        await gate.future;
        if (current()) applied.add(id);
      });
      queue.setReady();
      queue.receive(link('a'));
      queue.receive(link('b'));
      queue.transition(ready: false);
      gate.complete();
      await tick();
      expect(applied, isEmpty);
      expect(queue.pending, 0);
      expect(queue.outcomes, [Delivery.stale]);
      queue.receive(link('c'));
      queue.dispose();
      queue.setReady();
      expect(queue.receive(link('d')), Intake.disposed);
      expect(queue.pending, 0);
    },
  );

  test(
    'failure is reported without automatic retry and next item runs',
    () async {
      final seen = <String>[];
      final queue = N01LinkFixture((id, current) async {
        seen.add(id);
        if (seen.length == 1) throw StateError('synthetic');
      });
      queue.receive(link('a'));
      queue.receive(link('b'));
      queue.setReady();
      await tick();
      await tick();
      expect(seen, ['a' * 64, 'b' * 64]);
      expect(queue.outcomes, [Delivery.failed, Delivery.delivered]);
      queue.dispose();
    },
  );

  testWidgets('synthetic route navigates in desktop and phone sized fixtures', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final queue = N01LinkFixture((id, current) async {
      if (current()) {
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) =>
                Scaffold(body: Text('Synthetic note ${id.substring(0, 1)}')),
          ),
        );
      }
    });
    addTearDown(queue.dispose);
    for (final size in [
      const Size(1200, 800),
      const Size(390, 844),
      const Size(768, 1024),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          navigatorKey: navigator,
          home: const Scaffold(body: Text('Home')),
        ),
      );
      queue.setReady();
      expect(queue.receive(link('a')), Intake.accepted);
      await tester.pumpAndSettle();
      expect(find.text('Synthetic note a'), findsOneWidget);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
    }
    await tester.binding.setSurfaceSize(null);
  });

  test(
    'independent receivers and failed forwarding do not imply process guarantees',
    () async {
      final deliveries = <String>[];
      N01LinkFixture receiver(String name) =>
          N01LinkFixture((id, current) async {
            if (current()) deliveries.add(name);
          })..setReady();
      final first = receiver('first');
      final second = receiver('second');
      // A fake forwarding failure leaves retry as an explicit caller choice.
      Future<bool> forward() async => false;
      if (!await forward()) {
        first.receive(link('a'));
        second.receive(link('a'));
      }
      await tick();
      expect(deliveries, ['first', 'second']);
      first.dispose();
      second.dispose();
    },
  );

  test(
    'forward acknowledgement loss stays ambiguous without fallback delivery',
    () {
      final deliveries = <String>[];
      final owner = FixtureOwner(deliveries.add);
      final forwarder = FixtureForwarder(owner);
      expect(
        forwarder.send('one', loseAcknowledgement: true),
        ForwardResult.uncertain,
      );
      expect(deliveries, ['one']);
      // Explicit retry to the same live in-memory owner is deduplicated.
      expect(forwarder.send('one'), ForwardResult.acknowledged);
      expect(deliveries, ['one']);
      owner.alive = false;
      expect(forwarder.send('two'), ForwardResult.unavailable);
      expect(deliveries, ['one']);
      // A restarted owner has no durable receipt and cannot deduplicate a retry.
      final restarted = FixtureOwner(deliveries.add);
      expect(
        FixtureForwarder(restarted).send('one'),
        ForwardResult.acknowledged,
      );
      expect(deliveries, ['one', 'one']);
    },
  );

  test(
    'rapid arrivals stay bounded and invalidation prevents later application',
    () async {
      final gate = Completer<void>();
      final applied = <String>[];
      final queue = N01LinkFixture((id, current) async {
        await gate.future;
        if (current()) applied.add(id);
      }, capacity: 2)..setReady();
      expect(queue.receive(link('a')), Intake.accepted);
      expect(queue.receive(link('b')), Intake.accepted);
      expect(queue.receive(link('c')), Intake.accepted);
      expect(queue.receive(link('d')), Intake.full);
      expect(queue.receive(link('c')), Intake.duplicate);
      queue.transition(ready: true);
      gate.complete();
      await tick();
      expect(applied, isEmpty);
      expect(queue.pending, 0);
      expect(queue.outcomes, [Delivery.stale]);
      queue.dispose();
    },
  );
}
