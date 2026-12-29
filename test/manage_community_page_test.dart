import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/logic/creator_communities_cubit/creator_communities_cubit.dart';
import 'package:yaki_pro/logic/manage_community_cubit/manage_community_cubit.dart';
import 'package:yaki_pro/logic/metadata_cubit/metadata_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/models/creator_community.dart';
import 'package:yaki_pro/models/creator_community_data.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/theme/theme.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/communities/community_page.dart';
import 'package:yaki_pro/views/communities/widgets/manage/community_basics_fields.dart';

final _me = '1' * 64;
final _bob = 'b' * 64;
final _carol = 'c' * 64;
final _groupId = GroupId('studio', 'wss://premium.yakihonne.com');

class _Metadata extends Cubit<MetadataState> implements MetadataCubit {
  _Metadata(super.initialState);

  @override
  void requestMetadata(String pubkey) {}

  @override
  Metadata? getMemoryMetadata(String pubkey) => state.metadataCache[pubkey];

  @override
  Future<Metadata?> getFutureMetadata(
    String pubkey, {
    bool? forceSearch,
    bool forceTimeout = false,
  }) async => state.metadataCache[pubkey];

  @override
  Future<List<Metadata>> searchCacheMetadatas(String search) async => [
    for (final person in state.metadataCache.values)
      if (person.displayName.toLowerCase().contains(search)) person,
  ];

