import '../../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:pull_down_button/pull_down_button.dart';

import '../../../logic/profile_settings_cubit/profile_settings_cubit.dart';
import '../../../models/identity_models.dart';
import '../../../models/wallet_model.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../profile_settings/widgets/wallets_sheet.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/dotted_container.dart';
import '../../widgets/modal_sheet_container.dart';
import 'settings_primitives.dart';

/// Wallet manager, collapsed to a count. The list itself lives in the manage
/// sheet — settings is a summary, and a wallet row carries a spendable
/// credential that should not sit on an always-visible screen.
///
/// Not gated on the subscription the way the edit-profile link pill is: only
/// creating a wallet needs one, and a lapsed subscriber still holds credentials
/// that exist nowhere else and must be able to export them.
class WalletsSection extends HookWidget {
  const WalletsSection({super.key, required this.isSubscribed});

  final bool isSubscribed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wallets = useState(<NwcWalletModel>[]);

    final load = useCallback(() async {
      try {
        wallets.value = await loadNwcWallets();
      } catch (_) {
        BotToastUtils.showError(t.somethingWentWrong);
      }
    }, const []);

    useEffect(() {
      load();
      return null;
    }, const []);

    if (wallets.value.isEmpty && !isSubscribed) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionLabel(context.t.wallets),
        SettingsGroupCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(kDefaultPadding),
              child: Column(
                children: [
                  Row(
                    children: [
                      _CountBadge(count: wallets.value.length),
                      const SizedBox(width: kDefaultPadding / 1.5),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.t.wallets,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              wallets.value.isEmpty
                                  ? context.t.noWalletsLinked
                                  : kWalletDomain,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.highlightColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: kDefaultPadding / 1.5),
                  // Full-width row rather than pills beside the title: two
                  // labels next to a count overflow the row in a translated
                  // locale.
                  Row(
                    children: [
                      if (wallets.value.isNotEmpty)
                        Expanded(
                          child: _RowButton(
                            label: context.t.manage,
                            onPressed: () async {
                              await showManageWalletsSheet(context);
                              await load();
                            },
                          ),
                        ),
                      if (isSubscribed) ...[
                        if (wallets.value.isNotEmpty)
                          const SizedBox(width: kDefaultPadding / 2),
                        Expanded(
                          child: _RowButton(
                            label: context.t.addWallet,
                            onPressed: () async {
                              await showWalletsSheet(context: context);
                              await load();
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (wallets.value.isNotEmpty)
              SettingsRow(
                label: context.t.exportAllWallets,
                trailing: AppIcon(
                  FeatureIcons.download,
                  size: 18,
                  color: theme.highlightColor,
                ),
                onTap: () => exportWallets(wallets.value, all: true),
              ),
          ],
        ),
      ],
    );
  }
}

/// The wallet count, sized to be the first thing read in the card.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.dividerColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(kDefaultPadding / 1.5),
      ),
      child: Text(
        '$count',
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: count == 0 ? theme.highlightColor : theme.primaryColorDark,
        ),
      ),
    );
  }
}

class _RowButton extends StatelessWidget {
  const _RowButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return TextButton(
      onPressed: onPressed,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// The wallet list: one row per wallet, each with a pull-down of what can be
/// done to it.
Future<void> showManageWalletsSheet(BuildContext context) =>
    showAdaptiveModal<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: kTransparent,
      builder: (_) => const _ManageWalletsSheet(),
    );

class _ManageWalletsSheet extends HookWidget {
  const _ManageWalletsSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wallets = useState(<NwcWalletModel>[]);

    final load = useCallback(() async {
      try {
        wallets.value = await loadNwcWallets();
      } catch (_) {
        BotToastUtils.showError(t.somethingWentWrong);
      }
    }, const []);

    useEffect(() {
      load();
      return null;
    }, const []);

