import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/analytics_cubit/analytics_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';

void main() {
  final keys = Keychain.generate();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    currentSigner = Bip340EventSigner(keys.private, keys.public);
    currentUserRelayList = UserRelayList(
      pubkey: keys.public,
      relays: {},
      createdAt: 0,
      refreshedTimestamp: 0,
    );
  });

  test('reset() cancels an in-flight sync before it writes anything', () async {
    final started = Completer<void>();
    final page = Completer<List<Event>>();
    var calls = 0;
    final cubit = AnalyticsCubit(
      fetchPage:
          ({required kinds, authors, pTags, required until, since, required limit}) {
            calls++;
            if (!started.isCompleted) started.complete();
            return page.future;
          },
    );

    final sync = cubit.initialize();
    await started.future;

    cubit.reset();
    page.complete([]);
    // A stale run that wasn't cancelled would carry on to the live
    // subscription, which throws here because no relay pool exists.
    await sync;

    expect(calls, 1, reason: 'no further pages after the reset');
    expect(cubit.state, const AnalyticsState());
    expect(
      prefs.getKeys().where(
        (k) => k.contains('cursor_authored') || k.contains('last_synced_at'),
      ),
      isEmpty,
    );
    await cubit.close();
  });
}
