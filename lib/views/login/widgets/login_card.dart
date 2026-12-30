import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/logify_cubit/logify_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/fluid_blur_container.dart';
import 'login_method_bodies.dart';
import 'save_key_body.dart';
import 'signup_body.dart';

enum LoginStep { options, key, bunker, signup, saveKey }

class LoginCard extends StatelessWidget {
  const LoginCard({
    super.key,
    required this.step,
    required this.loading,
    required this.obscureKey,
    required this.keyController,
    required this.bunkerController,
    required this.onStepChanged,
    required this.onToggleObscure,
    required this.onChanged,
    required this.onLoginWithKey,
    required this.onLoginWithAmber,
    required this.onLoginWithBunker,
    required this.onLoginWithGoogle,
    required this.onLoginSuccess,
    this.notice,
  });

  final LoginStep step;

  /// Shown above every step.
  final Widget? notice;
  final bool loading, obscureKey;
  final TextEditingController keyController, bunkerController;
  final ValueChanged<LoginStep> onStepChanged;
  final VoidCallback onToggleObscure,
      onChanged,
      onLoginWithKey,
      onLoginWithAmber,
      onLoginWithBunker,
      onLoginWithGoogle,
      onLoginSuccess;

  void _back(BuildContext context) {
    if (step != LoginStep.saveKey) {
      onStepChanged(LoginStep.options);
    } else if (!context.read<LogifyCubit>().state.isSettingAccount) {
      onStepChanged(LoginStep.signup);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSavingKey = step == LoginStep.saveKey;

    return Container(
      constraints: const BoxConstraints(maxWidth: 480),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor,
            blurRadius: 60,
            offset: const Offset(0, 24),
          ),
        ],
      ),
      child: FluidContainer(
        customBorderRadius: BorderRadius.circular(20),
        sigma: 18,
        backgroundAlpha: 0.35,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (step != LoginStep.options)
                  _CircleIconBtn(
                    icon: LucideIcons.chevronLeft,
                    onTap: () => _back(context),
                  )
                else
                  const SizedBox(width: 32),
                const Spacer(),
                if (!isSavingKey)
                  SvgPicture.asset(
                    theme.brightness == Brightness.dark
                        ? LogosIcons.logoMarkWhite
                        : LogosIcons.logoMarkBlack,
                    width: 28,
                    height: 28,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (!isSavingKey) ...[
              Text(
                context.t.login_eyebrow,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.highlightColor,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              isSavingKey
                  ? context.t.save_key_title
                  : context.t.login_connectToYakiPro,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            SizedBox(height: isSavingKey ? 8 : 20),
            ?notice,
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.06),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: KeyedSubtree(key: ValueKey(step), child: _body()),
            ),
            // Only signup needs a footer link back out — every other step
            // already has the highlighted "Create an account" card behind it.
            if (step == LoginStep.signup) ...[
              const SizedBox(height: 20),
              Divider(color: theme.dividerColor, height: 1),
              const SizedBox(height: 14),
              GestureDetector(
                onTap: () => onStepChanged(LoginStep.options),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    context.t.signup_haveAccount,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.primaryColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _body() {
    switch (step) {
      case LoginStep.options:
        return _LoginMethodOptions(
          onSelectKey: () => onStepChanged(LoginStep.key),
          onSelectAmber: onLoginWithAmber,
          onSelectBunker: () => onStepChanged(LoginStep.bunker),
          onSelectGoogle: onLoginWithGoogle,
          onSelectSignup: () => onStepChanged(LoginStep.signup),
        );
      case LoginStep.key:
        return LoginKeyBody(
          controller: keyController,
          obscure: obscureKey,
          loading: loading,
          onToggleObscure: onToggleObscure,
          onChanged: onChanged,
          onLogin: onLoginWithKey,
        );
      case LoginStep.bunker:
        return LoginBunkerBody(
          controller: bunkerController,
          loading: loading,
          onConnect: onLoginWithBunker,
          onQrSuccess: onLoginSuccess,
        );
      case LoginStep.signup:
        return SignupBody(onContinue: () => onStepChanged(LoginStep.saveKey));
      case LoginStep.saveKey:
        return const SaveKeyBody();
    }
  }
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: theme.dividerColor),
        ),
        child: Icon(icon, size: 16, color: theme.primaryColorDark),
      ),
    );
  }
}

// Conversation-style method list — mirrors the reference client's login options.
class _LoginMethodOptions extends StatelessWidget {
  const _LoginMethodOptions({
    required this.onSelectKey,
    required this.onSelectAmber,
    required this.onSelectBunker,
    required this.onSelectGoogle,
    required this.onSelectSignup,
  });

  final VoidCallback onSelectKey,
      onSelectAmber,
      onSelectBunker,
      onSelectGoogle,
      onSelectSignup;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MethodCard(
          icon: AppIcon(LucideIcons.key, size: 22, color: theme.primaryColor),
          title: t.login_methodPrivateKey,
          desc: t.login_methodPrivateKeySub,
          onTap: onSelectKey,
        ),
        if (isExternalSignerInstalled) ...[
          const SizedBox(height: 10),
          _MethodCard(
            icon: AppIcon(
              LucideIcons.shield,
              size: 22,
              color: theme.primaryColor,
            ),
            title: t.login_methodAmber,
            desc: t.login_methodAmberSub,
            onTap: onSelectAmber,
          ),
        ],

        const SizedBox(height: 10),
        _MethodCard(
          icon: AppIcon(
            LucideIcons.share2,
            size: 22,
            color: theme.primaryColor,
          ),
          title: t.login_methodRemoteSigner,
          desc: t.login_methodRemoteSignerSub,
          onTap: onSelectBunker,
        ),
        if (!Platform.isIOS) ...[
          const SizedBox(height: 10),
          _MethodCard(
            icon: SvgPicture.asset(
              FeatureIcons.google,
              width: 22,
              height: 22,
              colorFilter: ColorFilter.mode(
                theme.primaryColor,
                BlendMode.srcIn,
              ),
            ),
            title: t.loginWithGoogle,
            desc: t.pomLoginDesc,
            onTap: onSelectGoogle,
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: Divider(color: theme.dividerColor)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                t.signup_orSignUp,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ),
            Expanded(child: Divider(color: theme.dividerColor)),
          ],
        ),
        const SizedBox(height: 10),
        _MethodCard(
          icon: AppIcon(
            LucideIcons.userPlus,
            size: 18,
            color: theme.primaryColor,
          ),
          title: t.signup_method,
          desc: t.signup_methodSub,
          onTap: onSelectSignup,
          compact: true,
        ),
      ],
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({
    required this.icon,
    required this.title,
    required this.onTap,
    this.desc,
    this.compact = false,
  });

  final Widget icon;
  final String title;
  final String? desc;
  final VoidCallback onTap;
  // Slimmer padding and type — same card, less weight.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: compact ? 10 : 12,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: theme.dividerColor),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            icon,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style:
                        (compact
                                ? theme.textTheme.labelMedium
                                : theme.textTheme.labelLarge)
                            ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (desc != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      desc!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.highlightColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            AppIcon(
              LucideIcons.chevronRight,
              size: 16,
              color: theme.highlightColor.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}
