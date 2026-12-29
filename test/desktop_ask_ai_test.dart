import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:yaki_pro/views/ask_ai/widgets/chat_sheet.dart';
import 'package:yaki_pro/views/ask_ai/widgets/diff_sheet.dart';
import 'package:yaki_pro/views/widgets/custom_icon_buttons.dart';
import 'package:yaki_pro/common/responsive.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/ask_ai_cubit/ask_ai_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/models/yakipro_subscription_model.dart';
import 'package:yaki_pro/logic/subscription_cubit/usage_limit.dart';
import 'package:yaki_pro/views/ask_ai/ask_ai_screen.dart';

void main() {
  test('late requests, errors and editor changes are guarded', () async {
    var article = 'Original paragraph';
    final pending = Completer<Map<String, dynamic>?>();
    var writes = 0;
    final cubit = AskAiCubit(
      readMarkdown: () => article,
      writeMarkdown: (v) async {
        writes++;
        article = v;
      },
      request: (_, _) => pending.future,
      checkLimit: () async => null,
      refreshUsage: () {},
    );
    final request = cubit.send('change');
    expect(cubit.state.isLoading, isTrue);
    cubit.clear();
    pending.complete({'content': 'Revised paragraph'});
    await request;
    expect(cubit.state.messages, isEmpty);
    expect(writes, 0);
    await cubit.close();

    final next = AskAiCubit(
      readMarkdown: () => article,
      writeMarkdown: (v) async {
        writes++;
        article = v;
      },
      request: (_, _) async => {'content': 'Revised paragraph'},
      checkLimit: () async => null,
      refreshUsage: () {},
    );
    await next.send('change');
    expect(next.state.view, AskAiView.diff);
    article = 'User edited meanwhile';
    await next.acceptAll();
    expect(writes, 0);
    expect(next.state.error, isNotNull);
    await next.close();

    final failed = AskAiCubit(
      readMarkdown: () => article,
      writeMarkdown: (_) async {},
      request: (_, _) async => null,
      checkLimit: () async => null,
      refreshUsage: () {},
    );
    await failed.send('change');
    expect(failed.state.error, isNotNull);
    expect(failed.state.isLoading, isFalse);
    await failed.close();

    final late = Completer<Map<String, dynamic>?>();
    final disposed = AskAiCubit(
      readMarkdown: () => article,
      writeMarkdown: (_) async {
        writes++;
      },
      request: (_, _) => late.future,
      checkLimit: () async => null,
      refreshUsage: () {},
    );
    final inFlight = disposed.send('change');
    await disposed.close();
    late.complete({'content': 'late result'});
    await inFlight;
    expect(writes, 0);

    final success = AskAiCubit(
      readMarkdown: () => article,
      writeMarkdown: (value) async {
        writes++;
        article = value;
      },
      request: (_, _) async => {'content': 'A new paragraph'},
      checkLimit: () async => null,
      refreshUsage: () {},
    );
    await success.send('change');
    await success.acceptAll();
    expect(article, 'A new paragraph');
    expect(success.state.applied, isTrue);
    await success.close();
  });

  testWidgets('chat and diff fit short desktop window with long content', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    var article = 'Original paragraph ' * 40;
    final pending = Completer<Map<String, dynamic>?>();
    final cubit = AskAiCubit(
      readMarkdown: () => article,
      writeMarkdown: (v) async {
        article = v;
      },
      request: (_, _) => pending.future,
      checkLimit: () async => null,
      refreshUsage: () {},
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAskAi(context, cubit),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    subscriptionCubit.setUsageData(
      const YakiProUsageData(
        plan: 'basic',
        items: [
          YakiProUsageItem(
            key: kUsageKeyAskAi,
            label: 'AI',
            periodType: 'weekly',
            limit: 10,
            percentage: 100,
            resetAt: 0,
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(tester.takeException(), isNull);
    subscriptionCubit.setUsageData(
      const YakiProUsageData(plan: 'basic', items: []),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Long input ' * 30);
    await tester.pump();
    expect(tester.takeException(), isNull);
    final request = cubit.send('Synthetic request');
    await tester.pump();
    expect(tester.takeException(), isNull);
    pending.complete({
      'content': 'Revised paragraph ' * 40,
      'explanation': 'Long response ' * 50,
    });
    await request;
    await tester.pump();
    expect(cubit.state.view, AskAiView.diff);
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(700, 500);
    await tester.pump();
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text('Open'))).pop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  test(
    'individual decisions, rejection, failure quota and inactive editor',
    () async {
      var article = 'First original paragraph\n\nSecond original paragraph';
      var writes = 0;
      var active = true;
      final pending = Completer<Map<String, dynamic>?>();
      final guarded = AskAiCubit(
        readMarkdown: () => article,
        writeMarkdown: (_) async {
          writes++;
        },
        isEditorActive: () => active,
        request: (_, _) => pending.future,
        checkLimit: () async => null,
        refreshUsage: () {},
      );
      final inFlight = guarded.send('change');
      active = false;
      pending.complete({'content': 'stale'});
      await inFlight;
      expect(guarded.state.isLoading, isFalse);
      expect(guarded.state.hunks, isEmpty);
      expect(writes, 0);
      await guarded.close();

      final quota = AskAiCubit(
        readMarkdown: () => article,
        writeMarkdown: (_) async {},
        request: (_, _) async => null,
        checkLimit: () async =>
            const UsageLimit(UsageLimitKind.exhausted, 'quota'),
        refreshUsage: () {},
      );
      await quota.send('change');
      expect(quota.state.isLoading, isFalse);
      expect(quota.state.error, isNull);
      await quota.close();

      final cubit = AskAiCubit(
        readMarkdown: () => article,
        writeMarkdown: (v) async {
          article = v;
          writes++;
        },
        request: (_, _) async => {
          'content': 'First revised paragraph\n\nSecond revised paragraph',
        },
        checkLimit: () async => null,
        refreshUsage: () {},
      );
      await cubit.send('change');
      expect(cubit.state.changedHunkCount, 2);
      await cubit.toggleHunk(0, false);
      expect(cubit.state.hunks[0].accepted, isFalse);
      await cubit.acceptAll();
      expect(article, 'First revised paragraph\n\nSecond revised paragraph');
      expect(writes, 1);
      await cubit.send('change');
      cubit.rejectAll();
      expect(writes, 1);
      expect(cubit.state.applied, isTrue);
      await cubit.close();
    },
  );

  testWidgets('send control, dismissal during loading and short local pane', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    final pending = Completer<Map<String, dynamic>?>();
    String? sent;
    final cubit = AskAiCubit(
      readMarkdown: () => 'original',
      writeMarkdown: (_) async {},
      request: (message, _) {
        sent = message;
        return pending.future;
      },
      checkLimit: () async => null,
      refreshUsage: () {},
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAskAi(context, cubit),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Sent by button');
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is CustomIconButton && w.icon == LucideIcons.sendHorizontal,
      ),
    );
    await tester.pump();
    expect(sent, 'Sent by button');
    expect(cubit.state.isLoading, isTrue);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    Navigator.of(tester.element(find.text('Open'))).pop();
    await tester.pumpAndSettle();
    expect(cubit.state.isLoading, isTrue);
    pending.complete({'content': 'late', 'explanation': 'Late answer'});
    await tester.pump();
    expect(cubit.state.isLoading, isFalse);
    expect(cubit.state.changedHunkCount, greaterThan(0));
    // The editor always reopens on the conversation.
    cubit.showChat();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Late answer'), findsOneWidget);
    Navigator.of(tester.element(find.text('Open'))).pop();
    await tester.pumpAndSettle();

    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 240,
                child: BlocProvider.value(
                  value: cubit,
                  child: AiChatSheet(controller: controller, focusNode: focus),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField), 'Local pane input ' * 30);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('diff header actions accept keyboard in a local pane', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cubit = AskAiCubit(
      readMarkdown: () => 'old content',
      writeMarkdown: (_) async {},
      request: (_, _) async => {'content': 'new content'},
      checkLimit: () async => null,
      refreshUsage: () {},
    );
    addTearDown(cubit.close);
    await cubit.send('change');
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 240,
                child: BlocProvider.value(
                  value: cubit,
                  child: const AiDiffSheet(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final action = find
        .ancestor(of: find.text('Reject all'), matching: find.byType(InkWell))
        .first;
    await tester.ensureVisible(action);
    await tester.pump();
    Focus.of(tester.element(find.text('Reject all'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(cubit.state.applied, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets(
    'translated diff controls fit and remain reachable at large text',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => LocaleSettings.setLocale(AppLocale.en));
      for (final locale in AppLocale.values) {
        LocaleSettings.setLocale(locale);
        final cubit = AskAiCubit(
          readMarkdown: () => 'original',
          writeMarkdown: (_) async {},
          request: (_, _) async => {'content': 'revised'},
          checkLimit: () async => null,
          refreshUsage: () {},
        );
        await cubit.send('change');
        await tester.pumpWidget(
          TranslationProvider(
            child: MaterialApp(
              builder: (context, child) => ResponsiveBreakpoints.builder(
                breakpoints: kResponsiveBreakpoints,
                child: MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!,
                ),
              ),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 320,
                    height: 240,
                    child: BlocProvider.value(
                      value: cubit,
                      child: const AiDiffSheet(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: locale.name);
        final reject = find.text(t.diff_viewer_reject_all);
        expect(reject, findsOneWidget);
        await tester.ensureVisible(reject);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: locale.name);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        await cubit.close();
      }
    },
  );
}