  @override
  Future<List<Metadata>> searchCacheMetadatasFromContactList(String search) =>
      searchCacheMetadatas(search);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Theme extends Cubit<ThemeState> implements ThemeCubit {
  _Theme(super.initialState);

  @override
  bool get isDark => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Answers with [results] and notes what was asked.
class _Manage extends Cubit<ManageCommunityState>
    implements ManageCommunityCubit {
  _Manage(super.initialState, {this.isAccessLocked = false});

  final List<Object> asked = [];
  final List<ManageResult> results = [];

  @override
  final bool isAccessLocked;

  @override
  bool Function() get isForSubscribers =>
      () => isInSubscription;

  bool isInSubscription = false;

  @override
  String? get me => _me;

  ManageResult _answer(Object what) {
    asked.add(what);
    return results.isEmpty ? ManageResult.done : results.removeAt(0);
  }

  @override
  Future<void> load() async => asked.add('load');

  @override
  Future<void> loadInvites() async => asked.add('loadInvites');

  @override
  void setName(String value) =>
      emit(state.copyWith(infoEdits: state.infoEdits.copyWith(name: value)));

  @override
  void setAbout(String value) =>
      emit(state.copyWith(infoEdits: state.infoEdits.copyWith(about: value)));

  @override
  void setInviteOnly({required bool isInviteOnly}) => emit(
    state.copyWith(
      accessEdits: CommunityAccessEdits(isInviteOnly: isInviteOnly),
    ),
  );

  @override
  void setPost(CommunityPostType type, {required bool isAllowed}) => emit(
    state.copyWith(accessEdits: CommunityAccessEdits(posts: {type: isAllowed})),
  );

  @override
  Future<ManageResult> saveInfo() async => _answer('saveInfo');

  @override
  Future<ManageResult> saveAccess({bool isPublicConfirmed = false}) async =>
      _answer(('saveAccess', isPublicConfirmed));

  @override
  Future<ManageResult> addMember(String pubkey) async =>
      _answer(('add', pubkey));

  @override
  Future<ManageResult> setRole(String pubkey, String? role) async =>
      _answer(('role', pubkey, role));

  @override
  Future<ManageResult> removeMember(String pubkey) async =>
      _answer(('remove', pubkey));

  @override
  Future<({String? link, ManageResult result})> createInvite() async {
    final result = _answer('invite');
    return (
      result: result,
      link: result == ManageResult.done ? 'https://link/new' : null,
    );
  }

  @override
  Future<String?> linkOf(CommunityInvite invite) async =>
      'https://link/${invite.code}';

  @override
  Future<ManageResult> deleteCommunity() async {
    onDelete?.call();
    await deleting;
    return _answer('delete');
  }

  VoidCallback? onDelete;
  Future<void>? deleting;

  @override
  Future<ManageResult> finishDeleting() async => _answer('finish');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Communities extends Cubit<CreatorCommunitiesState>
    implements CreatorCommunitiesCubit {
  _Communities(super.initialState, this.manager);

  final _Manage manager;

  @override
  bool worksWithSubscriptions(GroupId groupId) => true;

  @override
  ManageCommunityCubit manage(CreatorCommunity community) => manager;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Set<GroupId> _others(int i) => {GroupId('$i', _groupId.relay)};

Event _event(int kind, List<List<String>> tags) => Event.withoutSignature(
  kind: kind,
  pubkey: 'a' * 64,
  content: '',
  createdAt: 1,
  tags: [
    ['d', 'studio'],
    ...tags,
  ],
);

GroupInfo _info([List<String> flags = const []]) => GroupInfo.fromEvent(
  _event(39000, [
    ['name', 'Studio Lina'],
    ['about', 'Behind the scenes'],
    for (final flag in flags) [flag],
  ]),
  _groupId.relay,
)!;

const _subscriberFlags = ['private', 'restricted', 'closed'];

ManageCommunityState _state({
  List<String> flags = const [],
  List<CommunityInvite> invites = const [],
  ManageStatus status = ManageStatus.ready,
  ManageStatus invitesStatus = ManageStatus.ready,
  bool isLoaded = true,
}) => ManageCommunityState(
  status: status,
  info: isLoaded ? _info(flags) : null,
  admins: isLoaded
      ? GroupAdmins.fromEvent(
          _event(39001, [
            ['p', _me, 'admin'],
            ['p', _carol, 'moderator'],
          ]),
          _groupId.relay,
        )
      : null,
  members: isLoaded
      ? GroupMembers.fromEvent(
          _event(39002, [
            for (final person in [_me, _bob, _carol]) ['p', person],
          ]),
          _groupId.relay,
        )
      : null,
  invites: invites,
  invitesStatus: invitesStatus,
);

void main() {
  late _Manage manage;
  late _Communities communities;
  late List<String> copied;

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
    copied = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
    metadataCubit = _Metadata(
      MetadataState(
        metadataCache: {
          for (final MapEntry(:key, :value) in {
            _me: 'Lina Park',
            _bob: 'Bob Turner',
            _carol: 'Carol Diaz',
            'd' * 64: 'Omar Haddad',
          }.entries)
            key: Metadata.empty(pubkey: key).copyWith(displayName: value),
        },
        nip05Status: const {},
      ),
    );
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Opens the page the way the user does, from the community page.
  Future<void> show(
    WidgetTester tester,
    ManageCommunityState state, {
    bool isForSubscribers = false,
    CreatorCommunityData? data,
    bool arePlansKnown = true,
    double textScale = 1,
    double height = 900,
    bool isDark = true,
  }) async {
    tester.view.physicalSize = Size(360, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    manage = _Manage(
      state,
      isAccessLocked:
          isForSubscribers || state.info?.type == CommunityType.subscribers,
    )..isInSubscription = isForSubscribers;
    final community = CreatorCommunity(
      groupId: _groupId,
      info: state.info ?? _info(),
      isForSubscribers: isForSubscribers,
      data: data,
    );
    communities = _Communities(
      CreatorCommunitiesState(
        isLoading: false,
        communities: [community],
        activeSubscribers: 5,
        arePlansKnown: arePlansKnown,
      ),
      manage,
    );
    addTearDown(communities.close);
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        child: TranslationProvider(
          child: MultiBlocProvider(
            providers: [
              BlocProvider<MetadataCubit>.value(value: metadataCubit),
              BlocProvider<ThemeCubit>(
                create: (_) => _Theme(
                  ThemeState(
                    textScaleFactor: 1,
                    mode: AppThemeMode.graphite,
                    theme: ThemeData(),
                    primaryColor: kMainColor,
                  ),
                ),
              ),
            ],
            child: MaterialApp(
              key: UniqueKey(),
              theme: AppPreferredThemes.toFluid(
                isDark ? AppPreferredThemes.dark() : AppPreferredThemes.light(),
              ),
              navigatorKey: YNavigator.navigatorKey,
              locale: LocaleSettings.currentLocale.flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: ResponsiveBreakpoints.builder(
                  breakpoints: kResponsiveBreakpoints,
                  child: BotToastInit()(context, child),
                ),
              ),
              home: const Scaffold(body: Text('The list')),
            ),
          ),
        ),
      ),
    );
    unawaited(
      YNavigator.navigatorKey.currentState!.push(
        CommunityPage.route(community, communities),
      ),
    );
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text(t.cm_manage),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tester.tap(find.text(t.cm_manage));
    await settle(tester);
    await settle(tester);
  }

  Future<void> tapTab(WidgetTester tester, int index) async {
    final labels = [t.cm_info, t.cm_access, t.cm_members_title, t.cm_invites];
    final tabs =
        tester.state<State>(find.byType(TabBarView)).context.widget
            as TabBarView;
    expect(find.text(labels[index]), findsWidgets);
    tabs.controller!.animateTo(index);
    await settle(tester);
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.pump();
    await tester.tap(find.text(label).last);
    await settle(tester);
  }

  Future<void> clearToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
  }

  bool isEnabled(WidgetTester tester, String label) =>
      tester
          .widget<TextButton>(
            find.ancestor(
              of: find.text(label),
              matching: find.byWidgetPredicate((w) => w is TextButton),
            ),
          )
          .onPressed !=
      null;

  testWidgets('opens from the community page and saves a new name', (
    tester,
  ) async {
    await show(tester, _state());
    expect(manage.asked, contains('load'));
    expect(find.text('Manage community'), findsOne);
    expect(find.text('Studio Lina'), findsNWidgets(2));
    expect(find.text('Behind the scenes'), findsOne);
    expect(isEnabled(tester, 'Save'), isFalse);
    await tester.enterText(find.byType(TextField).first, 'New name');
    await tester.pump();
    expect(isEnabled(tester, 'Save'), isTrue);
    await tapButton(tester, 'Save');
    expect(manage.asked, contains('saveInfo'));
    expect(find.text('Changes saved'), findsOne);
    await clearToasts(tester);
  });

  for (final MapEntry(:key, :value) in {
    ManageResult.refused: 'The relay refused this.',
    ManageResult.signInNeeded: 'Sign in to this relay first',
    ManageResult.notSigned: 'That didn’t work. Please try again.',
    ManageResult.noAnswer: 'The relay didn’t answer. Please try again.',
    ManageResult.notAllowed: 'You can’t do this. Your role may have changed.',
  }.entries) {
    testWidgets('tells the user about ${key.name}', (tester) async {
      await show(tester, _state());
      await tester.enterText(find.byType(TextField).first, 'New name');
      await tester.pump();
      manage.results.add(key);
      await tapButton(tester, 'Save');
      expect(find.text(value), findsOne);
      expect(find.text('New name'), findsWidgets);
      await clearToasts(tester);
    });
  }

  testWidgets('shows a name that was changed elsewhere', (tester) async {
    await show(tester, _state());
    manage.emit(
      manage.state.copyWith(
        info: GroupInfo.fromEvent(
          _event(39000, [
            ['name', 'Changed elsewhere'],
          ]),
          _groupId.relay,
        ),
      ),
    );
    await settle(tester);
    expect(find.text('Changed elsewhere'), findsOne);
  });

  testWidgets('deletes only after a yes, then leaves both pages', (
    tester,
  ) async {
    await show(tester, _state());
    await tapButton(tester, 'Delete community');
    expect(find.text('Delete Studio Lina?'), findsOne);
    expect(
      find.text(
        'It disappears for everyone, with all its messages. This can’t be undone.',
      ),
      findsOne,
    );
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(manage.asked, isNot(contains('delete')));

    await tapButton(tester, 'Delete community');
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(manage.asked, contains('delete'));
    expect(find.text('Community deleted'), findsOne);
    await settle(tester);
    expect(find.text('The list'), findsOne);
    expect(find.text('Manage community'), findsNothing);
    await clearToasts(tester);
  });

  testWidgets('a refused delete stays on the page', (tester) async {
    await show(tester, _state(flags: _subscriberFlags), isForSubscribers: true);
    manage.results.add(ManageResult.plansUnknown);
    await tapButton(tester, 'Delete community');
    expect(
      find.textContaining('It is also taken out of your subscription.'),
      findsOne,
    );
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.textContaining('so nothing was deleted'), findsOne);
    expect(find.text('Manage community'), findsOne);
    await clearToasts(tester);
  });

