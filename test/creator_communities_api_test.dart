import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/repositories/creator_communities_api.dart';
import 'package:yaki_pro/utils/utils.dart';

void main() {
  final groupId = GroupId('g', 'wss://premium.yakihonne.com');
  late List<(String, String, Map<String, dynamic>?)> sent;
  late List<CommunityApiAnswer> answers;
  late int renewals;
  late bool canRenew;

  Event signed(int kind) => Event.withoutSignature(
    kind: kind,
    pubkey: 'me',
    content: '',
    createdAt: 1,
    tags: const [],
  );

  CreatorCommunitiesApi api() => CreatorCommunitiesApi(
    request: (method, path, data) async {
      sent.add((method, path, data));
      return answers.removeAt(0);
    },
    renewSession: () async {
      renewals++;
      return canRenew;
    },
  );

  EventSigner newSigner() {
    final keys = Keychain.generate();
    return Bip340EventSigner(keys.private, keys.public);
  }

  setUp(() {
    currentSigner = newSigner();
    sent = [];
    answers = [];
    renewals = 0;
    canRenew = true;
  });
  tearDown(() => currentSigner = null);

  test('reads the numbers and skips what makes no sense', () async {
    answers = [
      (
        status: 200,
        body: {
          'communities': [
            {
              'relay': 'wss://premium.yakihonne.com/',
              'group_id': 'g',
              'settings': {'auto_sync': false, 'grace_days': 7},
              'codes': {'free': 6},
              'waiting': [
                {'pubkey': 'a', 'since': 5, 'profile': null},
                {'since': 6},
                'x',
              ],
              'to_remove': [
                {'pubkey': 'b', 'ended_at': 7, 'due': false},
              ],
            },
            {'group_id': 'no relay'},
            null,
          ],
          'active_subscribers': [
            {'pubkey': 'a'},
            {},
          ],
        },
      ),
    ];
    final data = (await api().load())!;
    final community = data.communities[groupId]!;
    expect(data.communities, hasLength(1));
    expect(community.isAutoSync, isFalse);
    expect(community.graceDays, 7);
    expect(community.missingCodes, 4);
    expect(community.waiting.single.at, 5);
    expect(community.ended.single.isDue, isFalse);
    expect(data.activeSubscribers, ['a']);
    expect(sent.single.$2, '/api/v1/creator/communities');
  });

  test('an unusable answer is unknown, not empty', () async {
    answers = [
      (status: 200, body: 'html'),
      (status: 500, body: null),
      (status: 200, body: <String, dynamic>{}),
    ];
    final client = api();
    for (var i = 0; i < 3; i++) {
      expect(await client.load(), isNull);
    }
  });

  test('logs in again after a 401 and repeats the call once', () async {
    answers = [
      (status: 401, body: null),
      (status: 200, body: {'communities': <Object>[]}),
    ];
    expect(await api().load(), isNotNull);
    expect(renewals, 1);
    expect(sent, hasLength(2));
  });

  test('gets a code for the premium relay, also after a 401', () async {
    answers = [
      (status: 401, body: null),
      (status: 200, body: {'code': 'entry-code'}),
    ];
    expect(await api().premiumRelayCode(), 'entry-code');
    expect(renewals, 1);
    expect(sent.toSet(), {('GET', '/api/v1/premium-relay/invite-code', null)});
    for (final answer in <CommunityApiAnswer>[
      (status: 404, body: {'message': 'No invitation code available'}),
      (status: 200, body: {'code': ''}),
      (status: 200, body: {'code': 5}),
      (status: 200, body: null),
    ]) {
      answers = [answer];
      expect(await api().premiumRelayCode(), isNull);
    }
  });

  test('gives up when the second answer is a 401 too', () async {
    answers = [(status: 401, body: null), (status: 401, body: null)];
    expect(await api().load(), isNull);
    expect(renewals, 1);
  });

  test('does not repeat when logging in fails', () async {
    canRenew = false;
    answers = [(status: 401, body: null)];
    expect(await api().load(), isNull);
    expect(sent, hasLength(1));
  });

  test('never repeats a call for another account', () async {
    final client = CreatorCommunitiesApi(
      request: (method, path, data) async {
        sent.add((method, path, data));
        return (status: 401, body: null);
      },
      renewSession: () async {
        currentSigner = newSigner();
        return true;
      },
    );
    expect((await client.saveSettings(groupId, graceDays: 3)).isDone, isFalse);
    expect(sent, hasLength(1));
  });

  test('sends exactly the fields the API expects', () async {
    answers = List.filled(4, (status: 200, body: <String, dynamic>{})).toList();
    final client = api();
    await client.sendCodes(groupId, codes: signed(9009), admins: signed(39001));
    await client.sendCodes(groupId, codes: signed(9009));
    await client.sendSync(groupId, [signed(9000), signed(9001)]);
    await client.saveSettings(groupId, isAutoSync: false);

    expect(sent.map((s) => s.$2.split('/').last), [
      'community-codes',
      'community-codes',
      'community-sync',
      'community-settings',
    ]);
    expect(sent[0].$3!.keys, ['relay', 'group_id', 'event', 'admins_event']);
    expect(sent[1].$3!.keys, ['relay', 'group_id', 'event']);
    expect(sent[2].$3!['events'], hasLength(2));
    expect(sent[3].$3, {
      'relay': 'wss://premium.yakihonne.com',
      'group_id': 'g',
      'auto_sync': false,
    });
  });

  test('passes on the error code of the API', () async {
    answers = [
      (status: 403, body: {'error': 'not_creator'}),
    ];
    final result = await api().sendSync(groupId, []);
    expect(result.isDone, isFalse);
    expect(result.error, 'not_creator');
  });
}
