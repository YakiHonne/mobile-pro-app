import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../../common/functions/account_backup.dart';
import '../../../logic/logify_cubit/logify_cubit.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/logout_sheet.dart';

/// Last step of the sign-up. The account is created only after it, so an
/// interrupted sign-up never leaves an account whose key was not offered.
class SaveKeyBody extends StatefulWidget {
  const SaveKeyBody({super.key});

  @override
  State<SaveKeyBody> createState() => _SaveKeyBodyState();
}

class _SaveKeyBodyState extends State<SaveKeyBody> {
  bool _isShown = false;
  bool _isSaving = false;
  bool _isFileSaved = false;
  bool _isCopied = false;

  Future<void> _save(String privateKey) async {
    setState(() => _isSaving = true);
    final isSaved = await saveAccountBackup(privateKey: privateKey);
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _isFileSaved = _isFileSaved || isSaved;
    });
  }

  void _copy(String nsec) {
    Clipboard.setData(ClipboardData(text: nsec));
    BotToastUtils.showSuccess(context.t.settings_secret_key_copied);
    setState(() => _isCopied = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = context.t;
    final cubit = context.read<LogifyCubit>();

    return BlocBuilder<LogifyCubit, LogifyState>(
      builder: (context, state) {
        final isCreating = state.isSettingAccount;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.save_key_desc,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.highlightColor,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 16),
            _keyBox(theme, Nip19.encodePrivkey(state.private)),
            const SizedBox(height: 16),
            BackupButton(
              icon: _isFileSaved
                  ? LucideIcons.circleCheck
                  : LucideIcons.download,
              label: _isFileSaved ? t.save_key_file_saved : t.save_key_file,
              isBusy: _isSaving,
              onTap: isCreating ? null : () => _save(state.private),
            ),
            const SizedBox(height: 10),
            BackupButton(
              label: t.save_key_create,
              isBusy: isCreating,
              onTap: (_isFileSaved || _isCopied) && !_isSaving
                  ? cubit.setupAccount
                  : null,
            ),
            BackupLink(
              label: t.save_key_later,
              onTap: isCreating || _isSaving ? null : cubit.setupAccount,
            ),
          ],
        );
      },
    );
  }

  Widget _keyBox(ThemeData theme, String nsec) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t.settings_secret_key,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isShown ? nsec : '•' * 18,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.highlightColor,
                    letterSpacing: _isShown ? 0 : 2,
                  ),
                ),
              ],
            ),
          ),
          _iconButton(
            theme,
            _isShown ? LucideIcons.eyeOff : LucideIcons.eye,
            () => setState(() => _isShown = !_isShown),
          ),
          _iconButton(theme, LucideIcons.copy, () => _copy(nsec)),
        ],
      ),
    );
  }

  Widget _iconButton(ThemeData theme, IconData icon, VoidCallback onTap) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 44,
          child: Center(
            child: AppIcon(icon, size: 18, color: theme.highlightColor),
          ),
        ),
      );
}