  testWidgets('offers to take a deleted community out again', (tester) async {
    await show(tester, _state(flags: _subscriberFlags), isForSubscribers: true);
    manage.results.addAll([
      ManageResult.stillInPlans,
      ManageResult.stillInPlans,
    ]);
    await tapButton(tester, 'Delete community');
    await tester.tap(find.text('Delete'));
    await settle(tester);
    for (var i = 0; i < 2; i++) {
      expect(
        find.text('Studio Lina is deleted, but still in your subscription'),
        findsOne,
      );
      await tester.tap(find.text('Try again').last);
      await settle(tester);
    }
    expect(manage.asked.where((a) => a == 'finish'), hasLength(2));
    await settle(tester);
    expect(find.text('The list'), findsOne);
    await clearToasts(tester);
  });

  testWidgets('access: asks before a private community becomes public', (
    tester,
  ) async {
    await show(tester, _state(flags: ['private', 'closed']));
    await tapTab(tester, 1);
    expect(isEnabled(tester, 'Save'), isFalse);
    await tester.tap(find.text('Public'));
    await tester.pump();
    manage.results.add(ManageResult.confirmPublic);
    await tapButton(tester, 'Save');
    expect(find.text('Make it public?'), findsOne);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(manage.asked, contains(('saveAccess', false)));
    expect(manage.asked, isNot(contains(('saveAccess', true))));

    manage.results.add(ManageResult.confirmPublic);
    await tapButton(tester, 'Save');
    await tester.tap(find.text('Make public'));
    await settle(tester);
    expect(manage.asked, contains(('saveAccess', true)));
    expect(find.text('Changes saved'), findsOne);
    await clearToasts(tester);
  });

