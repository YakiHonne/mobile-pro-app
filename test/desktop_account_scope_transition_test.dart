import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/desktop/workspace/desktop_account_scope.dart';

import 'desktop_article_editor_integration_test.dart' show FixtureSigner;

void main() {
  testWidgets('rapid sign-out and return still discard the old subtree', (
    tester,
  ) async {
    final signer = FixtureSigner();
    final signers = StreamController<EventSigner?>.broadcast();
    addTearDown(signers.close);
    await tester.pumpWidget(
      MaterialApp(
        home: DesktopAccountScope(
          signers: signers.stream,
          initialSigner: signer,
          builder: (_) => const Scaffold(body: TextField()),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Old draft view');
    signers.add(null);
    signers.add(signer);
    await tester.pump();
    await tester.pump();
    expect(find.text('Old draft view'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });
}
