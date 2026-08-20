import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/analytics_cubit/analytics_cubit.dart';

void main() {
  test('returns true as soon as the condition holds', () async {
    var ticks = 0;
    final ok = await pollUntil(
      ready: () => ++ticks > 3,
      timeout: const Duration(seconds: 5),
      interval: const Duration(milliseconds: 1),
    );
    expect(ok, isTrue);
  });

  test('gives up at the deadline instead of hanging', () async {
    final ok = await pollUntil(
      ready: () => false,
      timeout: const Duration(milliseconds: 30),
      interval: const Duration(milliseconds: 1),
    );
    expect(ok, isFalse);
  });

  test('quorum is half the relays, floor of two', () {
    expect(relayQuorum(0), 0);
    expect(relayQuorum(1), 1);
    expect(relayQuorum(4), 2);
    expect(relayQuorum(9), 5);
  });
}
