import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/common/nostr_features/zap_goals.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/widgets/zap_goal_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final signer = () {
    final privateKey = 1.toRadixString(16).padLeft(64, '0');
    return Bip340EventSigner(privateKey, Keychain.getPublicKey(privateKey));
  }();

  Future<ZapGoal> goal({int sats = 100, int? closedAt}) async {
    final event = (await Event.genEvent(
      signer: signer,
      kind: zapGoalKind,
      content: 'studio fund',
      tags: [
        ['amount', '${sats * 1000}'],
        ['relays', 'wss://relay.example'],
        if (closedAt != null) ['closed_at', '$closedAt'],
      ],
    ))!;
    return ZapGoal.parse(event)!;
  }

  Widget host(Widget child) => TranslationProvider(
    child: MaterialApp(
      home: Scaffold(body: Center(child: child)),
    ),
  );

  testWidgets('shows only a spinner while loading', (tester) async {
    await tester.pumpWidget(
      host(
        ZapGoalCard(
          goal: await goal(),
          progress: const ZapGoalProgress(50000, {}),
          loading: true,
        ),
      ),
    );

    expect(find.byType(SpinKitCircle), findsOneWidget);
    expect(find.text('studio fund'.capitalizeFirst()), findsNothing);
    expect(find.text('50%'), findsNothing);
  });

  testWidgets('shows partial verified progress with percent and tally', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        ZapGoalCard(
          goal: await goal(sats: 100),
          progress: const ZapGoalProgress(25000, {}),
        ),
      ),
    );

    expect(find.text('studio fund'.capitalizeFirst()), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(
      find.bySemanticsLabel(t.zapGoalTally(received: '25', target: '100')),
      findsOneWidget,
    );
    expect(find.text(t.zapGoalLabel), findsOneWidget);
    expect(find.text(t.zapGoalReached), findsNothing);
    expect(find.text(t.zapGoalUnverified), findsNothing);
  });

  testWidgets('switches to the reached badge at the target', (tester) async {
    await tester.pumpWidget(
      host(
        ZapGoalCard(
          goal: await goal(sats: 100),
          progress: const ZapGoalProgress(150000, {}),
        ),
      ),
    );

    expect(find.text(t.zapGoalReached), findsOneWidget);
    expect(find.text(t.zapGoalLabel), findsNothing);
    expect(find.text('150%'), findsOneWidget);
  });

  testWidgets('shows the unverified fallback without progress', (tester) async {
    await tester.pumpWidget(
      host(ZapGoalCard(goal: await goal(), progress: null)),
    );

    expect(find.text(t.zapGoalUnverified), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('shows the end date when the goal expires', (tester) async {
    final expiry = DateTime.now().add(const Duration(days: 30));
    final subject = await goal(closedAt: expiry.millisecondsSinceEpoch ~/ 1000);

    await tester.pumpWidget(
      host(ZapGoalCard(goal: subject, progress: const ZapGoalProgress(0, {}))),
    );

    final context = tester.element(find.byType(ZapGoalCard));
    final date = MaterialLocalizations.of(context).formatShortDate(
      DateTime.fromMillisecondsSinceEpoch(subject.closedAt! * 1000),
    );
    expect(find.text(t.zapGoalEnds(date: date)), findsOneWidget);
  });

  testWidgets('omits the end date for open-ended goals', (tester) async {
    await tester.pumpWidget(
      host(
        ZapGoalCard(goal: await goal(), progress: const ZapGoalProgress(0, {})),
      ),
    );

    expect(find.textContaining(t.zapGoalEnds(date: '')), findsNothing);
  });

  testWidgets('the supporters widget stays tappable', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        ZapGoalCard(
          goal: await goal(),
          progress: const ZapGoalProgress(10000, {'supporter': 10000}),
          supporters: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox(
              key: Key('supporters'),
              width: 40,
              height: 20,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('supporters')));
    expect(taps, 1);
  });

  testWidgets('contribute is only wired when a callback is provided', (
    tester,
  ) async {
    final subject = await goal();
    await tester.pumpWidget(
      host(ZapGoalCard(goal: subject, progress: const ZapGoalProgress(0, {}))),
    );
    expect(find.byType(Tooltip), findsNothing);

    var contributed = 0;
    await tester.pumpWidget(
      host(
        ZapGoalCard(
          goal: subject,
          progress: const ZapGoalProgress(0, {}),
          onContribute: () => contributed++,
        ),
      ),
    );
    expect(find.byType(Tooltip), findsOneWidget);

    await tester.tap(find.text(t.zapGoalLabel));
    expect(contributed, 1);
  });
}
