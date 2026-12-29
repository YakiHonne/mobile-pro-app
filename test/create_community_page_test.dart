import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:yaki_pro/logic/create_community_cubit/create_community_cubit.dart';
import 'package:yaki_pro/logic/creator_communities_cubit/creator_communities_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/models/creator_community.dart';
import 'package:yaki_pro/repositories/creator_plans_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/theme/theme.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/communities/community_page.dart';
import 'package:yaki_pro/views/communities/create_community_page.dart';

const _premium = 'wss://premium.yakihonne.com';
const _pyramid = 'wss://pyramid.fiatjaf.com';
final _groupId = GroupId('winter', _premium);

class _Theme extends Cubit<ThemeState> implements ThemeCubit {
  _Theme(super.initialState);

  @override
  bool get isDark => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Moves like the real one, answers with [results] and notes what was asked.
class _Create extends Cubit<CreateCommunityState>
    implements CreateCommunityCubit {
  _Create(super.initialState);

  final List<Object> asked = [];
  final List<CreateCommunityResult> results = [];
  bool canSignIn = true;

  @override
  void setName(String value) => emit(
    state.copyWith(
      basics: (name: value, about: state.basics.about, picture: '', banner: ''),
    ),
  );

  @override
  void setAbout(String value) => emit(
    state.copyWith(
      basics: (name: state.basics.name, about: value, picture: '', banner: ''),
    ),
  );

  @override
  void setPicture(String value) => asked.add(('picture', value));

  @override
  void setUploading({required bool isUploading}) {
    if (!isClosed) emit(state.copyWith(isUploading: isUploading));
  }

  @override
  void setInviteOnly({required bool isInviteOnly}) =>
      emit(state.copyWith(isInviteOnly: isInviteOnly, isForSubscribers: false));

  @override
  void setForSubscribers() =>
      emit(state.copyWith(isInviteOnly: false, isForSubscribers: true));

  @override
  Future<void> loadPlans() async => asked.add('plans');

  @override
  Future<void> checkRelay(String relay) async => asked.add(('check', relay));

  @override
  void selectRelay(String relay) =>
      emit(state.copyWith(selectedRelay: () => relay));

  @override
  void next() => emit(
    state.copyWith(step: CreateCommunityStep.values[state.step.index + 1]),
  );

  @override
  void back() {
    if (state.isCreating || state.step == CreateCommunityStep.basics) return;
    emit(
      state.copyWith(step: CreateCommunityStep.values[state.step.index - 1]),
    );
  }

  @override
  Future<bool> signIn() async {
    asked.add('signIn');
    return canSignIn;
  }

  @override
  Future<CreateCommunityResult> create() async {
    asked.add('create');
    final result = results.removeAt(0);
    if (result == CreateCommunityResult.created) {
      emit(
        state.copyWith(
          community: CreatorCommunity(
            groupId: _groupId,
            info: GroupInfo(groupId: _groupId, name: 'Winter Series'),
          ),
        ),
      );
    }
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Communities extends Cubit<CreatorCommunitiesState>
    implements CreatorCommunitiesCubit {
  _Communities() : super(const CreatorCommunitiesState(isLoading: false));

  @override
  bool worksWithSubscriptions(GroupId groupId) => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _basics = (
  name: 'Winter Series',
  about: 'Weekly studio sessions.',
  picture: '',
  banner: '',
);

CreateRelayOption _relay(
  String relay,
  CreateRelayAccess access, {
  bool isFromCommunity = false,
}) => CreateRelayOption(
  relay: relay,
  access: access,
  supportsSignIn: true,
  isPremium: relay == _premium,
  isFromCommunity: isFromCommunity,
  worksWithSubscriptions: relay == _premium || relay == _pyramid,
);

CreateCommunityState _state(
  CreateCommunityStep step, {
  OwnPlansStatus? plans = OwnPlansStatus.loaded,
  bool isForSubscribers = false,
  List<CreateRelayOption>? relays,
  Set<CreateCommunityPart> signed = const {},
  bool isCreating = false,
}) => CreateCommunityState(
  step: step,
  basics: _basics,
  plansStatus: plans,
  isForSubscribers: isForSubscribers,
  relays: relays ?? [_relay(_premium, CreateRelayAccess.allowed)],
  selectedRelay: _premium,
  groupId: signed.isEmpty ? null : _groupId,
  sentBasics: signed.contains(CreateCommunityPart.info) ? _basics : null,
  signed: signed,
  isCreating: isCreating,
);

void main() {
  late _Create cubit;
  late int plansOpened;
  late Completer<String?> upload;

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
    plansOpened = 0;
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> show(
    WidgetTester tester,
    CreateCommunityState state, {
    double textScale = 1,
    double height = 800,
    bool isDark = true,
  }) async {
    tester.view.physicalSize = Size(360, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    upload = Completer();
    cubit = _Create(state);
    final communities = _Communities();
    addTearDown(communities.close);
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
        MaterialPageRoute<void>(
          builder: (_) => BlocProvider<CreateCommunityCubit>(
            create: (_) => cubit,
            child: CreateCommunityPage(
              communities: communities,
              onOpenPlans: () => plansOpened++,
              pickImage: (onStarted) {
                onStarted();
                return upload.future;
              },
              pricingRoute: () => MaterialPageRoute(
                builder: (_) => const Scaffold(body: Text('Pricing')),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  VoidCallback? buttonOf(WidgetTester tester, String label) => tester
      .widget<TextButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is TextButton),
        ),
      )
      .onPressed;

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.pump();
    await tester.tap(find.text(label).last);
    await settle(tester);
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  Future<void> clearToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('goes through the four steps and back', (tester) async {
    await show(
      tester,
      CreateCommunityState(
        plansStatus: OwnPlansStatus.loaded,
        relays: [_relay(_premium, CreateRelayAccess.allowed)],
        selectedRelay: _premium,
      ),
    );
    expect(find.text('Step 1 of 4: basics'), findsWidgets);
    expect(buttonOf(tester, 'Next'), isNull);
    await tester.enterText(find.byType(TextField).first, 'Winter Series');
    await tester.enterText(find.byType(TextField).last, 'Weekly');
    await tester.pump();
    await tap(tester, 'Next');
    expect(find.text('Step 2 of 4: access'), findsWidgets);
    await tap(tester, 'Invite only');
    expect(cubit.state.isInviteOnly, isTrue);
    await tap(tester, 'Subscribers');
    expect(cubit.state.isForSubscribers, isTrue);
    await tap(tester, 'Next');
    expect(find.text('Step 3 of 4: relay'), findsWidgets);
    expect(find.text('You can create here'), findsOneWidget);
    await tap(tester, 'Next');
    expect(find.text('Step 4 of 4: review'), findsWidgets);
    expect(find.text('Winter Series'), findsOneWidget);
    expect(find.text('Weekly'), findsOneWidget);
    expect(find.text('Subscribers'), findsOneWidget);
    expect(find.text('premium.yakihonne.com'), findsOneWidget);
    expect(find.textContaining('approve 5 events'), findsOneWidget);

    for (final label in ['3 of 4: relay', '2 of 4: access', '1 of 4: basics']) {
      await goBack(tester);
      expect(find.text('Step $label'), findsWidgets);
    }
    expect(find.text('Winter Series'), findsOneWidget);
    await goBack(tester);
    expect(find.text('The list'), findsOneWidget);
    expect(cubit.isClosed, isTrue);
  });

  testWidgets('waits for a picture before going on', (tester) async {
    await show(tester, _state(CreateCommunityStep.basics));
    await tester.tap(find.bySemanticsLabel('Add a picture'));
    await tester.pump();
    expect(buttonOf(tester, 'Next'), isNull);
    upload.complete('https://a/p.png');
    await settle(tester);
    expect(cubit.asked, [('picture', 'https://a/p.png')]);
    expect(buttonOf(tester, 'Next'), isNotNull);
  });

  testWidgets('leaving during an upload breaks nothing', (tester) async {
    await show(tester, _state(CreateCommunityStep.basics));
    await tester.tap(find.bySemanticsLabel('Add a picture'));
    await tester.pump();
    await goBack(tester);
    expect(cubit.isClosed, isTrue);
    upload.complete(null);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without plans Subscribers leads to the Plans tab', (
    tester,
  ) async {
    await show(
      tester,
      _state(CreateCommunityStep.access, plans: OwnPlansStatus.none),
    );
    await tap(tester, 'Subscribers');
    expect(cubit.state.isForSubscribers, isFalse);
    expect(plansOpened, 1);
    expect(find.text('The list'), findsOneWidget);
  });

  testWidgets('plans that were not loaded can be loaded again', (tester) async {
    await show(
      tester,
      _state(CreateCommunityStep.access, plans: OwnPlansStatus.notLoaded),
    );
    expect(find.textContaining('Tap to try again'), findsOneWidget);
    await tap(tester, 'Subscribers');
    expect(cubit.asked, ['plans']);
    expect(plansOpened, 0);
    expect(cubit.state.isForSubscribers, isFalse);
  });

  testWidgets('each relay says what it answered', (tester) async {
    await show(
      tester,
      _state(
        CreateCommunityStep.relay,
        relays: [
          _relay(_premium, CreateRelayAccess.needsPlan),
          _relay(
            _pyramid,
            CreateRelayAccess.asksOnCreate,
            isFromCommunity: true,
          ),
          for (final access in [
            CreateRelayAccess.needsInvite,
            CreateRelayAccess.noGroups,
            CreateRelayAccess.unreachable,
            CreateRelayAccess.checking,
          ])
            _relay('wss://${access.name.toLowerCase()}.example', access),
        ],
      ),
      height: 1200,
    );
    for (final text in [
      'YakiHonne’s premium relay. Recommended.',
      'Needs a paid plan',
      'From one of your communities.',
      'The relay answers when you create',
      'Needs an invite to this relay',
      'No communities on this relay',
      'The relay isn’t answering',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(buttonOf(tester, 'Next'), isNull);
    await tap(tester, 'needsinvite.example');
    expect(cubit.state.selectedRelay, _premium);
    await tap(tester, 'pyramid.fiatjaf.com');
    expect(cubit.state.selectedRelay, _pyramid);
    expect(buttonOf(tester, 'Next'), isNotNull);

    await tap(tester, 'See plans');
    expect(find.text('Pricing'), findsOneWidget);
    expect(cubit.asked, isEmpty);
    await goBack(tester);
    expect(cubit.asked, [('check', _premium)]);
  });

  testWidgets('says how many approvals are left', (tester) async {
    const parts = CreateCommunityPart.values;
    for (final (done, text) in [
      (3, 'approve 2 more events'),
      (4, 'approve 1 more event.'),
      (5, 'Keep the app open until it’s done.'),
    ]) {
      await show(
        tester,
        _state(
          CreateCommunityStep.review,
          isForSubscribers: true,
          signed: parts.take(done).toSet(),
        ),
      );
      expect(find.textContaining(text), findsOneWidget, reason: '$done');
    }
    expect(find.textContaining('Your signer'), findsNothing);
  });

  testWidgets('opens the new community, with the list behind it', (
    tester,
  ) async {
    await show(tester, _state(CreateCommunityStep.review));
    cubit.results.add(CreateCommunityResult.created);
    await tap(tester, 'Create community');
    expect(find.byType(CommunityPage), findsOneWidget);
    expect(find.byType(CreateCommunityPage), findsNothing);
    expect(find.text('Your community is ready'), findsOneWidget);
    await clearToasts(tester);
    await goBack(tester);
    expect(find.text('The list'), findsOneWidget);
  });

  for (final (result, before, after) in [
    (
      CreateCommunityResult.refused,
      'This relay doesn’t let you create a community.',
      'The relay refused this.',
    ),
    (
      CreateCommunityResult.notJoined,
      'We couldn’t add you to this relay, so the community wasn’t created. '
          'Please try again later.',
      null,
    ),
    (
      CreateCommunityResult.notSigned,
      'That didn’t work. Please try again.',
      'It stopped partway. Tap Create community to continue where it left off.',
    ),
    (
      CreateCommunityResult.stopped,
      'The relay didn’t answer. Please try again.',
      'It stopped partway. Tap Create community to continue where it left off.',
    ),
    (
      CreateCommunityResult.plansNotUpdated,
      null,
      'Your community is made, but it isn’t in your plans yet. Tap Create community to finish.',
    ),
  ]) {
    testWidgets('${result.name} is explained', (tester) async {
      for (final (signed, message) in [
        (<CreateCommunityPart>{}, before),
        ({CreateCommunityPart.group}, after),
      ]) {
        if (message == null) continue;
        await show(tester, _state(CreateCommunityStep.review, signed: signed));
        cubit.results.add(result);
        await tap(tester, 'Create community');
        expect(find.text(message), findsOneWidget);
        expect(find.text('Step 4 of 4: review'), findsWidgets);
        expect(buttonOf(tester, 'Create community'), isNotNull);
        await clearToasts(tester);
      }
    });
  }

  testWidgets('signs in and goes on, or stays when the user says no', (
    tester,
  ) async {
    await show(tester, _state(CreateCommunityStep.review));
    cubit.results.add(CreateCommunityResult.signInNeeded);
    await tap(tester, 'Create community');
    expect(find.text('Sign in to premium.yakihonne.com?'), findsOneWidget);
    await tap(tester, 'Not now');
    expect(cubit.asked, ['create']);
    expect(find.text('Step 4 of 4: review'), findsWidgets);

    cubit
      ..canSignIn = false
      ..results.add(CreateCommunityResult.signInNeeded);
    await tap(tester, 'Create community');
    await tap(tester, 'Sign in');
    expect(cubit.asked, ['create', 'create', 'signIn']);
    expect(find.text('That didn’t work. Please try again.'), findsOneWidget);
    await clearToasts(tester);

    cubit
      ..canSignIn = true
      ..asked.clear()
      ..results.addAll([
        CreateCommunityResult.signInNeeded,
        CreateCommunityResult.created,
      ]);
    await tap(tester, 'Create community');
    await tap(tester, 'Sign in');
    expect(cubit.asked, ['create', 'signIn', 'create']);
    expect(find.byType(CommunityPage), findsOneWidget);
    await clearToasts(tester);
  });

  testWidgets('cannot be left while it is creating', (tester) async {
    await show(tester, _state(CreateCommunityStep.review, isCreating: true));
    expect(find.text('Create community'), findsNothing);
    await goBack(tester);
    expect(find.text('Step 4 of 4: review'), findsWidgets);
    expect(cubit.isClosed, isFalse);
  });

  testWidgets('access and relay are fixed once it was made', (tester) async {
    await show(
      tester,
      _state(CreateCommunityStep.access, signed: {CreateCommunityPart.group}),
    );
    await tap(tester, 'Invite only');
    expect(cubit.state.isInviteOnly, isFalse);
    await show(
      tester,
      _state(
        CreateCommunityStep.relay,
        signed: {CreateCommunityPart.group},
        relays: [
          _relay(_premium, CreateRelayAccess.allowed),
          _relay(_pyramid, CreateRelayAccess.allowed),
        ],
      ),
    );
    await tap(tester, 'pyramid.fiatjaf.com');
    expect(cubit.state.selectedRelay, _premium);
  });

  for (final locale in AppLocale.values) {
    testWidgets('fits large text in ${locale.name}', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(locale));
      for (final (step, plans) in [
        (CreateCommunityStep.basics, OwnPlansStatus.loaded),
        (CreateCommunityStep.access, OwnPlansStatus.none),
        (CreateCommunityStep.relay, OwnPlansStatus.loaded),
        (CreateCommunityStep.review, OwnPlansStatus.loaded),
      ]) {
        await show(
          tester,
          _state(
            step,
            plans: plans,
            isForSubscribers: step == CreateCommunityStep.review,
            relays: [
              _relay(_premium, CreateRelayAccess.needsPlan),
              _relay(_pyramid, CreateRelayAccess.needsInvite),
            ],
          ),
          textScale: 1.6,
          height: 640,
          isDark: false,
        );
        expect(tester.takeException(), isNull, reason: '$locale $step');
      }
    });
  }
}