  testWidgets('access: a subscriber community points to the setting', (
    tester,
  ) async {
    await show(tester, _state(flags: _subscriberFlags), isForSubscribers: true);
    await tapTab(tester, 1);
    expect(find.text('Members only'), findsOne);
    expect(find.text('Public'), findsNothing);
    expect(find.byType(GlassSwitch), findsNWidgets(4));
    await tester.tap(find.byType(GlassSwitch).first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(manage.state.accessEdits.posts, {CommunityPostType.polls: false});
    await tester.tap(find.text('Open settings'));
    await settle(tester);
    expect(find.text('Part of my subscription'), findsOne);
  });

  testWidgets('access: says what is true when flags and plans differ', (
    tester,
  ) async {
    await show(tester, _state(), isForSubscribers: true);
    await tapTab(tester, 1);
    expect(find.text('Public'), findsOne);
    expect(find.textContaining('Only members can read'), findsNothing);
    expect(find.text('Open settings'), findsOne);

    await show(tester, _state(flags: _subscriberFlags));
    await tapTab(tester, 1);
    expect(find.text('Only members can read it.'), findsOne);
    expect(find.text('Open settings'), findsNothing);
  });

  for (final leavesFirst in [true, false]) {
    testWidgets('never closes the list as well, left first: $leavesFirst', (
      tester,
    ) async {
      await show(tester, _state());
      void tell() {
        communities.emit(communities.state.copyWith(deleted: {_groupId}));
      }

      manage.onDelete = tell;
      if (leavesFirst) {
        tell();
        await tester.pump();
        await tester.tap(find.byIcon(LucideIcons.chevronLeft).last);
      } else {
        await tapButton(tester, 'Delete community');
        await tester.tap(find.text('Delete'));
      }
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        // Every later answer of the list tells the page again.
        communities.emit(
          communities.state.copyWith(deleted: {..._others(i), _groupId}),
        );
      }
      await settle(tester);
      expect(find.text('The list'), findsOne);
      expect(find.text('Manage community'), findsNothing);
      await clearToasts(tester);
    });
  }

