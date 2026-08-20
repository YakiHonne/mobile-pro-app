import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/common/responsive.dart';

Widget _app(Size size, {Widget? child}) => MediaQuery(
  data: MediaQueryData(size: size),
  child: MaterialApp(
    home: ResponsiveBreakpoints.builder(
      breakpoints: kResponsiveBreakpoints,
      child: child ?? const ReadableColumn(child: SizedBox.expand()),
    ),
  ),
);

void main() {
  testWidgets('phone width is left alone', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(const Size(400, 800)));
    await tester.pump(); // responsive_framework resolves on the second frame

    expect(tester.getSize(find.byType(SizedBox)).width, 400);
  });

  testWidgets('tablet width is capped to a readable column', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(const Size(1024, 768)));
    await tester.pump(); // responsive_framework resolves on the second frame

    expect(tester.getSize(find.byType(SizedBox)).width, 720);
  });

  // Sheets pass alignment: bottomCenter — centring them would leave the sheet
  // floating in the middle of a tablet screen.
  testWidgets('bottom alignment keeps a sheet anchored', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(
        const Size(1024, 768),
        child: const ReadableColumn(
          alignment: Alignment.bottomCenter,
          child: SizedBox(height: 100, width: double.infinity),
        ),
      ),
    );
    await tester.pump();

    final box = tester.getRect(find.byType(SizedBox));
    expect(box.bottom, 768);
    expect(box.width, 720);
  });
}
