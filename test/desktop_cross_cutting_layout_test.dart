import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/blossom_cubit/blossom_cubit.dart';
import 'package:yaki_pro/logic/blossom_cubit/blossom_state.dart';
import 'package:yaki_pro/models/blossom_media.dart';
import 'package:yaki_pro/repositories/blossom_repository.dart';
import 'package:yaki_pro/views/media/widgets/media_grid_view.dart';
import 'package:yaki_pro/views/media/widgets/media_item_actions.dart';
import 'package:yaki_pro/views/pricing/widgets/lightning_invoice_sheet.dart';
import 'package:yaki_pro/views/widgets/desktop_media_unavailable.dart';

void main() {
  for (final locale in AppLocale.values) {
    for (final scale in [1.5, 2.0]) {
      testWidgets('localized QR and deferred media $locale ${scale}x', (
        tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(locale));
        addTearDown(() => LocaleSettings.setLocaleRawSync('en'));
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(240, 240);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final stream = StreamController<Map<String, dynamic>>();
        addTearDown(stream.close);
        Widget app(Widget child, {TextDirection? direction}) =>
            TranslationProvider(
              child: MaterialApp(
                locale: Locale(locale.languageCode),
                supportedLocales: const [
                  Locale('en'),
                  Locale('es'),
                  Locale('fr'),
                  Locale('ja'),
                  Locale('zh'),
                ],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: Directionality(
                    textDirection: direction ?? TextDirection.ltr,
                    child: child!,
                  ),
                ),
                home: Scaffold(body: child),
              ),
            );
        await tester.pumpWidget(
          app(
            LightningInvoiceSheet(
              invoice: 'synthetic-invoice',
              planName: 'A long synthetic plan name for wrapping',
              sats: '123456',
              pubkey: 'synthetic',
              onPaymentHint: () async {},
              isCurrent: () => true,
              paymentStream: (_) => stream.stream,
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(QrImageView), findsOneWidget);
        await tester.ensureVisible(find.text(t.pricing_cancel));
        await tester.pump();
        expect(find.text(t.pricing_cancel).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(
          app(const DesktopMediaUnavailable(), direction: TextDirection.rtl),
        );
        await tester.ensureVisible(find.text(t.ok));
        await tester.pump();
        expect(find.text(t.ok).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  testWidgets('synthetic media grid resizes and has a 48 pixel menu target', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cubit = BlossomCubit(
      repository: BlossomRepository(),
      blossomServers: [],
      pubkey: 'synthetic',
    );
    addTearDown(cubit.close);
    const item = BlossomAggregatedMedia(
      media: BlossomMedia(
        url: 'invalid',
        sha256: '1234567890abcdef',
        size: 123456,
        type: 'video/mp4',
        uploaded: 1700000000,
      ),
      serverUrls: [],
    );
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [MediaGridView(state: BlossomState.initial())],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(MediaGridItem), findsNothing);
    expect(tester.takeException(), isNull);
    for (final size in [const Size(240, 240), const Size(700, 400)]) {
      for (final scale in [1.5, 2.0]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          TranslationProvider(
            child: BlocProvider.value(
              value: cubit,
              child: MaterialApp(
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: Scaffold(
                  body: CustomScrollView(
                    slivers: [
                      MediaGridView(
                        state: BlossomState.initial().copyWith(
                          filteredMedia: [item, item, item],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final menu = find
            .descendant(
              of: find.byType(MediaMenu).first,
              matching: find.byType(GestureDetector),
            )
            .first;
        expect(tester.getSize(menu).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(menu).height, greaterThanOrEqualTo(48));
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
