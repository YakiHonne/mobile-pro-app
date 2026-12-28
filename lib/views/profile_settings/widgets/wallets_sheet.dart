import '../../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/identity_models.dart';
import '../../../models/wallet_model.dart';
import '../../../repositories/http_functions_repository.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../settings/widgets/keys_section.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/dotted_container.dart';
import '../../widgets/identity_field.dart';
import '../../widgets/modal_sheet_container.dart';

/// Opens the wallets sheet: pick the lightning address of a wallet claimed on
/// the account, or create another one. Like the Yaki NIP-05 sheet it only fills
/// [onSelected] — publishing stays with the update button.
///
/// The list comes from the **account** (`YakiProUser.wallets`), not from secure
/// storage: what belongs on the profile is a name the account owns, and that
/// list is the same on every device. Stored NWC credentials are a device-local
/// concern and live in the settings wallet manager.
///
/// [onSelected] is null when the caller holds no lightning field — the settings
/// manager, which opens the sheet only to create a wallet. The sheet then reads
/// as "Add wallet" and picking a row does nothing but close.
Future<void> showWalletsSheet({
  required BuildContext context,
  ValueChanged<String>? onSelected,
  String? currentValue,
}) => showAdaptiveModal<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: kTransparent,
  builder: (_) =>
      _WalletsSheet(onSelected: onSelected, currentValue: currentValue ?? ''),
);

/// Writes the connection strings to a text file and hands it to the OS share
/// sheet. Returns whether the share went through — a cancelled sheet is `false`,
/// which is what the delete gate reads.
Future<bool> exportWallets(
  List<NwcWalletModel> wallets, {
  bool all = false,
}) async {
  final outcome = await shareTextFile(
    fileName: all ? 'yaki-wallets-nwc.txt' : 'yaki-wallet-nwc.txt',
    content: [
      t.onboarding_wallet_backup_desc,
      for (final w in wallets) '-----\n${w.lud16}\n${w.connectionString}',
    ].join('\n'),
  );

  if (outcome == TextFileShareOutcome.failed) {
    BotToastUtils.showError(t.onboarding_wallet_backup_failed);
  }
  return outcome == TextFileShareOutcome.selected;
}

class _WalletsSheet extends HookWidget {
  const _WalletsSheet({required this.onSelected, required this.currentValue});

  final ValueChanged<String>? onSelected;

  /// The caller's unsaved lightning field — what the check mark is measured
  /// against, since it is the address the profile is about to carry.
  final String currentValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final names = useState(
      yakiProAuthCubit.state.user?.wallets ?? const <String>[],
    );
    final adding = useState(false);
    final creating = useState(false);
    final error = useState('');

    /// NWC of a wallet created in this sheet. Nothing reads a stored credential
    /// back here — this is the one moment it can be backed up.
    final createdNwc = useState('');
    final revealed = useState(false);

    final nameCtrl = useTextEditingController();

    // The create button's enabled state reads the field, so the sheet has to
    // rebuild as it is typed into.
    useValueListenable(nameCtrl);

    Future<void> create() async {
      final name = nameCtrl.text.trim();
      if (name.isEmpty || creating.value) return;

      creating.value = true;
      error.value = '';

      final wallet = await HttpFunctionsRepository.createLightningWallet(name);

      if (wallet.nwc == null) {
        // Only a refusal means the name is unusable, so the field stays open
        // for another one. An unreadable 2xx may well have created the wallet —
        // retrying the same name would be a dead end.
        error.value = wallet.rejected
            ? (wallet.reason ?? t.onboarding_wallet_taken)
            : t.onboarding_wallet_unreadable;
        creating.value = false;
        return;
      }

      // The credential still goes to secure storage: the settings manager is
      // where it is exported from later.
      try {
        await saveCreatedWallet(
          nwc: wallet.nwc!,
          fallbackLud16: wallet.lightningAddress!,
        );
      } catch (_) {
        // The backup card below is now the only copy of this credential.
        error.value = t.walletNotSaved;
      }

      final user = yakiProAuthCubit.state.user;
      if (user != null && !user.wallets.contains(name)) {
        yakiProAuthCubit.updateUser(
          user.copyWith(wallets: [...user.wallets, name]),
        );
      }

      if (!names.value.contains(name)) {
        names.value = [...names.value, name];
      }

      creating.value = false;
      adding.value = false;
      nameCtrl.clear();
      createdNwc.value = wallet.nwc!;
      revealed.value = false;

      onSelected?.call('$name@$kWalletDomain');
    }

    final canCreate = !creating.value && nameCtrl.text.trim().isNotEmpty;

