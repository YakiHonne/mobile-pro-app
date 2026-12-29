import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/desktop/workspace/desktop_account_scope.dart';
import 'package:yaki_pro/desktop/workspace/desktop_content_workspace.dart';
import 'package:yaki_pro/desktop/workspace/desktop_workspace_shell.dart';
import 'package:yaki_pro/logic/community_sync_cubit/community_sync_cubit.dart';
import 'package:yaki_pro/logic/create_community_cubit/create_community_cubit.dart';
import 'package:yaki_pro/logic/creator_communities_cubit/creator_communities_cubit.dart';
import 'package:yaki_pro/logic/manage_community_cubit/manage_community_cubit.dart';
import 'package:yaki_pro/logic/metadata_cubit/metadata_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/models/creator_community.dart';
import 'package:yaki_pro/models/creator_community_data.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/theme/theme.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/communities/community_page.dart';
import 'package:yaki_pro/views/communities/create_community_page.dart';
import 'package:yaki_pro/views/communities/manage_community_page.dart';
import 'package:yaki_pro/views/communities/widgets/community_card.dart';
import 'package:yaki_pro/views/communities/widgets/desktop_communities_scope.dart';
import 'package:yaki_pro/views/communities/widgets/sync/community_sync_sheet.dart';
import 'package:yaki_pro/views/main/widgets/plans_subscribers_screen.dart';

import 'desktop_article_editor_integration_test.dart'
    show FixtureDraftRepository, FixtureSigner;

class _Theme extends Cubit<ThemeState> implements ThemeCubit {
  _Theme(super.initialState);

  @override
  bool get isDark => true;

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

class _Sync extends Cubit<CommunitySyncState> implements CommunitySyncCubit {
  _Sync() : super(const CommunitySyncState());

