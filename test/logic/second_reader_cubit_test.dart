import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/second_reader_cubit/second_reader_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';

final _article = List.filled(60, 'word').join(' ');
final _editedArticle = '$_article extra';
final _persona = secondReaderPersonas.first;

Map<String, dynamic> _reactions(String comment) => {
  'reactions': [
    {'paragraphIndex': 0, 'comment': comment},
  ],
};

void main() {
  late int analyzeCalls;
  late String pubkey;

  SecondReaderCubit build({
    Future<Map<String, dynamic>?> Function()? analyze,
  }) => SecondReaderCubit(
    analyze: ({required article, required personaId}) {
      analyzeCalls++;
      return (analyze ?? () async => _reactions('first'))();
    },
    pubkey: () => pubkey,
    checkLimit: () async => null,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    subscriptionCubit = SubscriptionCubit(fetchUsage: () async => null);
    analyzeCalls = 0;
    pubkey = 'pubkey-a';
  });

  test('a null analysis is a failure, not an empty cached success', () async {
    final cubit = build(analyze: () async => null);

    await cubit.selectPersona(_persona, _article);

    expect(cubit.state.error, 'error');
    expect(cubit.state.isAnalyzing, isFalse);
    expect(cubit.state.view, SecondReaderView.picker);
    expect(
      prefs.getKeys().where((k) => k.startsWith('sr_reactions_')),
      isEmpty,
    );

    await cubit.selectPersona(_persona, _article);
    expect(analyzeCalls, 2, reason: 'the failure must not have been cached');
  });

  test('a repeat tap while analysing does not start a second request', () async {
    final pending = Completer<Map<String, dynamic>?>();
    final cubit = build(analyze: () => pending.future);

    final first = cubit.selectPersona(_persona, _article);
    await cubit.selectPersona(_persona, _article);
    expect(analyzeCalls, 1);

    pending.complete(_reactions('done'));
    await first;
    expect(cubit.state.reactions.single.comment, 'done');
  });

  test('reactions are reused for the same account and article', () async {
    await build().selectPersona(_persona, _article);
    expect(analyzeCalls, 1);

    final reopened = build();
    await reopened.selectPersona(_persona, _article);

    expect(analyzeCalls, 1);
    expect(reopened.state.view, SecondReaderView.active);
    expect(reopened.state.reactions.single.comment, 'first');
  });

  test('an edited article does not reuse the old reactions', () async {
    final cubit = build();
    await cubit.selectPersona(_persona, _article);
    cubit.switchToPicker();

    await cubit.selectPersona(_persona, _editedArticle);

    expect(analyzeCalls, 2);
  });

  test('another account does not see the previous account reactions', () async {
    await build().selectPersona(_persona, _article);

    pubkey = 'pubkey-b';
    final other = build(analyze: () async => _reactions('for b'));
    await other.selectPersona(_persona, _article);

    expect(analyzeCalls, 2);
    expect(other.state.reactions.single.comment, 'for b');
  });

  test('clearAllReactions wipes every account and article', () async {
    await build().selectPersona(_persona, _article);
    pubkey = 'pubkey-b';
    await build().selectPersona(_persona, _editedArticle);

    await SecondReaderCubit.clearAllReactions();

    expect(
      prefs.getKeys().where((k) => k.startsWith('sr_reactions_')),
      isEmpty,
    );
    expect(prefs.getString('sr_last_persona_id'), isNotNull);
  });

  test('content hash is stable and sensitive to edits', () {
    expect(
      secondReaderContentHash(_article),
      secondReaderContentHash('$_article  '),
    );
    expect(
      secondReaderContentHash(_article),
      isNot(secondReaderContentHash(_editedArticle)),
    );
  });
}
