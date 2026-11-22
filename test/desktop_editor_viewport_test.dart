import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/views/widgets/desktop_editor_viewport.dart';

void main() {
  testWidgets('editor fills a tall pane and short panes can scroll', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget fixture(double height) => MaterialApp(
      home: Center(
        child: SizedBox(
          width: 400,
          height: height,
          child: DesktopEditorViewport(
            builder: (editorHeight) => Column(
              children: [
                const SizedBox(height: 80, child: Text('Header')),
                if (editorHeight == null)
                  const Expanded(child: ColoredBox(color: Colors.blue))
                else
                  SizedBox(height: editorHeight),
                const SizedBox(height: 180, child: Text('Toolbar')),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(fixture(700));
    expect(
      tester.getBottomLeft(find.text('Toolbar')).dy,
      lessThanOrEqualTo(750),
    );
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(fixture(240));
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    await tester.ensureVisible(find.text('Toolbar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
