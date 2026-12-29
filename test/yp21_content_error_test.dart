import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/content_cubit/content_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/models/article_model.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/content/content_screen.dart';
import 'package:yaki_pro/views/content/widgets/article_card.dart';

/// Holds a fixed state and records which retry the screen asked for.
class _Content extends ContentCubit {
  _Content(this._fixed) : super(pubkey: () => null);
  final ContentState _fixed;
  final calls = <String>[];

  @override
  Future<void> initialize({ContentTab initialTab = ContentTab.notes}) async =>
      emit(_fixed);
  @override
  Future<void> refresh() async => calls.add('refresh');
  @override
  Future<void> loadMore() async => calls.add('loadMore');
}

Article _article() => Article.fromEvent(
  Event.partial(
    pubkey: 'a' * 64,
    createdAt: 1735689600,
    kind: 30023,
    tags: const [
      ['d', 'synthetic'],
      ['title', 'Synthetic article'],
    ],
    content: 'Synthetic body',
  ),
);

void main() {
  late ThemeCubit theme;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    theme = ThemeCubit();
  });
  tearDown(() => theme.close());

  Future<_Content> pump(WidgetTester tester, ContentState state) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cubit = _Content(state);
    await tester.pumpWidget(
      BlocProvider.value(
        value: theme,
        child: TranslationProvider(
          child: MaterialApp(
            builder: (context, child) => ResponsiveBreakpoints.builder(
              breakpoints: kResponsiveBreakpoints,
              child: child!,
            ),
            home: Scaffold(body: ContentScreen(createCubit: () => cubit)),
          ),
        ),
      ),
    );
    await tester.pump();
    return cubit;
  }

  testWidgets('a failed first load shows the error and Retry reloads', (
    tester,
  ) async {
    final cubit = await pump(
      tester,
      const ContentState(status: ContentStatus.error),
    );
    expect(find.text(t.desktopContentLoadError), findsOneWidget);
    await tester.tap(find.text(t.sub_retry));
    expect(cubit.calls, ['refresh']);
  });

  testWidgets('a failed scheduled load shows the error and Retry reloads', (
    tester,
  ) async {
    final cubit = await pump(
      tester,
      const ContentState(
        status: ContentStatus.error,
        noteFilter: ContentNoteFilter.scheduled,
        hasMore: false,
      ),
    );
    expect(find.text(t.desktopContentLoadError), findsOneWidget);
    await tester.tap(find.text(t.sub_retry));
    expect(cubit.calls, ['refresh']);
  });

  testWidgets('a failed load more keeps the list and retries below it', (
    tester,
  ) async {
    final cubit = await pump(
      tester,
      ContentState(
        status: ContentStatus.error,
        tab: ContentTab.articles,
        articles: [_article()],
      ),
    );
    expect(
      tester.getTopLeft(find.text(t.desktopContentLoadError)).dy,
      greaterThan(tester.getBottomLeft(find.byType(ArticleCard)).dy),
    );
    await tester.tap(find.text(t.sub_retry));
    expect(cubit.calls, ['loadMore']);
  });

  testWidgets('desktop keeps the error above the list', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final cubit = await pump(
      tester,
      ContentState(
        status: ContentStatus.error,
        tab: ContentTab.articles,
        articles: [_article()],
      ),
    );
    final error = tester.getBottomLeft(find.text(t.desktopContentLoadError)).dy;
    final card = tester.getTopLeft(find.byType(ArticleCard)).dy;
    await tester.tap(find.text(t.sub_retry));
    debugDefaultTargetPlatformOverride = null;
    expect(error, lessThan(card));
    expect(cubit.calls, ['refresh']);
  });
}
