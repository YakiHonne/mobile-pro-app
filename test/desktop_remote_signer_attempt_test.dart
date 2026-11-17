import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/remote_signer_attempt.dart';

void main() {
  test('remote attempt rejects late callbacks after transition and reuse', () {
    final first = Object();
    final candidate = Object();
    Object? current = first;
    var revision = 0;
    var active = true;
    final guard = RemoteSignerAttempt<Object>(
      currentSigner: () => current,
      revision: () => revision,
      isActive: () => active,
    );
    expect(guard.isCurrent, isTrue);
    current = candidate;
    revision++;
    expect(guard.isCurrent, isFalse);
    guard.adopt(candidate);
    expect(guard.isCurrent, isTrue);
    current = first;
    revision++;
    expect(guard.isCurrent, isFalse);
    current = candidate;
    revision++;
    expect(guard.isCurrent, isFalse);
    active = false;
    guard.adopt(candidate);
    expect(guard.isCurrent, isFalse);
  });
}
