import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:yaki_pro/logic/community_sync_cubit/community_sync_cubit.dart';
import 'package:yaki_pro/logic/creator_communities_cubit/creator_communities_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/models/creator_community.dart';
import 'package:yaki_pro/models/creator_community_data.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/communities/community_page.dart';
import 'package:yaki_pro/views/communities/widgets/sync/community_sync_host.dart';
import 'package:yaki_pro/views/communities/widgets/sync/community_sync_sheet.dart';

class _Sync extends Cubit<CommunitySyncState> implements CommunitySyncCubit {
  _Sync(super.initialState);

  int runs = 0;

  @override
  Future<void> start() async {}

  @override
  Future<void> run() async => runs++;

  @override
  void setBecomesPublic({required bool isPublic}) => emit(
    state.copyWith(becomesPublic: isPublic, approvals: isPublic ? 2 : 1),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Communities extends Cubit<CreatorCommunitiesState>
    implements CreatorCommunitiesCubit {
  _Communities(super.initialState, this.syncState);

  final CommunitySyncState syncState;
  final List<(GroupId, CommunityTask)> opened = [];
  final List<Object?> saved = [];
  late _Sync last;
  bool canSave = true;
  int checks = 0;

  @override
  CommunitySyncCubit sync(CreatorCommunity community, CommunityTask task) {
    opened.add((community.groupId, task));
    return last = _Sync(syncState);
  }

  @override
  void setSyncShown() => emit(state.copyWith(wasSyncShown: true));

  @override
  Future<void> checkPeople() async => checks++;

  @override
  bool worksWithSubscriptions(GroupId groupId) => true;

  @override
  Future<bool> saveSettings(
    GroupId groupId, {
    bool? isAutoSync,
    int? graceDays,
  }) async {
    saved.add(isAutoSync ?? graceDays);
    return canSave;
  }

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

final _groupId = GroupId('studio', 'wss://premium.yakihonne.com');
final _community = CreatorCommunity(
  groupId: _groupId,
  isForSubscribers: true,
  membersCount: 7,
  info: GroupInfo(groupId: _groupId, name: 'Studio Lina'),
  data: CreatorCommunityData(
    groupId: _groupId,
    waiting: [CommunityPerson(pubkey: 'b' * 64, at: 0)],
  ),
);

final _steps = [
  CommunityStep(CommunityStepKind.addPeople, pubkeys: ['b' * 64, 'c' * 64]),
  CommunityStep(CommunityStepKind.removePeople, pubkeys: ['d' * 64]),
  const CommunityStep(CommunityStepKind.codes, codes: 10),
];
final _ready = CommunitySyncState(
  status: CommunitySyncStatus.ready,
  steps: _steps,
  approvals: 3,
  codesReady: 10,
);

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.en));