  testWidgets('deleting ends well from another tab, and while leaving', (
    tester,
  ) async {
    for (final leaves in [false, true]) {
      await show(tester, _state());
      final deleting = Completer<void>();
      manage.deleting = deleting.future;
      await tapButton(tester, 'Delete community');
      await tester.tap(find.text('Delete'));
      await settle(tester);
      if (leaves) {
        await tester.tap(find.byIcon(LucideIcons.chevronLeft).last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        communities.emit(communities.state.copyWith(deleted: {_groupId}));
      } else {
        await tapTab(tester, 2);
      }
      deleting.complete();
      await settle(tester);
      await settle(tester);
      expect(find.text('The list'), findsOne, reason: 'leaves: $leaves');
      expect(find.text('Manage community'), findsNothing);
      await clearToasts(tester);
    }
  });

  testWidgets('leaving while it deletes also closes the community page', (
    tester,
  ) async {
    await show(tester, _state());
    await tester.tap(find.byIcon(LucideIcons.chevronLeft).last);
    await settle(tester);
    await settle(tester);
    expect(find.text('Manage community'), findsOne);
    communities.emit(communities.state.copyWith(deleted: {_groupId}));
    await settle(tester);
    expect(find.text('The list'), findsOne);
    expect(find.text('Manage community'), findsNothing);
  });

  testWidgets('members: roles, actions and their questions', (tester) async {
    await show(tester, _state());
    await tapTab(tester, 2);
    expect(find.text('Admin'), findsOne);
    expect(find.text('Moderator'), findsOne);
    expect(find.byTooltip('Actions for Lina Park'), findsNothing);

    await tester.tap(find.byTooltip('Actions for Bob Turner'));
    await settle(tester);
    expect(find.text('Remove role'), findsNothing);
    await tester.tap(find.text('Make moderator'));
    await settle(tester);
    expect(manage.asked, contains(('role', _bob, 'moderator')));
    await clearToasts(tester);

    await tester.tap(find.byTooltip('Actions for Bob Turner'));
    await settle(tester);
    await tester.tap(find.text('Make admin'));
    await settle(tester);
    expect(find.text('Make Bob Turner an admin?'), findsOne);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(manage.asked, isNot(contains(('role', _bob, 'admin'))));

    await tester.tap(find.byTooltip('Actions for Carol Diaz'));
    await settle(tester);
    expect(find.text('Make moderator'), findsNothing);
    await tester.tap(find.text('Remove role'));
    await settle(tester);
    expect(manage.asked, contains(('role', _carol, null)));
    await clearToasts(tester);

    await tester.tap(find.byTooltip('Actions for Carol Diaz'));
    await settle(tester);
    await tester.tap(find.text('Remove from community'));
    await settle(tester);
    expect(find.text('Remove Carol Diaz?'), findsOne);
    await tester.tap(find.text('Remove'));
    await settle(tester);
    expect(manage.asked, contains(('remove', _carol)));
    expect(find.text('Carol Diaz was removed'), findsOne);
    await clearToasts(tester);
  });

  testWidgets('members: finds someone by name or npub', (tester) async {
    await show(tester, _state());
    await tapTab(tester, 2);
    // Already a member.
    await tester.enterText(find.byType(TextField), 'bob');
    await settle(tester);
    expect(find.text('Bob Turner'), findsOne);

    final npub = Nip19.encodePubkey('d' * 64);
    for (final query in ['omar', npub, 'nostr:$npub', 'd' * 64]) {
      await tester.enterText(find.byType(TextField), query);
      await settle(tester);
      expect(find.text('Omar Haddad'), findsOne, reason: query);
    }
    await tester.enterText(find.byType(TextField), 'npub1wrong');
    await settle(tester);
    expect(find.text('Omar Haddad'), findsNothing);

    await tester.enterText(find.byType(TextField), 'omar');
    await settle(tester);
    await tester.tap(find.text('Omar Haddad'));
    await settle(tester);
    expect(find.text('Add Omar Haddad?'), findsOne);
    await tester.tap(find.text('Add'));
    await settle(tester);
    expect(manage.asked, contains(('add', 'd' * 64)));
    expect(find.text('Omar Haddad is a member now'), findsOne);
    expect(find.text('omar'), findsNothing);
    await clearToasts(tester);
  });

  final invites = [
    CommunityInvite(
      code: 'shared1',
      createdAt: DateTime(2026, 12, 23, 12).millisecondsSinceEpoch ~/ 1000,
      isShared: true,
    ),
    for (var i = 0; i < 10; i++)
      CommunityInvite(code: 'code$i', createdAt: 1, isShared: false),
  ];

  testWidgets('invites: makes and copies a link', (tester) async {
    await show(
      tester,
      _state(flags: ['closed'], invites: invites),
      height: 1400,
    );
    await tapTab(tester, 3);
    expect(manage.asked, contains('loadInvites'));
    expect(find.text('Created Dec 23, 2026'), findsOne);
    expect(find.text('code9'), findsOne);
    await tapButton(tester, 'New invite link');
    expect(copied, ['https://link/new']);
    expect(find.text('Invite link copied. It works once.'), findsOne);
    await clearToasts(tester);
    await tester.tap(find.byTooltip('Copy').first);
    await settle(tester);
    expect(copied.last, 'https://link/shared1');
    await clearToasts(tester);

    manage.results.add(ManageResult.refused);
    await tapButton(tester, 'New invite link');
    expect(copied, hasLength(2));
    expect(find.text('The relay refused this.'), findsOne);
    await clearToasts(tester);
  });

  for (final (name, isForSubscribers, flags, data) in [
    ('in the subscription', true, ['closed'], null),
    (
      'known to our API',
      false,
      ['closed'],
      CreatorCommunityData(groupId: _groupId, freeCodes: 8),
    ),
  ]) {
    testWidgets('invites: never shows subscriber codes, $name', (tester) async {
      await show(
        tester,
        _state(flags: flags, invites: invites),
        isForSubscribers: isForSubscribers,
        data: data,
        height: 1400,
      );
      await tapTab(tester, 3);
      expect(find.text('shared1'), findsOne);
      expect(find.textContaining(RegExp(r'^code\d')), findsNothing);
      expect(
        find.text(
          '${data == null ? '—' : 8} of 10 invites ready for subscribers',
        ),
        findsOne,
      );
    });
  }

  for (final flags in [
    ['closed'],
    _subscriberFlags,
  ]) {
    testWidgets('invites: hides codes when unsure, $flags', (tester) async {
      await show(
        tester,
        _state(flags: flags, invites: invites),
        arePlansKnown: flags.length == 3,
        height: 1400,
      );
      await tapTab(tester, 3);
      expect(find.text('shared1'), findsOne);
      expect(find.textContaining(RegExp(r'^code\d')), findsNothing);
      expect(find.textContaining('ready for subscribers'), findsNothing);
    });
  }

  testWidgets('invites: public, empty and failed', (tester) async {
    await show(tester, _state());
    await tapTab(tester, 3);
    expect(find.text('Anyone can join'), findsOne);
    expect(manage.asked, isNot(contains('loadInvites')));
    manage.emit(_state(flags: ['closed']));
    await settle(tester);
    expect(manage.asked, contains('loadInvites'));
    expect(find.text('No invite links yet'), findsOne);
    manage.emit(_state(flags: ['closed'], invitesStatus: ManageStatus.failed));
    await settle(tester);
    manage.asked.clear();
    await tester.tap(find.text('Try again'));
    expect(manage.asked, ['loadInvites']);
  });

  testWidgets('says when the community cannot be loaded', (tester) async {
    await show(tester, _state(isLoaded: false, status: ManageStatus.failed));
    for (var tab = 0; tab < 4; tab++) {
      await tapTab(tester, tab);
      expect(find.text('The community couldn’t be loaded'), findsOne);
      manage.asked.clear();
      await tester.tap(find.text('Try again'));
      expect(manage.asked, ['load']);
    }
  });

  testWidgets('uploads a picture, and says when that fails', (tester) async {
    final chosen = <String>[];
    String? answer = 'https://media/new.png';
    await tester.pumpWidget(
      TranslationProvider(
        child: BlocProvider<ThemeCubit>(
          create: (_) => _Theme(
            ThemeState(
              textScaleFactor: 1,
              mode: AppThemeMode.graphite,
              theme: ThemeData(),
              primaryColor: kMainColor,
            ),
          ),
          child: MaterialApp(
            navigatorKey: YNavigator.navigatorKey,
            builder: BotToastInit(),
            home: Scaffold(
              body: CommunityBasicsFields(
                name: '',
                about: '',
                picture: '',
                banner: '',
                onName: (_) {},
                onAbout: (_) {},
                onPicture: chosen.add,
                onBanner: (url) => chosen.add('banner $url'),
                pickImage: (onUploadStarted) async {
                  if (answer != null) onUploadStarted();
                  return answer;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Add a picture'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Add a banner'));
    await settle(tester);
    expect(chosen, ['https://media/new.png', 'banner https://media/new.png']);
    answer = null;
    await tester.tap(find.bySemanticsLabel('Add a picture'));
    await settle(tester);
    expect(find.text('Error uploading media'), findsNothing);
    answer = '';
    await tester.tap(find.bySemanticsLabel('Add a picture'));
    await settle(tester);
    expect(find.text('Error uploading media'), findsOne);
    expect(chosen, hasLength(2));
    await clearToasts(tester);
  });

  for (final locale in AppLocale.values) {
    testWidgets('fits large text in ${locale.name}', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(locale));
      for (final isForSubscribers in [true, false]) {
        await show(
          tester,
          _state(
            flags: isForSubscribers ? _subscriberFlags : ['closed'],
            invites: invites,
          ),
          isForSubscribers: isForSubscribers,
          textScale: 1.5,
          isDark: isForSubscribers,
        );
        for (var tab = 0; tab < 4; tab++) {
          await tapTab(tester, tab);
          expect(tester.takeException(), isNull, reason: 'tab $tab');
        }
        await tapTab(tester, 0);
        await tapButton(tester, t.cm_delete);
        final warning = tester.renderObject<RenderParagraph>(
          find.text(isForSubscribers ? t.cm_delete_sub_desc : t.cm_delete_desc),
        );
        expect(warning.didExceedMaxLines, isFalse);
        await tester.tap(find.text(t.cancel.capitalizeFirst()));
        await settle(tester);
      }
    });
  }
}
