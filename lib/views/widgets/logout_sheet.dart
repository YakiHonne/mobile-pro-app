import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../common/functions/account_backup.dart';
import '../../models/wallet_model.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import 'adaptive_modal.dart';
import 'app_icon.dart';
import 'modal_sheet_container.dart';

/// Asks before the account leaves this device, and lets the user save its key
/// first when the key is here. [onConfirm] runs after the sheet is closed.
Future<void> showLogoutSheet(
  BuildContext context, {
  required VoidCallback onConfirm,
  bool isChangingUser = false,
}) async {
  final isConfirmed = await showAdaptiveModal<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: kTransparent,
    dialogWidth: 480,
    builder: (_) => LogoutSheet(isChangingUser: isChangingUser),
  );
  if (isConfirmed == true) onConfirm();
}

class LogoutSheet extends StatefulWidget {
  const LogoutSheet({super.key, this.isChangingUser = false});

  final bool isChangingUser;

  @override
  State<LogoutSheet> createState() => _LogoutSheetState();
}

class _LogoutSheetState extends State<LogoutSheet> {
  final String? _privateKey = settingsCubit.isExternalSignerKey
      ? null
      : settingsCubit.key;
  List<NwcWalletModel> _wallets = const [];
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSaved = false;

  /// The user said the key is already kept somewhere else.
  bool _isKept = false;

  @override
  void initState() {
    super.initState();
    _loadWallets();
  }

  Future<void> _loadWallets() async {
    var wallets = const <NwcWalletModel>[];
    try {
      if (_privateKey != null) wallets = await loadNwcWallets();
    } catch (e) {
      // They stay on this device after a logout, so the key can go without.
      lg.i('LogoutSheet: ${e.runtimeType}');
    }
    if (mounted) {
      setState(() {
        _wallets = wallets;
        _isLoading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    final isSaved = await saveAccountBackup(
      privateKey: _privateKey!,
      wallets: _wallets,
    );
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _isSaved = _isSaved || isSaved;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ModalSheetContainer(
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isDesktopPlatform)
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.dividerColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              ...(_privateKey == null ? _signerBody() : _keyBody()),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _heading(String title, String description) {
    final theme = Theme.of(context);
    return [
      Text(
        title,
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        description,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.highlightColor,
          height: 1.6,
        ),
      ),
    ];
  }

  String get _endLabel => widget.isChangingUser
      ? context.t.pricing_change_user
      : context.t.settings_logout;

  void _confirm() => Navigator.of(context).pop(true);

  void _cancel() => Navigator.of(context).pop(false);

  List<Widget> _signerBody() {
    final t = context.t;
    return [
      ..._heading(
        t.settings_logout_confirm_title,
        settingsCubit.isExternalGoogle
            ? t.logout_google_desc
            : settingsCubit.isExternalSignerAmber
            ? t.logout_amber_desc
            : t.logout_signer_desc,
      ),
      const SizedBox(height: 20),
      BackupButton(label: _endLabel, color: kRed, onTap: _confirm),
      BackupLink(label: t.cancel, onTap: _cancel),
    ];
  }

  List<Widget> _keyBody() {
    final t = context.t;
    final canEnd = _isSaved || _isKept;

    return [
      ..._heading(t.logout_save_title, t.logout_save_desc),
      const SizedBox(height: 10),
      _item(LucideIcons.keyRound, t.logout_save_key, t.logout_save_key_desc),
      if (_wallets.isNotEmpty)
        _item(
          LucideIcons.wallet,
          _wallets.length == 1
              ? t.logout_save_wallet
              : t.logout_save_wallets(count: _wallets.length),
          t.logout_save_wallets_desc,
        ),
      const SizedBox(height: 10),
      BackupButton(
        icon: _isSaved ? LucideIcons.circleCheck : LucideIcons.download,
        label: _isSaved
            ? t.logout_save_file_saved
            : '1.  ${t.logout_save_file}',
        isBusy: _isSaving,
        onTap: _isLoading ? null : _save,
      ),
      const SizedBox(height: 10),
      BackupButton(
        label: _isKept && !_isSaved
            ? _endLabel
            : '2.  ${widget.isChangingUser ? t.logout_save_change : t.logout_save_confirm}',
        color: kRed,
        onTap: canEnd && !_isSaving ? _confirm : null,
      ),
      BackupLink(
        label: canEnd ? t.cancel : t.logout_save_have_key,
        onTap: canEnd ? _cancel : () => setState(() => _isKept = true),
      ),
    ];
  }

  Widget _item(IconData icon, String title, String description) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          AppIcon(icon, size: 18, color: theme.primaryColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  description,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The wide button of the save-your-key screens. Null [onTap] fades it: the
/// theme paints its fill whether the button is enabled or not.
class BackupButton extends StatelessWidget {
  const BackupButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
    this.isBusy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = color ?? theme.primaryColorDark;

    return Opacity(
      opacity: onTap == null && !isBusy ? 0.4 : 1,
      child: TextButton(
        onPressed: isBusy ? null : onTap,
        style: const ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size.fromHeight(48)),
        ),
        child: isBusy
            ? SpinKitCircle(color: foreground, size: 18)
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    AppIcon(icon!, size: 17, color: foreground),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class BackupLink extends StatelessWidget {
  const BackupLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.highlightColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