  Future<_Communities> show(
    WidgetTester tester,
    CommunitySyncState state, {
    CommunityTask? task = CommunityTask.sync,
    CreatorCommunitiesState list = const CreatorCommunitiesState(
      isLoading: false,
    ),
    Widget Function(_Communities cubit)? home,
    double textScale = 1,
    double height = 900,
  }) async {
    tester.view.physicalSize = Size(360, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cubit = _Communities(list, state);
    addTearDown(cubit.close);
    // The navigator's key would keep the page of an earlier call.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        child: TranslationProvider(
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
              home: home?.call(cubit) ?? const Scaffold(),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    if (task != null) {
      unawaited(
        showCommunitySyncSheet(
          YNavigator.navigatorKey.currentContext!,
          cubit,
          _community,
          task,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
    return cubit;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('shows what will be signed', (tester) async {
    final cubit = await show(tester, _ready);
    expect(find.text('Sync Studio Lina'), findsOne);
    expect(find.text('premium.yakihonne.com'), findsOne);
    expect(
      find.text('Your signer will ask you to approve 3 events.'),
      findsOne,
    );
    expect(find.text('Add 2 people who paid and are waiting'), findsOne);
    expect(find.text('Remove 1 person whose subscription ended'), findsOne);
    expect(find.text('Create 10 new invites (back to 10 ready)'), findsOne);
    await tester.tap(find.text('Sign and sync'));
    expect(cubit.last.runs, 1);
    expect(cubit.state.wasSyncShown, isTrue);
  });

  // The tests run on a desktop, where the window is a dialog.
  testWidgets('a phone sheet is only dragged away when it is idle', (
    tester,
  ) async {
    await show(tester, _ready, task: null);
    final sync = _Sync(_ready.copyWith(status: CommunitySyncStatus.running));
    addTearDown(sync.close);
    unawaited(
      showModalBottomSheet<void>(
        context: YNavigator.navigatorKey.currentContext!,
        isScrollControlled: true,
        builder: (_) => BlocProvider<CommunitySyncCubit>.value(
          value: sync,
          child: CommunitySyncSheet(
            community: _community,
            task: CommunityTask.sync,
          ),
        ),
      ),
    );
    await settle(tester);
    final title = find.text('Sync Studio Lina');
    Future<void> drag() async {
      await tester.fling(title, const Offset(0, 500), 2000);
      await settle(tester);
    }

    await drag();
    expect(title, findsOne);
    sync.emit(_ready);
    await tester.pump();
    await drag();
    expect(title, findsNothing);
  });

  testWidgets('cannot be closed while it is signing', (tester) async {
    final cubit = await show(
      tester,
      _ready.copyWith(
        status: CommunitySyncStatus.running,
        doneCount: 1,
        hasSigned: true,
      ),
    );
    expect(find.text('Signing…'), findsOne);
    expect(
      find.text('Your signer will ask you to approve 3 events.'),
      findsOne,
    );
    expect(find.byIcon(LucideIcons.circleCheck), findsOne);
    expect(find.byType(CircularProgressIndicator), findsOne);

    await tester.tap(find.text('Signing…'));
    expect(cubit.last.runs, 0);
    await tester.tap(find.byIcon(LucideIcons.x));
    await settle(tester);
    await tester.tapAt(const Offset(180, 20));
    await settle(tester);
    expect(find.text('Sync Studio Lina'), findsOne);

    cubit.last.emit(
      cubit.last.state.copyWith(status: CommunitySyncStatus.failed),
    );
    await settle(tester);
    await tester.tap(find.byIcon(LucideIcons.x));
    await settle(tester);
    expect(find.text('Sync Studio Lina'), findsNothing);
  });

  testWidgets('says why it failed and what is left', (tester) async {
    final cubit = await show(
      tester,
      _ready.copyWith(
        status: CommunitySyncStatus.failed,
        doneCount: 1,
        approvals: 2,
        hasSigned: true,
        failure: () => CommunitySyncFailure.refused,
        relayMessage: 'insufficient permissions',
      ),
    );
    expect(find.text('The relay refused: insufficient permissions'), findsOne);
    expect(
      find.text('Your signer will ask you to approve 2 more events.'),
      findsOne,
    );
    expect(find.byIcon(LucideIcons.circleX), findsOne);
    await tester.tap(find.text('Try again'));
    expect(cubit.last.runs, 1);
  });

  testWidgets('asks for no signature when only saving is left', (tester) async {
    await show(
      tester,
      _ready.copyWith(
        status: CommunitySyncStatus.failed,
        doneCount: 3,
        approvals: 0,
        hasSigned: true,
        failure: () => CommunitySyncFailure.notSaved,
      ),
    );
    expect(find.textContaining('Your signer'), findsNothing);
    expect(find.textContaining('you won’t need to sign again'), findsOne);
    expect(find.byIcon(LucideIcons.circleCheck), findsNWidgets(3));
  });

  testWidgets('ends with what was done', (tester) async {
    final cubit = await show(tester, _ready);
    cubit.last.emit(
      _ready.copyWith(status: CommunitySyncStatus.done, doneCount: 3),
    );
    await settle(tester);
    expect(find.text('All synced'), findsOne);
    expect(find.text('Added: 2 · Removed: 1 · Invites ready: 10'), findsOne);
    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('All synced'), findsNothing);

    await show(
      tester,
      const CommunitySyncState(status: CommunitySyncStatus.done),
    );
    expect(find.text('Everything is up to date.'), findsOne);
  });

  testWidgets('adding it to the subscription closes when done', (tester) async {
    final cubit = await show(
      tester,
      const CommunitySyncState(
        status: CommunitySyncStatus.ready,
        steps: [
          CommunityStep(CommunityStepKind.makePrivate),
          CommunityStep(CommunityStepKind.addToPlans),
          CommunityStep(CommunityStepKind.codes, codes: 10),
        ],
        approvals: 3,
      ),
      task: CommunityTask.addToSubscription,
    );
    expect(find.text('Make Studio Lina part of your subscription?'), findsOne);
    for (final step in [
      'Make it private',
      'Add it to your subscription',
      'Create 10 invites',
    ]) {
      expect(find.text(step), findsOne);
    }
    expect(cubit.state.wasSyncShown, isFalse);
    await tester.tap(find.text('Make it part of my subscription'));
    expect(cubit.last.runs, 1);
    cubit.last.emit(
      cubit.last.state.copyWith(status: CommunitySyncStatus.done),
    );
    await settle(tester);
    expect(find.text('Make it private'), findsNothing);
    expect(find.text('Changes saved'), findsOne);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('taking it out keeps it private unless asked', (tester) async {
    final cubit = await show(
      tester,
      const CommunitySyncState(
        status: CommunitySyncStatus.ready,
        steps: [CommunityStep(CommunityStepKind.removeFromPlans)],
        approvals: 1,
      ),
      task: CommunityTask.takeOut,
    );
    expect(find.text('Take Studio Lina out of your subscription?'), findsOne);
    expect(cubit.last.state.becomesPublic, isFalse);
    expect(find.text('Your signer will ask you to approve 1 event.'), findsOne);
    await tester.tap(find.text('Make it public'));
    await tester.pump();
    expect(cubit.last.state.becomesPublic, isTrue);
    expect(
      find.text('Your signer will ask you to approve 2 events.'),
      findsOne,
    );
    await tester.tap(find.text('Take it out'));
    expect(cubit.last.runs, 1);
  });

  group('the community page', () {
    CreatorCommunitiesState list() => CreatorCommunitiesState(
      isLoading: false,
      arePlansKnown: true,
      activeSubscribers: 1,
      communities: [
        // Without people, whose names would have to be loaded.
        _community.withStatus(
          isForSubscribers: true,
          data: CreatorCommunityData(groupId: _groupId),
        ),
      ],
    );

    Future<_Communities> open(WidgetTester tester) async {
      final cubit = await show(tester, _ready, task: null, list: list());
      unawaited(
        YNavigator.navigatorKey.currentState!.push(
          CommunityPage.route(_community, cubit),
        ),
      );
      await settle(tester);
      return cubit;
    }

    testWidgets('opens the window for its switch', (tester) async {
      final cubit = await open(tester);
      await tester.tap(find.byType(GlassSwitch).first);
      await settle(tester);
      expect(cubit.opened, [(_groupId, CommunityTask.takeOut)]);
      // Closed without a choice, so it is still in the subscription.
      await tester.tapAt(const Offset(180, 20));
      await settle(tester);
      expect(
        tester.widget<GlassSwitch>(find.byType(GlassSwitch).first).value,
        isTrue,
      );
    });

    testWidgets('says so when a setting was not saved', (tester) async {
      final cubit = await open(tester);
      cubit.canSave = false;
      await tester.tap(find.byType(GlassSwitch).at(1));
      await settle(tester);
      expect(cubit.saved, [false]);
      expect(find.text('That didn’t work. Please try again.'), findsOne);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('opening by itself', () {
    CreatorCommunitiesState waiting() => CreatorCommunitiesState(
      isLoading: false,
      arePlansKnown: true,
      included: [_community],
    );

    Future<_Communities> host(WidgetTester tester) => show(
      tester,
      _ready,
      task: null,
      home: (cubit) =>
          CommunitySyncHost(communities: cubit, child: const Scaffold()),
    );

    testWidgets('happens once', (tester) async {
      final cubit = await host(tester);
      expect(cubit.checks, 1);
      cubit.emit(waiting());
      await settle(tester);
      expect(cubit.opened, [(_groupId, CommunityTask.sync)]);
      await tester.tap(find.byIcon(LucideIcons.x));
      await settle(tester);
      cubit.emit(cubit.state.copyWith(isLoading: true));
      await settle(tester);
      expect(cubit.opened, hasLength(1));
    });

    testWidgets('never happens over another page', (tester) async {
      final cubit = await host(tester);
      unawaited(
        YNavigator.navigatorKey.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const Scaffold()),
        ),
      );
      await settle(tester);
      cubit.emit(waiting());
      await settle(tester);
      expect(cubit.opened, isEmpty);
    });
  });

  for (final locale in AppLocale.values) {
    testWidgets('fits large text in ${locale.name}', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(locale));
      for (final task in CommunityTask.values) {
        for (final failure in [null, ...CommunitySyncFailure.values]) {
          await show(
            tester,
            _ready.copyWith(
              status: failure == null ? null : CommunitySyncStatus.failed,
              failure: () => failure,
            ),
            task: task,
            textScale: 1.5,
            height: 640,
          );
          expect(tester.takeException(), isNull);
        }
      }
      await show(
        tester,
        _ready.copyWith(status: CommunitySyncStatus.done),
        textScale: 1.5,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
