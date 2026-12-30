import 'package:flutter/material.dart';

import '../../../utils/utils.dart';
import '../../../utils/desktop_platform.dart';
import 'login_brand_column.dart';
import 'login_card.dart';

class LoginWideLayout extends StatelessWidget {
  const LoginWideLayout({
    super.key,
    this.notice,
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
  });

  final Widget? notice;
  final LoginStep step;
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

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: isDesktopPlatform
              ? const SingleChildScrollView(child: LoginBrandColumn())
              : const LoginBrandColumn(),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 60),
              child: LoginCard(
                notice: notice,
                step: step,
                loading: loading,
                obscureKey: obscureKey,
                keyController: keyController,
                bunkerController: bunkerController,
                onStepChanged: onStepChanged,
                onToggleObscure: onToggleObscure,
                onChanged: onChanged,
                onLoginWithKey: onLoginWithKey,
                onLoginWithAmber: onLoginWithAmber,
                onLoginWithBunker: onLoginWithBunker,
                onLoginWithGoogle: onLoginWithGoogle,
                onLoginSuccess: onLoginSuccess,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class LoginNarrowLayout extends StatelessWidget {
  const LoginNarrowLayout({
    super.key,
    this.notice,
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
  });

  final Widget? notice;
  final LoginStep step;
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

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: Column(
        children: [
          const LoginMiniHero(),
          const SizedBox(height: 32),
          LoginCard(
            notice: notice,
            step: step,
            loading: loading,
            obscureKey: obscureKey,
            keyController: keyController,
            bunkerController: bunkerController,
            onStepChanged: onStepChanged,
            onToggleObscure: onToggleObscure,
            onChanged: onChanged,
            onLoginWithKey: onLoginWithKey,
            onLoginWithAmber: onLoginWithAmber,
            onLoginWithBunker: onLoginWithBunker,
            onLoginWithGoogle: onLoginWithGoogle,
            onLoginSuccess: onLoginSuccess,
          ),
          const SizedBox(height: 24),
          Text(
            context.t.login_keyStored,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).highlightColor,
            ),
          ),
        ],
      ),
    );
  }
}
