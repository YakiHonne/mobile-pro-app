import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/settings_cubit/identity_storage_failure.dart';
import 'package:yaki_pro/views/startup/identity_storage_failure_screen.dart';

void main() {
  final translations = <String, List<String>>{
    'en': [
      'Restore previous identity',
      'Recovery could not be completed',
      'Finish account update',
    ],
    'es': [
      'Restaurar identidad anterior',
      'No se pudo completar la recuperación',
      'Completar actualización',
    ],
    'fr': [
      'Restaurer l’identité précédente',
      'La récupération a échoué',
      'Terminer la mise à jour',
    ],
    'ja': ['以前の本人情報を復元', '復旧できませんでした', 'アカウント更新を完了'],
    'zh': ['恢复先前身份', '无法完成恢复', '完成账户更新'],
  };
  for (final entry in translations.entries) {
    testWidgets('recovery guidance is localized in ${entry.key}', (
      tester,
    ) async {
      tester.binding.platformDispatcher.localesTestValue = [Locale(entry.key)];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
      var calls = 0;
      await tester.pumpWidget(
        IdentityStorageFailureApp(
          reason: IdentityStorageFailureReason.interruptedUpdate,
          restorePrevious: () async {
            calls++;
            throw StateError('synthetic');
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, 0);
      await tester.tap(find.text(entry.value[0]));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.textContaining(entry.value[1]), findsOneWidget);
      await tester.pumpWidget(
        IdentityStorageFailureApp(
          key: const ValueKey('pending'),
          reason: IdentityStorageFailureReason.interruptedUpdate,
          resumePending: true,
          restorePrevious: () async {},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(entry.value[2]), findsOneWidget);
    });
  }

  final conflictLabels = <String, List<String>>{
    'en': ['Keep saved identity', 'Keep older identity'],
    'es': ['Conservar identidad guardada', 'Conservar identidad anterior'],
    'fr': ['Garder l’identité enregistrée', 'Garder l’ancienne identité'],
    'ja': ['保存済みの本人情報を保持', '以前の本人情報を保持'],
    'zh': ['保留已保存的身份', '保留旧身份'],
  };
  for (final entry in conflictLabels.entries) {
    testWidgets('conflict choices are explicit in ${entry.key}', (
      tester,
    ) async {
      tester.binding.platformDispatcher.localesTestValue = [Locale(entry.key)];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
      var saved = 0;
      var old = 0;
      await tester.pumpWidget(
        IdentityStorageFailureApp(
          reason: IdentityStorageFailureReason.interruptedUpdate,
          keepSaved: () async {
            saved++;
          },
          keepOld: () async {
            old++;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(saved, 0);
      expect(old, 0);
      expect(find.text(entry.value[0]), findsOneWidget);
      await tester.ensureVisible(find.text(entry.value[1]));
      await tester.tap(find.text(entry.value[1]));
      await tester.pumpAndSettle();
      expect(saved, 0);
      expect(old, 1);
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, entry.value[0]),
            )
            .onPressed,
        isNull,
      );
    });
  }

  testWidgets('pending first update presents a distinct recovery action', (
    tester,
  ) async {
    var called = false;
    await tester.pumpWidget(
      IdentityStorageFailureApp(
        reason: IdentityStorageFailureReason.interruptedUpdate,
        resumePending: true,
        restorePrevious: () async {
          called = true;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Restore previous identity'), findsNothing);
    await tester.tap(find.text('Finish account update'));
    await tester.pumpAndSettle();
    expect(called, isTrue);
    expect(find.textContaining('Account update restored'), findsOneWidget);
  });

  testWidgets('failed recovery reports the problem without claiming success', (
    tester,
  ) async {
    await tester.pumpWidget(
      IdentityStorageFailureApp(
        reason: IdentityStorageFailureReason.interruptedUpdate,
        restorePrevious: () async {
          throw StateError('synthetic');
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore previous identity'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Recovery could not be completed'),
      findsOneWidget,
    );
    expect(find.textContaining('Previous identity restored'), findsNothing);
  });

  testWidgets('previous identity is restored only after explicit action', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      IdentityStorageFailureApp(
        reason: IdentityStorageFailureReason.interruptedUpdate,
        restorePrevious: () async {
          calls++;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(find.text('Restore previous identity'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(
      find.textContaining('Quit and reopen Yaki Pro to validate it'),
      findsOneWidget,
    );
  });

  testWidgets('legacy data screen warns against deleting the profile', (
    tester,
  ) async {
    await tester.pumpWidget(
      const IdentityStorageFailureApp(
        reason: IdentityStorageFailureReason.legacyMigrationBlocked,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Do not delete the profile'), findsOneWidget);
  });

  testWidgets('unavailable store screen offers recovery guidance', (
    tester,
  ) async {
    await tester.pumpWidget(
      const IdentityStorageFailureApp(
        reason: IdentityStorageFailureReason.unavailable,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Unlock your system credential store'),
      findsOneWidget,
    );
  });

  testWidgets('interrupted update screen does not suggest retrying sign-in', (
    tester,
  ) async {
    await tester.pumpWidget(
      const IdentityStorageFailureApp(
        reason: IdentityStorageFailureReason.interruptedUpdate,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Do not delete the profile or retry sign-in'),
      findsOneWidget,
    );
  });
}
