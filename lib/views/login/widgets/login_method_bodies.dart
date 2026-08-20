import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../logic/logify_cubit/logify_cubit.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class LoginKeyBody extends StatelessWidget {
  const LoginKeyBody({
    super.key,
    required this.controller,
    required this.obscure,
    required this.loading,
    required this.onToggleObscure,
    required this.onChanged,
    required this.onLogin,
  });

  final TextEditingController controller;
  final bool obscure, loading;
  final VoidCallback onToggleObscure, onChanged, onLogin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasInput = controller.text.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.t.login_keyDesc,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.highlightColor,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: controller,
          obscureText: obscure,
          onSubmitted: (_) => onLogin(),
          onChanged: (_) => onChanged(),
          decoration: InputDecoration(
            hintText: context.t.login_keyHint,
            suffixIcon: GestureDetector(
              onTap: onToggleObscure,
              child: AppIcon(
                obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                size: 18,
                color: theme.highlightColor,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        LoginPrimaryButton(
          label: hasInput
              ? context.t.login_connectWithKey
              : context.t.login_pasteKey,
          loading: loading,
          onTap: onLogin,
        ),
      ],
    );
  }
}

class LoginBunkerBody extends HookWidget {
  const LoginBunkerBody({
    super.key,
    required this.controller,
    required this.loading,
    required this.onConnect,
    required this.onQrSuccess,
  });

  final TextEditingController controller;
  final bool loading;
  final VoidCallback onConnect;
  final VoidCallback onQrSuccess;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<LogifyCubit>();

    final connectionUrlFuture = useMemoized(
      () => cubit.initRemoteSignerFromNostrConnect(
        context: context,
        onSuccess: onQrSuccess,
      ),
    );
    final connectionUrlSnapshot = useFuture(connectionUrlFuture);
    final connectionUrl = connectionUrlSnapshot.data ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.t.login_scanQr,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.highlightColor,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 14),
        if (connectionUrl.isNotEmpty) ...[
          Center(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.dividerColor),
              ),
              child: QrImageView(
                data: connectionUrl,
                size: 160,
                dataModuleStyle: const QrDataModuleStyle(
                  color: Colors.black,
                  dataModuleShape: QrDataModuleShape.circle,
                ),
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.circle,
                  color: Colors.black,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: connectionUrl));
              BotToastUtils.showSuccess(context.t.login_qrUrlCopied);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                border: Border.all(color: theme.dividerColor),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      connectionUrl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.highlightColor,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppIcon(
                    LucideIcons.copy,
                    size: 14,
                    color: theme.highlightColor,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Divider(color: theme.dividerColor)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  context.t.login_or,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
              ),
              Expanded(child: Divider(color: theme.dividerColor)),
            ],
          ),
          const SizedBox(height: 14),
        ] else
          Center(child: SpinKitCircle(color: theme.primaryColor, size: 24)),
        const SizedBox(height: 14),
        TextField(
          controller: controller,
          onSubmitted: (_) => onConnect(),
          decoration: InputDecoration(hintText: context.t.login_bunkerHint),
        ),
        const SizedBox(height: 12),
        LoginPrimaryButton(
          label: context.t.login_connectViaBunker,
          loading: loading,
          enabled: controller.text.isNotEmpty,
          onTap: onConnect,
        ),
      ],
    );
  }
}

// Pill-shaped, gradient-fill glass button — styling comes from the app-wide
// `textButtonTheme` (see AppPreferredThemes.toFluid), not set locally here.
class LoginPrimaryButton extends StatelessWidget {
  const LoginPrimaryButton({
    super.key,
    required this.label,
    required this.loading,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final bool loading, enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground =
        theme.textTheme.bodyLarge?.color ?? theme.primaryColorDark;

    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: (enabled && !loading) ? onTap : null,
        child: loading
            ? SpinKitCircle(color: foreground, size: 18)
            : Text(label),
      ),
    );
  }
}
