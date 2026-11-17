import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/workspace/synthetic_content_workspace.dart';

void main() {
  testWidgets('example draft reopens while the guide retains its own route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: SyntheticContentWorkspace()),
    );
    await tester.tap(find.text('New example draft'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Synthetic title',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Article'),
      'Synthetic body',
    );
    await tester.tap(find.text('Planning an article'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View example outline'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep example in memory'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic title'), findsOneWidget);
    expect(find.text('Example outline'), findsOneWidget);
    await tester.tap(find.text('Synthetic title'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic body'), findsOneWidget);
    expect(find.text('Example outline'), findsOneWidget);
  });
}
