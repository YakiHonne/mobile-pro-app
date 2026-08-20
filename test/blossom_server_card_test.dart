import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/utils/theme/theme.dart';
import 'package:yaki_pro/views/media/widgets/yakipro_server_banner.dart';

const _kMb = 1024 * 1024;
const _quota = 500 * _kMb;

/// Every display case of the card, stacked the way the mock shows them.
const _cases = <(String, int, bool, bool, bool)>[
  ('Not full · not in list', 120 * _kMb, false, true, false),
  ('Not full · already in list', 120 * _kMb, false, false, false),
  ('Full · not in list', _quota, false, true, true),
  ('Full · already in list', _quota, false, false, true),
  ('Loading usage', 0, true, true, false),
];

/// Without the real font the golden renders every glyph as a box.
Future<void> _loadFonts() async {
  final loader = FontLoader('DMSans');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File('assets/fonts/DMSans-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('card renders every display case without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      TranslationProvider(
        // The glow border and the spinner tick forever; freeze them so the
        // golden is a fixed frame.
        child: TickerMode(
          enabled: false,
          child: MaterialApp(
            theme: AppPreferredThemes.dark(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final (label, consumed, loading, add, full) in _cases)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label),
                            BlossomServerCard(
                              host: 'blossom.yakihonne.com',
                              consumed: consumed,
                              quota: _quota,
                              isLoading: loading,
                              showAdd: add,
                              showUpgrade: full,
                              onAdd: () {},
                              onUpgrade: () {},
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    // Add button on 3 cases, Upgrade on 2.
    expect(find.text(t.media_yakipro_server_action), findsNWidgets(3));
    expect(find.text(t.usage_upgrade), findsNWidgets(2));
    expect(find.text(t.usage_limit_reached_short), findsNWidgets(2));
    expect(find.text('120.0 MB'), findsNWidgets(2));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/blossom_server_card.png'),
    );
  });
}
