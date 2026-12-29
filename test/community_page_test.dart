import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/logic/creator_communities_cubit/creator_communities_cubit.dart';
import 'package:yaki_pro/logic/metadata_cubit/metadata_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/models/creator_community.dart';
import 'package:yaki_pro/models/creator_community_data.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/communities/community_page.dart';

class _Cubit extends Cubit<CreatorCommunitiesState>
    implements CreatorCommunitiesCubit {
  _Cubit(super.initialState);

  int loads = 0;

  @override
  Future<void> load() async => loads++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Metadata extends Cubit<MetadataState> implements MetadataCubit {
  _Metadata(super.initialState);

  @override
  void requestMetadata(String pubkey) {}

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

final _relayKey = 'a' * 64;
final _groupId = GroupId('studio', 'wss://premium.yakihonne.com');
final _names = {
  'b' * 64: 'Bob Turner',
  'c' * 64: 'Carol Diaz',
  'd' * 64: 'Omar Haddad',
  'e' * 64: 'Mia Chen',
};

CreatorCommunity _community({
  bool isForSubscribers = true,
  bool hasInfo = true,
  CreatorCommunityData? data,
}) => CreatorCommunity(
  groupId: _groupId,
  isForSubscribers: isForSubscribers,
  membersCount: 7,
  data: data,
  info: !hasInfo
      ? null
      : GroupInfo.fromEvent(
          Event.withoutSignature(
            kind: 39000,
            pubkey: _relayKey,
            content: '',
            createdAt: 1,
            tags: [
              ['d', 'studio'],
              ['name', 'Studio Lina'],
            ],
          ),
          _groupId.relay,
        ),
);

int _at(int month, int day) =>
    DateTime(DateTime.now().year, month, day, 12).millisecondsSinceEpoch ~/
    1000;

CreatorCommunityData _data({int graceDays = 7}) => CreatorCommunityData(
  groupId: _groupId,
  graceDays: graceDays,
  waiting: [
    CommunityPerson(pubkey: 'b' * 64, at: _at(6, 23)),
    CommunityPerson(pubkey: 'c' * 64, at: _at(6, 22)),
  ],
  ended: [
    CommunityPerson(pubkey: 'd' * 64, at: _at(6, 15), isDue: true),
    CommunityPerson(pubkey: 'e' * 64, at: _at(6, 20)),
  ],
);

CreatorCommunitiesState _state(
  CreatorCommunity community, {
  int? active = 5,
  bool isLoading = false,
  bool arePlansKnown = true,
  bool hasPrices = true,
  bool isSaving = false,
}) => CreatorCommunitiesState(
  hasPrices: hasPrices,
  isSavingSettings: isSaving,
  isLoading: isLoading,
  communities: [community],
  activeSubscribers: active,
  arePlansKnown: arePlansKnown,
);

void main() {
  const launcher = MethodChannel('plugins.flutter.io/url_launcher');
  late List<Map<Object?, Object?>> launched;
  late bool canOpen;

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
    launched = [];
    canOpen = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(launcher, (call) async {
          launched.add(call.arguments as Map<Object?, Object?>);
          if (!canOpen) throw PlatformException(code: 'none');
          return true;
        });
    metadataCubit = _Metadata(
      MetadataState(
        metadataCache: {
          for (final MapEntry(:key, :value) in _names.entries)
            key: Metadata.empty(pubkey: key).copyWith(displayName: value),
        },
        nip05Status: const {},
      ),
    );
  });

  Future<_Cubit> show(
    WidgetTester tester,
    CreatorCommunitiesState state, {
    CommunityActions actions = const CommunityActions(),
    double textScale = 1,
    double height = 1400,
  }) async {
    tester.view.physicalSize = Size(360, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cubit = _Cubit(state);
    addTearDown(cubit.close);
    // The navigator's key would keep the page of an earlier call.
    await tester.pumpWidget(const SizedBox());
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
              home: CommunityPage(
                community: state.communities.first,
                cubit: cubit,
                actions: actions,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    return cubit;
  }

  testWidgets('shows the numbers and who is waiting or has ended', (
    tester,
  ) async {
    CreatorCommunity? synced;
    await show(
      tester,
      _state(_community(data: _data())),
      actions: CommunityActions(onSync: (community) => synced = community),
    );
    expect(find.text('Subscribers · 7 members'), findsOne);
    for (final number in ['7', '5', '2', '0 / 10']) {
      expect(find.text(number), findsOne);
    }
    expect(find.text('Bob Turner'), findsOne);
    expect(find.text('Since Jun 23'), findsOne);
    expect(find.text('Ended Jun 15'), findsOne);
    expect(find.text('Removed on Jun 27'), findsOne);
    expect(find.text('After 7 days'), findsOne);
    await tester.tap(find.text('Sync 3 changes'));
    expect(synced?.groupId, _groupId);
  });

  testWidgets('a free community has no numbers', (tester) async {
    await show(tester, _state(_community(isForSubscribers: false)));
    expect(find.text('Public · 7 members'), findsOne);
    expect(find.text('Active subscribers'), findsNothing);
    expect(find.text('Part of my subscription'), findsOne);
    expect(find.text('Sync when I open YakiPro'), findsNothing);
    expect(
      find.text(
        'This community is free. Turn this on to make it only for subscribers.',
      ),
      findsOne,
    );
  });

  testWidgets('without our server nothing can be synced or changed', (
    tester,
  ) async {
    var changes = 0;
    var managed = 0;
    final cubit = await show(
      tester,
      _state(_community(), active: null),
      actions: CommunityActions(
        onSync: (_) => changes++,
        onManage: (_) => managed++,
        onPartOfSubscription: (_) => changes++,
        onAutoSync: (_) => changes++,
        onGraceDays: (_) => changes++,
      ),
    );
    expect(find.text('7'), findsOne);
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Sync when I open YakiPro').last,
      ),
      isSemantics(hasEnabledState: true, isEnabled: false, isToggled: true),
    );
    // Three numbers and the days, which are not known either.
    expect(find.text('—'), findsNWidgets(4));
    expect(find.textContaining(RegExp(r'^Sync \d')), findsNothing);
    for (final toggle in find.byType(GlassSwitch).evaluate().toList()) {
      await tester.tapAt(tester.getCenter(find.byWidget(toggle.widget)));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.tapAt(tester.getCenter(find.text('—').last));
    await tester.pump(const Duration(milliseconds: 300));
    expect(changes, 0);
    expect(find.text('Right away'), findsNothing);

    await tester.tap(find.text('Manage community'));
    expect(managed, 1);
    await tester.tap(find.text('Try again'));
    expect(cubit.loads, 1);
  });

  testWidgets('does not call it a failure while still loading', (tester) async {
    final cubit = await show(
      tester,
      _state(_community(), active: null, isLoading: true),
    );
    const failed = 'The subscriber numbers couldn’t be loaded';
    expect(find.text(failed), findsNothing);
    cubit.emit(_state(_community(), active: null));
    await tester.pump();
    expect(find.text(failed), findsOne);
    cubit.emit(_state(_community(data: _data())));
    await tester.pump();
    expect(find.text(failed), findsNothing);
    expect(find.text('Sync 3 changes'), findsOne);
  });

  testWidgets('stays open when the community is no longer listed', (
    tester,
  ) async {
    final cubit = await show(tester, _state(_community(data: _data())));
    cubit.emit(const CreatorCommunitiesState(isLoading: false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Studio Lina'), findsWidgets);
    expect(find.text('Bob Turner'), findsNothing);
    expect(find.text('Sync 3 changes'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings report the new value', (tester) async {
    final reported = <Object>[];
    await show(
      tester,
      _state(_community(data: _data())),
      actions: CommunityActions(
        onPartOfSubscription: (value) => reported.add(('part', value)),
        onAutoSync: (value) => reported.add(('sync', value)),
        onGraceDays: reported.add,
      ),
    );
    await tester.tap(find.byType(GlassSwitch).at(0));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byType(GlassSwitch).at(1));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('After 7 days'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('At your next sync.'), findsOne);
    await tester.tap(find.text('After 7 days').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(reported, [('part', false), ('sync', false)]);

    await tester.tap(find.text('After 7 days'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Right away'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(reported.last, 0);
  });

  testWidgets('what is not built yet is locked', (tester) async {
    await show(tester, _state(_community(data: _data())));
    for (final label in [
      'Sync 3 changes',
      'Manage community',
      'After 7 days',
    ]) {
      expect(
        tester.getSemantics(find.text(label)),
        isSemantics(hasEnabledState: true, isEnabled: false),
        reason: label,
      );
    }
    await tester.tapAt(tester.getCenter(find.text('After 7 days')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Right away'), findsNothing);
  });

  testWidgets('a community our server does not know can still be taken out', (
    tester,
  ) async {
    final changes = <bool>[];
    await show(
      tester,
      _state(_community()),
      actions: CommunityActions(
        onPartOfSubscription: changes.add,
        onAutoSync: changes.add,
      ),
    );
    expect(find.text('Try again'), findsNothing);
    await tester.tap(find.byType(GlassSwitch).first);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tapAt(tester.getCenter(find.byType(GlassSwitch).last));
    await tester.pump(const Duration(milliseconds: 500));
    expect(changes, [false]);
  });

  testWidgets('the subscription is locked while the plans are unknown', (
    tester,
  ) async {
    var changes = 0;
    await show(
      tester,
      _state(_community(isForSubscribers: false), arePlansKnown: false),
      actions: CommunityActions(onPartOfSubscription: (_) => changes++),
    );
    await tester.tapAt(tester.getCenter(find.byType(GlassSwitch)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(changes, 0);
  });

  testWidgets('says why it cannot be part of the subscription', (tester) async {
    var changes = 0;
    final free = _community(isForSubscribers: false);
    Future<void> tapSwitch() async {
      await tester.tapAt(tester.getCenter(find.byType(GlassSwitch).first));
      await tester.pump(const Duration(milliseconds: 300));
    }

    await show(
      tester,
      _state(free, hasPrices: false),
      actions: CommunityActions(onPartOfSubscription: (_) => changes++),
    );
    expect(find.text('You need subscription plans first.'), findsOne);
    await tapSwitch();
    await show(
      tester,
      _state(free),
      actions: CommunityActions(
        canJoinSubscription: false,
        onPartOfSubscription: (_) => changes++,
      ),
    );
    expect(find.text('Its relay doesn’t work with subscriptions.'), findsOne);
    await tapSwitch();
    expect(changes, 0);

    // Taking it out must always be possible.
    await show(
      tester,
      _state(_community(data: _data()), hasPrices: false),
      actions: CommunityActions(
        canJoinSubscription: false,
        onPartOfSubscription: (_) => changes++,
      ),
    );
    await tapSwitch();
    expect(changes, 1);
  });

  testWidgets('settings wait for new information', (tester) async {
    var changes = 0;
    final actions = CommunityActions(
      onSync: (_) => changes++,
      onPartOfSubscription: (_) => changes++,
      onAutoSync: (_) => changes++,
      onGraceDays: (_) => changes++,
    );
    Future<void> tapAll({required int switches}) async {
      for (var i = 0; i < switches; i++) {
        await tester.tapAt(tester.getCenter(find.byType(GlassSwitch).at(i)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    await show(
      tester,
      _state(_community(data: _data()), isLoading: true),
      actions: actions,
    );
    await tapAll(switches: 1);
    expect(changes, 0);

    await show(
      tester,
      _state(_community(data: _data()), isSaving: true),
      actions: actions,
    );
    await tester.tapAt(tester.getCenter(find.byType(GlassSwitch).at(1)));
    await tester.tapAt(tester.getCenter(find.text('After 7 days')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(changes, 0);
    expect(find.text('Right away'), findsNothing);

    // Nothing is synced while it could be out of the subscription.
    await show(
      tester,
      _state(_community(data: _data()), arePlansKnown: false),
      actions: actions,
    );
    await tester.tapAt(tester.getCenter(find.text('Sync 3 changes')));
    expect(changes, 0);
  });

  testWidgets('before the first codes it can be synced, not set', (
    tester,
  ) async {
    var syncs = 0;
    var settings = 0;
    await show(
      tester,
      _state(_community(data: CreatorCommunityData.unregistered(_groupId))),
      actions: CommunityActions(
        onSync: (_) => syncs++,
        onAutoSync: (_) => settings++,
        onGraceDays: (_) => settings++,
      ),
    );
    expect(find.text('0 / 10'), findsOne);
    await tester.tapAt(tester.getCenter(find.byType(GlassSwitch).at(1)));
    await tester.tapAt(tester.getCenter(find.text('Right away')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(settings, 0);
    await tester.tap(find.text('Sync 1 change'));
    expect(syncs, 1);
  });

  testWidgets('opens the community outside the app', (tester) async {
    await show(tester, _state(_community()));
    await tester.tap(find.text('Open in YakiHonne'));
    await tester.pump();
    expect(launched.single['useSafariVC'], isFalse);
    expect(launched.single['useWebView'], isFalse);
    final url = launched.single['url']! as String;
    expect(url, startsWith('https://yakihonne.com/communities/naddr1'));
    final link = GroupLink.parse(url.split('/').last)!;
    expect(link.groupId, _groupId);
    expect(link.relayPubkey, _relayKey);

    canOpen = false;
    await tester.tap(find.text('Open in YakiHonne'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Inaccessible link'), findsOne);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('has no link until the relay describes the community', (
    tester,
  ) async {
    await show(tester, _state(_community(hasInfo: false)));
    await tester.tap(find.text('Open in YakiHonne'));
    await tester.pump();
    expect(launched, isEmpty);
  });

  for (final locale in AppLocale.values) {
    testWidgets('fits large text in ${locale.name}', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(locale));
      for (final community in [
        _community(data: _data()),
        _community(isForSubscribers: false),
      ]) {
        await show(
          tester,
          _state(community),
          textScale: 1.5,
          height: 2600,
          actions: CommunityActions(onGraceDays: (_) {}),
        );
        expect(tester.takeException(), isNull);
      }
      await show(
        tester,
        _state(_community(), active: null),
        textScale: 1.5,
        height: 2600,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