    return ReadableColumn(
      alignment: Alignment.bottomCenter,
      child: ModalSheetContainer(
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding,
          vertical: kDefaultPadding / 1.5,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(child: ModalBottomSheetHandle()),
              Text(
                context.t.wallets,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: kDefaultPadding / 2),
              if (wallets.value.isEmpty)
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
                ...wallets.value.map(
                  (w) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: SvgPicture.asset(
                      FeatureIcons.nwc,
                      width: 20,
                      height: 20,
                    ),
                    title: Text(
                      w.lud16,
                      style: theme.textTheme.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: _WalletMenu(wallet: w, onChanged: load),
                  ),
                ),
              const SizedBox(height: kDefaultPadding / 2),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletMenu extends StatelessWidget {
  const _WalletMenu({required this.wallet, required this.onChanged});

  final NwcWalletModel wallet;

  /// Called after anything that changes the stored list.
  final Future<void> Function() onChanged;

  /// Publishes the address through a standalone cubit — `_currentMetadata()`
  /// reads the metadata cache rather than cubit state, so an uninitialised
  /// instance still publishes a complete kind-0.
  Future<void> _link() async {
    final cubit = ProfileSettingsCubit();
    final published = await cubit.linkLud16ToProfile(wallet.lud16);
    await cubit.close();

    published
        ? BotToastUtils.showSuccess(t.walletLinked)
        : BotToastUtils.showError(t.onboarding_claim_failed);
  }

  Future<void> _delete(BuildContext context) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteWalletDialog(wallet: wallet),
    );

    if (deleted ?? false) await onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PullDownButton(
      routeTheme: PullDownMenuRouteTheme(backgroundColor: theme.cardColor),
      itemBuilder: (context) => [
        PullDownMenuItem(
          title: context.t.copyLightningAddress,
          onTap: () {
            Clipboard.setData(ClipboardData(text: wallet.lud16));
            BotToastUtils.showSuccess(context.t.textSuccesfulyCopied);
          },
          iconWidget: _menuIcon(context, FeatureIcons.copy),
        ),
        PullDownMenuItem(
          title: context.t.copyNwc,
          onTap: () {
            Clipboard.setData(ClipboardData(text: wallet.connectionString));
            BotToastUtils.showSuccess(context.t.nwcCopied);
          },
          iconWidget: _menuIcon(context, FeatureIcons.copy),
        ),
        PullDownMenuItem(
          title: context.t.linkWallet,
          onTap: _link,
          iconWidget: _menuIcon(context, FeatureIcons.videoLink),
        ),
        PullDownMenuItem(
          title: context.t.media_download,
          onTap: () => exportWallets([wallet]),
          iconWidget: _menuIcon(context, FeatureIcons.download),
        ),
        PullDownMenuItem(
          title: context.t.deleteWallet,
          isDestructive: true,
          onTap: () => _delete(context),
          iconWidget: _menuIcon(context, FeatureIcons.trash, danger: true),
        ),
      ],
      buttonBuilder: (context, showMenu) => GestureDetector(
        onTap: showMenu,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kDefaultPadding / 4,
            vertical: kDefaultPadding / 4,
          ),
          child: AppIcon(
            FeatureIcons.more,
            size: 16,
            color: theme.highlightColor,
          ),
        ),
      ),
    );
  }

  Widget _menuIcon(BuildContext context, IconData icon, {bool danger = false}) {
    return AppIcon(
      icon,
      size: 16,
      color: danger ? Colors.red : Theme.of(context).primaryColorDark,
    );
  }
}

/// Delete is gated on an export the OS confirmed: the connection string exists
/// only on this device and cannot be reissued, so the file has to be written
/// before the button unlocks. A cancelled share sheet leaves it locked.
class _DeleteWalletDialog extends HookWidget {
  const _DeleteWalletDialog({required this.wallet});

  final NwcWalletModel wallet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exported = useState(false);

    return AlertDialog(
      backgroundColor: theme.scaffoldBackgroundColor,
      title: Text(context.t.deleteWallet),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t.deleteWalletConfirmation,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: kDefaultPadding / 2),
          Text(
            context.t.deleteWalletLocalOnly,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
          ),
          const SizedBox(height: kDefaultPadding / 2),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async =>
                  exported.value = await exportWallets([wallet]),
              icon: AppIcon(
                exported.value ? FeatureIcons.verified : FeatureIcons.download,
                size: 15,
                color: exported.value ? kGreen : theme.primaryColorDark,
              ),
              label: Text(context.t.media_download),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          style: TextButton.styleFrom(backgroundColor: kTransparent),
          child: Text(context.t.cancel),
        ),
        TextButton(
          onPressed: exported.value
              ? () async {
                  try {
                    await localDatabaseRepository.deleteNwcWallet(
                      currentSigner?.getPublicKey() ?? '',
                      wallet,
                    );
                  } catch (_) {
                    BotToastUtils.showError(t.somethingWentWrong);
                    return;
                  }
                  if (context.mounted) Navigator.pop(context, true);
                  BotToastUtils.showSuccess(t.walletDeleted);
                }
              : null,
          style: TextButton.styleFrom(backgroundColor: kTransparent),
          child: Text(
            context.t.delete,
            style: TextStyle(
              color: exported.value ? Colors.red : theme.highlightColor,
            ),
          ),
        ),
      ],
    );
  }
}
