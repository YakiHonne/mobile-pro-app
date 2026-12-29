import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/logic/creator_communities_cubit/creator_communities_cubit.dart';
import 'package:yaki_pro/models/creator_community.dart';
import 'package:yaki_pro/models/creator_community_data.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/communities/communities_tab.dart';
import 'package:yaki_pro/views/communities/widgets/included_section.dart';

class _Cubit extends Cubit<CreatorCommunitiesState>
    implements CreatorCommunitiesCubit {
  _Cubit(super.initialState);

  int loads = 0;

  @override
  Future<void> load() async => loads++;

  @override
  void hideBanner() => emit(state.copyWith(isBannerHidden: true));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CreatorCommunity _community(
  String name, {
  bool isForSubscribers = false,
  bool isClosed = false,
  int? members = 4,
  CreatorCommunityData? data,
}) {
  final groupId = GroupId(name, 'wss://premium.yakihonne.com');
  return CreatorCommunity(
    groupId: groupId,
    isForSubscribers: isForSubscribers,
    membersCount: members,
    data: data,
    info: GroupInfo.fromEvent(
      Event.withoutSignature(
        kind: 39000,
        pubkey: 'relay',
        content: '',
        createdAt: 1,
        tags: [
          ['d', name],
          ['name', name],
          if (isClosed) ['closed'],
        ],
      ),
      groupId.relay,
    ),
  );
}

CreatorCommunityData _data({int free = 10, int waiting = 0, int due = 0}) =>
    CreatorCommunityData(
      groupId: GroupId('s', 'wss://premium.yakihonne.com'),
      freeCodes: free,
      waiting: List.filled(waiting, const CommunityPerson(pubkey: 'w', at: 1)),
      ended: List.filled(
        due,
        const CommunityPerson(pubkey: 'e', at: 1, isDue: true),
      ),
    );

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.en));

  Future<_Cubit> show(
    WidgetTester tester,
    CreatorCommunitiesState state, {
    Widget Function(_Cubit cubit)? build,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cubit = _Cubit(state);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        child: TranslationProvider(
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: ResponsiveBreakpoints.builder(
                breakpoints: kResponsiveBreakpoints,
                child: BotToastInit()(context, child),
              ),
            ),
            home: Scaffold(
              body: build?.call(cubit) ?? CommunitiesTab(cubit: cubit),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    return cubit;
  }

  final studio = _community(
    'Studio Lina',
    isForSubscribers: true,
    members: 7,
    data: _data(free: 0, waiting: 2, due: 1),
  );

  testWidgets('shows the banner and each community', (tester) async {
    await show(
      tester,
      CreatorCommunitiesState(
        isLoading: false,
        arePlansKnown: true,
        communities: [
          studio,
          _community('Print Swap', isClosed: true),
          _community('Open Sketchbook', members: 1),
        ],
      ),
    );
    expect(find.text('Studio Lina has 3 changes to sync'), findsOne);
    expect(find.text('2 people to add, 1 to remove'), findsOne);
    expect(find.text('Subscribers · 7 members'), findsOne);
    expect(find.text('Invite only · 4 members'), findsOne);
    expect(find.text('Public · 1 member'), findsOne);
    expect(find.text('3 changes to sync'), findsOne);

    await tester.tap(find.text('Later'));
    await tester.pump();
    expect(find.text('Studio Lina has 3 changes to sync'), findsNothing);
    expect(find.text('3 changes to sync'), findsOne);
  });

  testWidgets('with only invites missing the banner says so', (tester) async {
    await show(
      tester,
      CreatorCommunitiesState(
        isLoading: false,
        arePlansKnown: true,
        communities: [
          _community('Studio', isForSubscribers: true, data: _data(free: 6)),
        ],
      ),
    );
    expect(find.text('Studio has 1 change to sync'), findsOne);
    expect(find.text('4 invites to refill'), findsOne);
  });

  testWidgets('names a relay that did not answer', (tester) async {
    final cubit = await show(
      tester,
      const CreatorCommunitiesState(
        isLoading: false,
        unreachable: ['groups.example.org'],
      ),
    );
    expect(find.text('Couldn’t reach groups.example.org'), findsOne);
    expect(find.text('No communities yet'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(cubit.loads, 1);
  });

  testWidgets('is only empty once everything has answered', (tester) async {
    final cubit = await show(tester, const CreatorCommunitiesState());
    expect(find.text('No communities yet'), findsNothing);
    cubit.emit(const CreatorCommunitiesState(isLoading: false));
    await tester.pump();
    expect(find.text('No communities yet'), findsOne);
  });

  testWidgets('the subscription lists its communities', (tester) async {
    await show(
      tester,
      CreatorCommunitiesState(
        isLoading: false,
        arePlansKnown: true,
        included: [
          studio,
          CreatorCommunity(
            groupId: GroupId('x9', 'wss://pyramid.fiatjaf.com'),
            isForSubscribers: true,
          ),
        ],
      ),
      build: (cubit) => IncludedSection(cubit: cubit),
    );
    expect(find.text('Premium notes, articles and media'), findsOne);
    expect(find.text('Community · 7 members'), findsOne);
    expect(find.text('pyramid.fiatjaf.com'), findsOne);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('unknown plans are not shown as an empty list', (tester) async {
    final cubit = await show(
      tester,
      const CreatorCommunitiesState(isLoading: false),
      build: (cubit) => IncludedSection(cubit: cubit),
    );
    expect(find.text('Your communities couldn’t be loaded'), findsOne);
    await tester.tap(find.text('Try again'));
    expect(cubit.loads, 1);
  });

  for (final locale in AppLocale.values) {
    testWidgets('fits large text in ${locale.name}', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(locale));
      final state = CreatorCommunitiesState(
        isLoading: false,
        arePlansKnown: true,
        communities: [studio, _community('Open')],
        included: [studio],
        unreachable: const ['a-very-long-relay-name.example.org'],
      );
      await show(tester, state, textScale: 1.5);
      expect(tester.takeException(), isNull);
      await show(
        tester,
        state,
        textScale: 1.5,
        build: (cubit) =>
            SingleChildScrollView(child: IncludedSection(cubit: cubit)),
      );
      expect(tester.takeException(), isNull);
      await show(
        tester,
        const CreatorCommunitiesState(isLoading: false),
        textScale: 1.5,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
