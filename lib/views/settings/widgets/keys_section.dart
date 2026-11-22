import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../../logic/settings_cubit/settings_cubit.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import 'google_manage_sheet.dart';
import 'settings_primitives.dart';

class KeysSection extends StatefulWidget {
  const KeysSection({
    super.key,
    required this.settingsState,
    required this.pubkey,
    this.onSecretNoteHold,
  });
  final SettingsState settingsState;
  final String pubkey;

  /// Fired by a long press on the secret-key warning — the hidden toggle for
  /// the wallet manager.
  final VoidCallback? onSecretNoteHold;

  @override
  State<KeysSection> createState() => _KeysSectionState();
}

class _KeysSectionState extends State<KeysSection> {
  bool _showNsec = false;

  String? _getNsec() {
    if (widget.settingsState.isExternalKey) return null;
    final key = widget.settingsState.key;
    if (key == null) return null;
    try {
      return Nip19.encodePrivkey(key);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final npub = widget.pubkey.isNotEmpty
        ? Nip19.encodePubkey(widget.pubkey)
        : '';
    final nsec = _getNsec();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionLabel(context.t.settings_section_keys),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kDefaultPadding,
            0,
            kDefaultPadding,
            kDefaultPadding / 2 + 2,
          ),
          // Holding the warning is what reveals the wallet manager. Deliberately
          // undiscoverable: the wallets card is hidden by default, and this is
          // the one place a user is already being told to be careful with
          // credentials.
          child: GestureDetector(
            onLongPress: () {
              HapticFeedback.mediumImpact();
              widget.onSecretNoteHold?.call();
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding / 2 + 4,
                vertical: kDefaultPadding / 2,
              ),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(kDefaultPadding / 2),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppIcon(
                    LucideIcons.triangleAlert,
                    size: 15,
                    color: Colors.red,
                  ),
                  const SizedBox(width: kDefaultPadding / 2 - 2),
                  Expanded(
                    child: Text(
                      context.t.settings_secret_key_warning,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.red,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kSettingsGroupRadius),
            border: Border.all(color: theme.dividerColor, width: 0.5),
          ),
          child: KeyRow(
            label: context.t.settings_public_key,
            value: npub,
            revealed: true,
            onCopy: npub.isNotEmpty
                ? () {
                    Clipboard.setData(ClipboardData(text: npub));
                    BotToastUtils.showSuccess(
                      context.t.settings_public_key_copied,
                    );
                  }
                : null,
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kSettingsGroupRadius),
            border: Border.all(color: theme.dividerColor, width: 0.5),
          ),
          child: Column(
            children: [
              if (widget.settingsState.isExternalKey)
                SettingsRow(
                  label: context.t.settings_secret_key,
                  sublabel: context.t.settings_using_external_signer,
                  trailing: AppIcon(
                    LucideIcons.shield,
                    size: 16,
                    color: theme.highlightColor,
                  ),
                )
              else
                KeyRow(
                  label: context.t.settings_secret_key,
                  value: nsec,
                  revealed: _showNsec,
                  onToggle: nsec != null
                      ? () => setState(() => _showNsec = !_showNsec)
                      : null,
                  onCopy: (_showNsec && nsec != null)
                      ? () {
                          Clipboard.setData(ClipboardData(text: nsec));
                          BotToastUtils.showSuccess(
                            context.t.settings_secret_key_copied,
                          );
                        }
                      : null,
                ),

              if (widget.settingsState.externalKeyType ==
                  ExternalKeyType.Google)
                GestureDetector(
                  onTap: () => showGoogleRecoverSheet(context),
                  child: SettingsRow(
                    label: context.t.recoverWithGoogle,
                    trailing: AppIcon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: theme.highlightColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (widget.settingsState.externalKeyType == ExternalKeyType.Google) ...[
          const SizedBox(height: kDefaultPadding / 2),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(kSettingsGroupRadius),
              border: Border.all(color: theme.dividerColor, width: 0.5),
            ),
            child: SettingsRow(
              label: context.t.googleManageUnlink,
              sublabel: context.t.googleManageUnlinkDesc,
              trailing: AppIcon(
                LucideIcons.chevronRight,
                size: 18,
                color: theme.highlightColor,
              ),
              onTap: () => showGoogleUnlinkSheet(
                context,
                // Google sign-in is a remote signer; once the account is
                // unlinked only the recovered secret key can sign back in.
                onDisconnect: () => settingsCubit.onLogoutTap(
                  onPop: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class KeyRow extends StatelessWidget {
  const KeyRow({
    super.key,
    required this.label,
    this.badge,
    this.badgeColor,
    required this.value,
    required this.revealed,
    this.onToggle,
    this.onCopy,
  });

  final String label;
  final String? badge;
  final Color? badgeColor;
  final String? value;
  final bool revealed;
  final VoidCallback? onToggle;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final len = value?.length ?? 0;
    final display = revealed && len > 0
        ? '${value!.substring(0, len.clamp(0, 10))}…${value!.substring((len - 6).clamp(0, len))}'
        : '•' * 18;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding,
        vertical: kDefaultPadding / 2 + 4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (badge != null && badgeColor != null) ...[
                const SizedBox(width: kDefaultPadding / 2 - 2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding / 4 + 3,
                    vertical: kDefaultPadding / 4 - 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor!.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(kDefaultPadding),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      fontSize: 10,
                      color: badgeColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              if (onToggle != null)
                SettingsIconBtn(
                  icon: revealed ? LucideIcons.eyeOff : LucideIcons.eye,
                  onTap: onToggle!,
                ),
              if (onCopy != null) ...[
                const SizedBox(width: kDefaultPadding / 4),
                SettingsIconBtn(icon: LucideIcons.copy, onTap: onCopy!),
              ],
            ],
          ),
          const SizedBox(height: kDefaultPadding / 4),
          Text(
            display,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
              fontFamily: 'monospace',
              letterSpacing: revealed ? 0.5 : 2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