  @override
  Future<void> start() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Create extends Cubit<CreateCommunityState>
    implements CreateCommunityCubit {
  _Create() : super(const CreateCommunityState());

  @override
  Future<void> load() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Manage extends Cubit<ManageCommunityState>
    implements ManageCommunityCubit {
  _Manage() : super(const ManageCommunityState());

  /// Answers when the test says so.
  final deletion = Completer<ManageResult>();

  @override
  String? get me => null;

  @override
  Future<void> load() async {}

  @override
  Future<ManageResult> deleteCommunity() {
    emit(state.withTask(ManageTask.delete));
    return deletion.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Communities extends Cubit<CreatorCommunitiesState>
    implements CreatorCommunitiesCubit {
  _Communities()
    : super(CreatorCommunitiesState(isLoading: false, communities: [_a, _b]));

  final List<String> asked = [];

  @override
  Future<void> checkPeople() async => asked.add('people');

  @override
  Future<void> loadForPlans() async => asked.add('plans');

  @override
  Future<void> loadOnce() async => asked.add('list');

  @override
  void setSyncShown() => emit(state.copyWith(wasSyncShown: true));

  @override
  bool worksWithSubscriptions(GroupId groupId) => true;

  @override
  CommunitySyncCubit sync(CreatorCommunity community, CommunityTask task) =>
      _Sync();

  @override
  CreateCommunityCubit create() => _Create();

  @override
  ManageCommunityCubit manage(CreatorCommunity community) =>
      manager = _Manage();

  late _Manage manager;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CreatorCommunity _community(String id, String name) {
  final groupId = GroupId(id, 'wss://premium.yakihonne.com');
  return CreatorCommunity(
    groupId: groupId,
    info: GroupInfo(groupId: groupId, name: name),
    isForSubscribers: true,
    data: CreatorCommunityData(
      groupId: groupId,
      waiting: [CommunityPerson(pubkey: 'b' * 64, at: 0)],
    ),
  );
}

final _a = _community('studio', 'Studio Lina');
final _b = _community('winter', 'Winter Series');

void main() {
  late List<_Communities> created;
  late ValueNotifier<int> selected;
  late StreamController<EventSigner?> signers;
  late DesktopPaneController pane;

  setUp(() async {
    LocaleSettings.setLocaleSync(AppLocale.en);
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(fileInput: 'YAKIPRO_GATEWAY_PUBKEY=gateway');
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    yakiProAuthCubit = YakiProAuthCubit();
    nostrRepository = FixtureDraftRepository();
    metadataCubit = _Metadata(
      const MetadataState(metadataCache: {}, nip05Status: {}),
    );
    created = [];
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> show(
    WidgetTester tester, {
    int start = 3,
    Size size = const Size(1440, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    selected = ValueNotifier(start);
    signers = StreamController.broadcast();
    addTearDown(selected.dispose);
    addTearDown(signers.close);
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
              theme: AppPreferredThemes.toFluid(AppPreferredThemes.dark()),
              navigatorKey: YNavigator.navigatorKey,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (context, child) => ResponsiveBreakpoints.builder(
                breakpoints: kResponsiveBreakpoints,
                child: BotToastInit()(context, child),
              ),
              home: DesktopAccountScope(
                signers: signers.stream,
                initialSigner: null,
                builder: (_) => DesktopCommunitiesScope(
                  selected: selected,
                  plansIndex: 3,
                  createCubit: () {
                    created.add(_Communities());
                    return created.last;
                  },
                  builder: (_, communities, controller) {
                    pane = controller;
                    return DesktopContentWorkspace(
                      selected: selected,
                      paneController: controller,
                      screens: [
                        const SizedBox(),
                        const SizedBox(),
                        const SizedBox(),
                        PlansSubscribersScreen(communities: communities),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> openTab(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(Tab, 'Communities'));
    await settle(tester);
  }

  Finder card(String name) => find.widgetWithText(CommunityCard, name);

  /// Pages that are covered stay in the tree.
  Finder pages(Type type) => find.byType(type, skipOffstage: false);

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }

  testWidgets('relays are asked only once the screens are opened', (
    tester,
  ) async {
    await show(tester, start: 1);
    expect(created.single.asked, ['people']);
    selected.value = 3;
    await settle(tester);
    expect(created.single.asked, ['people', 'plans']);
    selected.value = 1;
    selected.value = 3;
    await settle(tester);
    expect(created.single.asked, ['people', 'plans']);
    await openTab(tester);
    expect(created.single.asked, ['people', 'plans', 'list']);
    await finish(tester);
  });

  testWidgets('a community opens once, in the side pane', (tester) async {
    await show(tester);
    await openTab(tester);
    expect(tester.widgetList<Tab>(find.byType(Tab)).map((tab) => tab.text), [
      'Plans',
      'Manage subs',
      'Communities',
      'Subscription',
      'Usage',
    ]);
    await tester.tap(card('Studio Lina'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(card('Studio Lina'));
    await settle(tester);
    expect(pages(CommunityPage), findsOne);
    expect(
      tester.getTopLeft(find.byType(CommunityPage)).dx,
      greaterThan(tester.getTopRight(card('Studio Lina')).dx),
    );
    await tester.tap(card('Winter Series'));
    await settle(tester);
    expect(pages(CommunityPage), findsNWidgets(2));
    await finish(tester);
  });

  testWidgets('New community opens once', (tester) async {
    await show(tester);
    await openTab(tester);
    await tester.tap(find.text('New community'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('New community'));
    await settle(tester);
    expect(pages(CreateCommunityPage), findsOne);
    await finish(tester);
  });

  testWidgets('a small window shows the community over the list', (
    tester,
  ) async {
    await show(tester, size: const Size(820, 760));
    await openTab(tester);
    await tester.tap(card('Studio Lina'));
    await settle(tester);
    expect(find.byType(CommunityPage).hitTestable(), findsOne);
    expect(card('Studio Lina').hitTestable(), findsNothing);
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  CreatorCommunitiesState waiting(_Communities cubit) =>
      cubit.state.copyWith(arePlansKnown: true, included: [_a]);

  testWidgets('the sync opens by itself, once, in the middle', (tester) async {
    await show(tester, start: 1);
    final cubit = created.single..emit(waiting(created.single));
    await settle(tester);
    final sheet = find.byType(CommunitySyncSheet);
    expect(tester.getCenter(sheet).dx, closeTo(720, 1));
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    cubit.emit(cubit.state.copyWith(isLoading: true));
    cubit.emit(cubit.state.copyWith(isLoading: false));
    await settle(tester);
    expect(sheet, findsNothing);
    await finish(tester);
  });

  testWidgets('the sync never opens by itself over a page in the pane', (
    tester,
  ) async {
    await show(tester);
    await openTab(tester);
    unawaited(
      pane.push(
        MaterialPageRoute<void>(builder: (_) => const Text('My article')),
      ),
    );
    await settle(tester);
    created.single.emit(waiting(created.single));
    await settle(tester);
    expect(find.byType(CommunitySyncSheet), findsNothing);
    expect(find.text('Review'), findsOne);
    await finish(tester);
  });

  testWidgets('Review and Sync open over the whole workspace', (tester) async {
    await show(tester);
    await openTab(tester);
    final cubit = created.single
      ..setSyncShown()
      ..emit(created.single.state.copyWith(arePlansKnown: true));
    await settle(tester);
    await tester.tap(find.text('Review'));
    await settle(tester);
    final sheet = find.byType(CommunitySyncSheet);
    expect(tester.getCenter(sheet).dx, closeTo(720, 1));
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    unawaited(pane.push(CommunityPage.route(_a, cubit)));
    await settle(tester);
    await tester.tap(find.textContaining(RegExp(r'^Sync \d')));
    await settle(tester);
    expect(tester.getCenter(sheet).dx, closeTo(720, 1));
    await finish(tester);
  });

  testWidgets('no page of a deleted community stays under another one', (
    tester,
  ) async {
    await show(tester);
    final cubit = created.single;
    for (final route in [
      CommunityPage.route(_a, cubit),
      ManageCommunityPage.route(_a, cubit),
      CommunityPage.route(_b, cubit),
      CommunityPage.route(_a, cubit),
    ]) {
      unawaited(pane.push(route));
      await settle(tester);
    }
    expect(pages(CommunityPage), findsNWidgets(3));
    cubit.emit(cubit.state.copyWith(deleted: {_a.groupId}));
    await settle(tester);
    expect(pages(CommunityPage), findsOne);
    expect(pages(ManageCommunityPage), findsNothing);
    expect(find.text('Winter Series'), findsWidgets);
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  testWidgets('a page that deletes while covered goes away too', (
    tester,
  ) async {
    await show(tester);
    final cubit = created.single;
    unawaited(pane.push(ManageCommunityPage.route(_a, cubit)));
    await settle(tester);
    cubit.manager.emit(cubit.manager.state.copyWith(info: _a.info));
    await settle(tester);
    await tester.tap(find.text('Delete community'));
    await settle(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    unawaited(pane.push(CommunityPage.route(_b, cubit)));
    await settle(tester);
    cubit.emit(cubit.state.copyWith(deleted: {_a.groupId}));
    await settle(tester);
    expect(pages(ManageCommunityPage), findsOne);
    cubit.manager.deletion.complete(ManageResult.done);
    await settle(tester);
    expect(find.text('Community deleted'), findsOne);
    expect(pages(ManageCommunityPage), findsNothing);
    expect(pages(CommunityPage), findsOne);
    await finish(tester);
  });

  testWidgets('the sync never opens by itself over a dialog in a pane', (
    tester,
  ) async {
    await show(tester);
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(PlansSubscribersScreen)),
        useRootNavigator: false,
        builder: (_) => const Text('My dialog'),
      ),
    );
    await settle(tester);
    created.single.emit(waiting(created.single));
    await settle(tester);
    expect(find.byType(CommunitySyncSheet), findsNothing);
    await finish(tester);
  });

  testWidgets('New community leads back to Plans from another screen', (
    tester,
  ) async {
    await show(tester);
    await openTab(tester);
    await tester.tap(find.text('New community'));
    await settle(tester);
    selected.value = 0;
    await settle(tester);
    tester
        .widget<CreateCommunityPage>(find.byType(CreateCommunityPage))
        .onOpenPlans();
    await settle(tester);
    expect(selected.value, 3);
    expect(
      tester.widget<TabBar>(find.byType(TabBar).first).controller!.index,
      0,
    );
    await finish(tester);
  });

  testWidgets('another account gets its own communities', (tester) async {
    await show(tester);
    await openTab(tester);
    await tester.tap(card('Studio Lina'));
    await settle(tester);
    signers.add(FixtureSigner());
    await settle(tester);
    expect(created, hasLength(2));
    expect(created.first.isClosed, isTrue);
    expect(created.last.isClosed, isFalse);
    expect(created.last.asked, unorderedEquals(['people', 'plans']));
    expect(pages(CommunityPage), findsNothing);
    await finish(tester);
    expect(created.last.isClosed, isTrue);
  });
}