    return ReadableColumn(
      alignment: Alignment.bottomCenter,
      child: ModalSheetContainer(
        // The name field sits low in the sheet, so the keyboard would cover it
        // and the create button without this.
        padding: EdgeInsets.fromLTRB(
          kDefaultPadding,
          kDefaultPadding / 1.5,
          kDefaultPadding,
          kDefaultPadding / 1.5 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(child: ModalBottomSheetHandle()),
              Text(
                onSelected == null ? context.t.addWallet : context.t.linkWallet,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: kDefaultPadding / 2),
              if (names.value.isEmpty && !adding.value)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: kDefaultPadding / 2,
                  ),
                  child: Text(
                    context.t.noWalletsLinked,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                )
              else
                ...names.value.map((name) {
                  final address = '$name@$kWalletDomain';

                  return _AddressRow(
                    address: address,
                    selected: address == currentValue,
                    onTap: () {
                      onSelected?.call(address);
                      Navigator.pop(context);
                    },
                  );
                }),
              if (createdNwc.value.isNotEmpty)
                _BackupCard(
                  nwc: createdNwc.value,
                  revealed: revealed.value,
                  onToggleReveal: () => revealed.value = !revealed.value,
                ),
              const SizedBox(height: kDefaultPadding / 2),
              if (adding.value) ...[
                IdentityField(
                  label: context.t.onboarding_lightning_address,
                  controller: nameCtrl,
                  suffix: '@$kWalletDomain',
                  hint: context.t.onboarding_name_hint,
                ),
                const SizedBox(height: kDefaultPadding / 2),
                Row(
                  children: [
                    Expanded(
                      // Faded rather than theme-disabled: the filled button
                      // paints its background regardless of the disabled state
                      // and would still read as live.
                      child: AbsorbPointer(
                        absorbing: !canCreate,
                        child: AnimatedOpacity(
                          opacity: canCreate ? 1 : 0.4,
                          duration: const Duration(milliseconds: 150),
                          child: TextButton(
                            onPressed: create,
                            child: creating.value
                                ? const SpinKitCircle(color: kWhite, size: 16)
                                : Text(context.t.createWallet),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: kDefaultPadding / 2),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: creating.value
                            ? null
                            : () {
                                adding.value = false;
                                error.value = '';
                              },
                        child: Text(context.t.cancel),
                      ),
                    ),
                  ],
                ),
              ] else
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => adding.value = true,
                    child: Text(context.t.addWallet),
                  ),
                ),
              if (error.value.isNotEmpty) ...[
                const SizedBox(height: kDefaultPadding / 4),
                Text(
                  error.value,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.red,
                  ),
                ),
              ],
              const SizedBox(height: kDefaultPadding / 2),
            ],
          ),
        ),
      ),
    );
  }
}

/// One address the account owns. Tapping it fills the caller's field.
class _AddressRow extends StatelessWidget {
  const _AddressRow({
    required this.address,
    required this.selected,
    required this.onTap,
  });

  final String address;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SvgPicture.asset(FeatureIcons.nwc, width: 20, height: 20),
      title: Text(
        address,
        style: theme.textTheme.bodyMedium,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: selected
          ? const AppIcon(LucideIcons.check, size: 16, color: kGreen)
          : null,
      onTap: onTap,
    );
  }
}

/// The connection string of a wallet just created here — masked, with reveal,
/// copy and download. It is shown once and never read back out of storage:
/// backing it up later is the settings wallet manager's job.
class _BackupCard extends StatelessWidget {
  const _BackupCard({
    required this.nwc,
    required this.revealed,
    required this.onToggleReveal,
  });

  final String nwc;
  final bool revealed;
  final VoidCallback onToggleReveal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(top: kDefaultPadding / 2),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KeyRow(
            label: context.t.onboarding_wallet_backup,
            value: nwc,
            revealed: revealed,
            onToggle: onToggleReveal,
            onCopy: () {
              Clipboard.setData(ClipboardData(text: nwc));
              BotToastUtils.showSuccess(context.t.nwcCopied);
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kDefaultPadding,
              0,
              kDefaultPadding,
              kDefaultPadding / 2,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t.onboarding_wallet_backup_desc,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
                const SizedBox(height: kDefaultPadding / 2),
                GestureDetector(
                  onTap: () => exportWallets([
                    NwcWalletModel(
                      id: '',
                      lud16: lud16FromNwc(nwc),
                      connectionString: nwc,
                    ),
                  ]),
                  behavior: HitTestBehavior.translucent,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: kDefaultPadding / 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(
                          LucideIcons.download,
                          size: 15,
                          color: theme.primaryColorDark,
                        ),
                        const SizedBox(width: kDefaultPadding / 4),
                        Text(
                          context.t.media_download,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.primaryColorDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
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
