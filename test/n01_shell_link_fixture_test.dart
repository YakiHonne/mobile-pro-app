import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/desktop/desktop_route_dropper.dart';
import 'package:yaki_pro/desktop/workspace/desktop_workspace_shell.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';

import 'support/n01_link_fixture.dart';

void main() {
  testWidgets(
    'excluded platform routes leave workspace and unsent text intact',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final dropper = DesktopRouteDropper();
      tester.binding.addObserver(dropper);
      addTearDown(() => tester.binding.removeObserver(dropper));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final editor = TextEditingController();
      addTearDown(editor.dispose);
      BuildContext? paneContext;
      for (final size in [
        const Size(1200, 800),
        const Size(390, 844),
        const Size(768, 1024),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: TranslationProvider(
              child: DesktopWorkspaceShell(
                mainBuilder: (context) {
                  paneContext = context;
                  return Scaffold(body: TextField(controller: editor));
                },
                companionBuilder: (_) => const Text('Guide fixture'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'unsent fixture');
        for (final route in [
          '',
          '/%invalid',
          'nostr:synthetic',
          '/${'x' * 4096}',
        ]) {
          expect(await tester.binding.handlePushRoute(route), isTrue);
        }
        await tester.pumpAndSettle();
        expect(editor.text, 'unsent fixture');
        expect(find.text('unsent fixture'), findsOneWidget);
        expect(find.byType(DesktopWorkspaceShell), findsOneWidget);
        Navigator.of(paneContext!).push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Internal detail')),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Internal detail'), findsOneWidget);
        expect(await tester.binding.handlePushRoute('/excluded'), isTrue);
        await tester.pumpAndSettle();
        expect(find.text('Internal detail'), findsOneWidget);
        Navigator.of(paneContext!).pop();
        await tester.pumpAndSettle();
        expect(find.text('unsent fixture'), findsOneWidget);
        expect(editor.text, 'unsent fixture');
      }
    },
  );

  testWidgets('synthetic pane navigation retains unsent text across sizes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final editor = TextEditingController();
    addTearDown(editor.dispose);
    BuildContext? paneContext;
    final intake = N01LinkFixture((id, current) async {
      if (current() && paneContext != null && paneContext!.mounted) {
        Navigator.of(paneContext!).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(body: Text('Fixture detail ${id[0]}')),
          ),
        );
      }
    });
    addTearDown(intake.dispose);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final size in [
      const Size(1200, 800),
      const Size(390, 844),
      const Size(768, 1024),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: TranslationProvider(
            child: DesktopWorkspaceShell(
              mainBuilder: (context) {
                paneContext = context;
                return Scaffold(body: TextField(controller: editor));
              },
              companionBuilder: (_) => const Text('Guide fixture'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'unsent fixture');
      intake.setReady();
      expect(intake.receive('yaki-fixture:note/${'a' * 64}'), Intake.accepted);
      await tester.pumpAndSettle();
      expect(find.text('Fixture detail a'), findsOneWidget);
      Navigator.of(paneContext!).pop();
      await tester.pumpAndSettle();
      expect(editor.text, 'unsent fixture');
      expect(find.text('unsent fixture'), findsOneWidget);
    }
  });
}
