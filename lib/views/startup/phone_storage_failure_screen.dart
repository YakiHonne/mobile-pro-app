import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../logic/theme_cubit/theme_cubit.dart';
import '../../utils/utils.dart';
import '../widgets/fluid_blur_container.dart';
import '../widgets/response_snackbar.dart';

/// Shown instead of the app when a phone cannot read its account storage.
/// [retry] starts the app, replacing this screen, or throws.
class PhoneStorageFailureApp extends StatelessWidget {
  const PhoneStorageFailureApp({
    super.key,
    required this.retry,
    required this.removeAccount,
  });

  final Future<void> Function() retry;
  final Future<void> Function() removeAccount;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ThemeCubit(),
      child: BlocBuilder<ThemeCubit, ThemeState>(
        builder: (context, themeState) => MaterialApp(
          title: 'YakiPro',
          debugShowCheckedModeBanner: false,
          theme: themeState.theme,
          locale: TranslationProvider.of(context).flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(themeState.textScaleFactor),
            ),
            child: child!,
          ),
          home: _PhoneStorageFailureScreen(
            retry: retry,
            removeAccount: removeAccount,
          ),
        ),
      ),
    );
  }
}

class _PhoneStorageFailureScreen extends StatefulWidget {
  const _PhoneStorageFailureScreen({
    required this.retry,
    required this.removeAccount,
  });

  final Future<void> Function() retry;
  final Future<void> Function() removeAccount;

  @override
  State<_PhoneStorageFailureScreen> createState() =>
      _PhoneStorageFailureScreenState();
}

class _PhoneStorageFailureScreenState
    extends State<_PhoneStorageFailureScreen> {
  bool _busy = false;
  String? _note;

  Future<void> _retry() async {
    setState(() => _busy = true);
    try {
      await widget.retry();
    } catch (_) {
      _finish((t) => t.storage_failure_still);
    }
  }

  Future<void> _remove() async {
    setState(() => _busy = true);
    try {
      await widget.removeAccount();
    } catch (_) {
      _finish((t) => t.storage_failure_not_removed);
      return;
    }
    await _retry();
  }

  void _finish(String Function(Translations t) note) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _note = note(context.t);
    });
  }

  void _confirmRemoval() => showCupertinoDeletionDialogue(
    context: context,
    title: context.t.storage_failure_confirm_title,
    description:
        '${context.t.storage_failure_confirm_desc}\n\n'
        '${context.t.storage_failure_confirm_backup}',
    buttonText: context.t.storage_failure_confirm_button,
    setMaxLine: true,
    onDelete: _remove,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.6),
            radius: 0.77,
            colors: [
              theme.primaryColor.withValues(alpha: 0.13),
              theme.primaryColor.withValues(alpha: 0),
            ],
          ),
        ),
        child: SizedBox.expand(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 44, 20, 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    children: [
                      SvgPicture.asset(
                        dark
                            ? LogosIcons.logoMarkWhite
                            : LogosIcons.logoMarkBlack,
                        width: 40,
                        height: 40,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        context.t.app_name,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                        ),
                      ),
                      const SizedBox(height: 30),
                      _card(theme, dark),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(ThemeData theme, bool dark) {
    final note = _note;
    final body = theme.textTheme.labelLarge?.copyWith(
      height: 1.45,
      color: theme.primaryColorDark.withValues(alpha: 0.68),
    );
    final buttonText = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w600,
    );

    return FluidContainer(
      customBorderRadius: BorderRadius.circular(20),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t.storage_failure_title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Text(context.t.storage_failure_body, style: body),
          const SizedBox(height: 10),
          Text(context.t.storage_failure_hint, style: body),
          if (note != null && !_busy) ...[
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: kRed.withValues(alpha: 0.1),
                  border: Border.all(color: kRed.withValues(alpha: 0.45)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  note,
                  style: body?.copyWith(color: theme.primaryColorDark),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          TextButton(
            onPressed: _busy ? null : _retry,
            style: const ButtonStyle(
              minimumSize: WidgetStatePropertyAll(Size.fromHeight(46)),
            ),
            child: _busy
                ? SpinKitCircle(color: theme.primaryColorDark, size: 16)
                : Text(context.t.storage_failure_retry, style: buttonText),
          ),
          const SizedBox(height: 6),
          Opacity(
            opacity: _busy ? 0.4 : 1,
            child: TextButton(
              onPressed: _busy ? null : _confirmRemoval,
              style: ButtonStyle(
                minimumSize: const WidgetStatePropertyAll(Size.fromHeight(46)),
                backgroundBuilder: (_, _, child) => child!,
              ),
              child: Text(
                context.t.storage_failure_remove,
                style: buttonText?.copyWith(
                  color: dark ? kRed : const Color(0xffd92f2f),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
