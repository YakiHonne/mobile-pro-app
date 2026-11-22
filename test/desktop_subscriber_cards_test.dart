import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/views/subscribers/widgets/subscriber_card_layout.dart';

void main() {
  testWidgets('cards use available width and account for text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var width = 700.0;
    var scale = 1.0;
    late StateSetter resize;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                resize = setState;
                return SizedBox(
                  width: width,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(scale),
                    ),
                    child: SubscriberCardLayout(
                      padding: EdgeInsets.zero,
                      itemCount: 3,
                      itemBuilder: (context, i) => SizedBox(
                        height: 60,
                        child: Text('Card $i'),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.text('Card 1')).dy,
      greaterThan(tester.getTopLeft(find.text('Card 0')).dy),
    );
    resize(() => width = 900);
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('Card 1')).dy,
      tester.getTopLeft(find.text('Card 0')).dy,
    );
    resize(() => scale = 2);
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('Card 1')).dy,
      greaterThan(tester.getTopLeft(find.text('Card 0')).dy),
    );
    expect(tester.takeException(), isNull);
  });
}
