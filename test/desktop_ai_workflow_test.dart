import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/energy_mapper_cubit/energy_mapper_cubit.dart';
import 'package:yaki_pro/logic/second_reader_cubit/second_reader_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/usage_limit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';

const limit = UsageLimit(UsageLimitKind.exhausted, 'Synthetic quota');
final article = List.filled(55, 'synthetic').join(' ');
final response = <String, dynamic>{
  'reactions': [
    {'paragraphIndex': 0, 'comment': 'Synthetic feedback'},
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'sr_reactions_skeptic': '[{"comment":"legacy"}]',
    });
    prefs = await SharedPreferences.getInstance();
  });

  test('reader scopes cached feedback to account and exact article', () async {
    var calls = 0;
    SecondReaderCubit create(String owner) => SecondReaderCubit(
      owner: owner,
      request: (_, _) async {
        calls++;
        return response;
      },
      cachedLimit: () => null,
      refreshUsage: () {},
    );
    final first = create('account-a');
    await first.selectPersona(secondReaderPersonas.first, article);
    expect(first.state.reactions.single.comment, 'Synthetic feedback');
    first.ignore(first.state.reactions.single);
    await first.close();
    final same = create('account-a');
    await same.selectPersona(secondReaderPersonas.first, article);
    expect(same.state.reactions.single.status, ReactionStatus.ignored);
    expect(calls, 1);
    await same.selectPersona(secondReaderPersonas.first, '$article changed');
    expect(calls, 2);
    await same.close();
    final other = create('account-b');
    await other.selectPersona(secondReaderPersonas.first, article);
    expect(calls, 3);
    expect(prefs.getString('sr_reactions_skeptic'), contains('legacy'));
    await other.close();
  });

  test(
    'reader handles short input, quota, failure and stale responses',
    () async {
      var active = true;
      var notices = 0;
      var requests = 0;
      final pending = Completer<Map<String, dynamic>?>();
      final reader = SecondReaderCubit(
        owner: 'a',
        isEditorActive: () => active,
        request: (_, _) {
          requests++;
          return pending.future;
        },
        cachedLimit: () => null,
        checkLimit: () async => null,
        refreshUsage: () {},
        showLimit: (_) => notices++,
      );
      await reader.selectPersona(secondReaderPersonas.first, 'short');
      expect(reader.state.error, 'min_words');
      final operation = reader.selectPersona(
        secondReaderPersonas.first,
        article,
      );
      expect(reader.state.isAnalyzing, isTrue);
      await reader.selectPersona(secondReaderPersonas[1], article);
      expect(requests, 1);
      active = false;
      pending.complete(response);
      await operation;
      expect(reader.state.reactions, isEmpty);
      expect(
        prefs.getKeys().where((key) => key.startsWith('sr_reactions_v2_')),
        isEmpty,
      );
      await reader.close();
      final blocked = SecondReaderCubit(
        owner: 'b',
        cachedLimit: () => limit,
        showLimit: (_) => notices++,
        request: (_, _) async {
          requests++;
          return response;
        },
      );
      await blocked.selectPersona(secondReaderPersonas.first, article);
      expect(notices, 1);
      expect(requests, 1);
      await blocked.close();
      final failed = SecondReaderCubit(
        owner: 'c',
        cachedLimit: () => null,
        request: (_, _) async => null,
        checkLimit: () async => null,
      );
      await failed.selectPersona(secondReaderPersonas.first, article);
      expect(failed.state.isAnalyzing, isFalse);
      expect(failed.state.error, isNotNull);
      await failed.close();
    },
  );

  test('energy results are invalidated on replacement and dismissal', () async {
    final first = Completer<Map<String, dynamic>?>();
    final second = Completer<Map<String, dynamic>?>();
    var calls = 0;
    var refreshes = 0;
    final cubit = EnergyMapperCubit(
      request: (_) => ++calls == 1 ? first.future : second.future,
      cachedLimit: () => null,
      refreshUsage: () => refreshes++,
    );
    final old = cubit.analyze('old');
    final current = cubit.analyze('new');
    first.complete({'summary': 'old', 'sentences': []});
    await old;
    expect(cubit.state.isLoading, isTrue);
    await cubit.close();
    second.complete({'summary': 'new', 'sentences': []});
    await current;
    expect(refreshes, 0);
  });

  test('reader suppresses late failures and reports confirmed quota', () async {
    var notices = 0;
    final pendingLimit = Completer<UsageLimit?>();
    final reader = SecondReaderCubit(
      owner: 'account',
      cachedLimit: () => null,
      request: (_, _) async => null,
      checkLimit: () => pendingLimit.future,
      showLimit: (_) => notices++,
    );
    final request = reader.selectPersona(secondReaderPersonas.first, article);
    await Future<void>.delayed(Duration.zero);
    await reader.close();
    pendingLimit.complete(limit);
    await request;
    expect(notices, 0);
    final rejected = SecondReaderCubit(
      owner: 'account',
      cachedLimit: () => null,
      request: (_, _) async => null,
      checkLimit: () async => limit,
      showLimit: (_) => notices++,
    );
    await rejected.selectPersona(secondReaderPersonas.first, article);
    expect(notices, 1);
    expect(rejected.state.isAnalyzing, isFalse);
    expect(rejected.state.error, isNull);
    await rejected.close();
  });

  test('energy handles empty input, quota and failed response', () async {
    var notices = 0;
    var calls = 0;
    final blocked = EnergyMapperCubit(
      cachedLimit: () => limit,
      showLimit: (_) => notices++,
      request: (_) async {
        calls++;
        return null;
      },
    );
    await blocked.analyze('');
    expect(blocked.state.isEmpty, isTrue);
    await blocked.analyze('text');
    expect(notices, 1);
    expect(calls, 0);
    await blocked.close();
    final failed = EnergyMapperCubit(
      cachedLimit: () => null,
      request: (_) async => null,
      checkLimit: () async => null,
    );
    await failed.analyze('text');
    expect(failed.state.error, isNotNull);
    expect(failed.state.isLoading, isFalse);
    await failed.close();
  });
}
