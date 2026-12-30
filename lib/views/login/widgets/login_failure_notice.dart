import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../../logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import '../../../utils/utils.dart';

String loginFailureMessage(Translations t, LoginFailure failure) =>
    switch (failure) {
      LoginFailure.noAnswer => t.login_failed_no_answer,
      LoginFailure.refused => t.login_failed_refused,
      LoginFailure.signer => t.login_failed_signer,
      LoginFailure.sessionEnded => t.login_session_ended,
    };

/// Why the account on this device is not signed in, with a way to try again.
class LoginFailureNotice extends StatefulWidget {
  const LoginFailureNotice({super.key});

  @override
  State<LoginFailureNotice> createState() => _LoginFailureNoticeState();
}

class _LoginFailureNoticeState extends State<LoginFailureNotice> {
  /// Keeps the message in place during a retry, when the state has none.
  LoginFailure? _retrying;

  Future<void> _retry(LoginFailure failure) async {
    setState(() => _retrying = failure);
    await yakiProAuthCubit.loginToBackend();
    if (mounted) setState(() => _retrying = null);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<YakiProAuthCubit, YakiProAuthState>(
      bloc: yakiProAuthCubit,
      buildWhen: (prev, curr) => prev.failure != curr.failure,
      builder: (context, state) {
        final failure = _retrying ?? state.failure;
        if (failure == null) return const SizedBox.shrink();
        return _notice(context, failure);
      },
    );
  }

  Widget _notice(BuildContext context, LoginFailure failure) {
    final theme = Theme.of(context);
    final t = context.t;
    final message = loginFailureMessage(t, failure);
    final isRetrying = _retrying != null;

    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 20),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: kRed.withValues(alpha: 0.1),
          border: Border.all(color: kRed.withValues(alpha: 0.45)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.primaryColorDark,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: isRetrying ? null : () => _retry(failure),
              child: isRetrying
                  ? SpinKitCircle(color: theme.primaryColorDark, size: 18)
                  : Text(
                      failure == LoginFailure.sessionEnded
                          ? t.login_sign_in_again
                          : t.storage_failure_retry,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
