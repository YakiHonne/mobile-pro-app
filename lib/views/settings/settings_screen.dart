// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../logic/metadata_cubit/metadata_cubit.dart';
import '../../logic/settings_cubit/settings_cubit.dart';
import '../../logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/theme/custom/buttons_theme.dart';
import '../../utils/utils.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import '../widgets/response_snackbar.dart';
import 'widgets/keys_section.dart';
import 'widgets/media_servers_section.dart';
import 'widgets/preferences_section.dart';
import 'widgets/settings_app_bar.dart';
import 'widgets/settings_header.dart';
import 'widgets/settings_primitives.dart';
import 'widgets/wallets_section.dart';
import 'whats_new_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  static Route<void> route() {
    return MaterialPageRoute(
      builder: (context) => YakiGlassScaffold(
        appBar: const SettingsAppBar(),
        body: const SettingsScreen(),
      ),
    );
  }

  @override
  State<SettingsScreen> createState() => SettingsScreenState();
}

class SettingsScreenState extends State<SettingsScreen> {
  /// The wallet manager is hidden until a long press on the secret-key warning
  /// reveals it, and it hides again on the next press. Not persisted: a wallet
  /// row exposes a spendable credential, so every visit starts closed.
  bool _showWallets = false;

  void _confirmDeleteAccount(BuildContext context) {
    showAccountDeletionDialogue(
      context: context,
      onDelete: () {
        settingsCubit.deleteUserAccount(
          onSuccess: () {
            Navigator.of(context).pop();
            BotToastUtils.showSuccess(context.t.deleteAccountMessage);
            settingsCubit.onLogoutTap(onPop: () => Navigator.of(context).pop());
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      bloc: settingsCubit,
      builder: (context, settingsState) {
        return BlocBuilder<YakiProAuthCubit, YakiProAuthState>(
          bloc: yakiProAuthCubit,
          builder: (context, authState) {
            return BlocBuilder<MetadataCubit, MetadataState>(
              bloc: metadataCubit,
              builder: (context, metaState) {
                final pubkey = currentSigner?.getPublicKey() ?? '';
                final meta = metaState.metadataCache[pubkey];

                return ReadableColumn(
                  maxWidth: 900,
                  child: CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: yakiGlassScaffoldTopInset(context),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: SettingsHeader(pubkey: pubkey, meta: meta),
                      ),
                      SliverToBoxAdapter(
                        child: KeysSection(
                          settingsState: settingsState,
                          pubkey: pubkey,
                          onSecretNoteHold: () =>
                              setState(() => _showWallets = !_showWallets),
                        ),
                      ),
                      if (_showWallets)
                        SliverToBoxAdapter(
                          child: WalletsSection(
                            isSubscribed:
                                authState.user?.isActivePaidSub ?? false,
                          ),
                        ),
                      const SliverToBoxAdapter(child: PreferencesSection()),
                      const SliverToBoxAdapter(child: MediaServersSection()),
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SettingsSectionLabel(
                              context.t.settings_section_about,
                            ),
                            SettingsGroupCard(
                              children: [
                                SettingsRow(
                                  label: context.t.whatsNew,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).push(WhatsNewScreen.route()),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SettingsSectionLabel(context.t.legal),
                            SettingsGroupCard(
                              children: [
                                SettingsRow(
                                  label: context.t.termsOfUse,
                                  onTap: () => openWebPage(
                                    url: termsUrl,
                                    openInternal: false,
                                  ),
                                ),
                                SettingsRow(
                                  label: context.t.privacyPolicy,
                                  onTap: () => openWebPage(
                                    url: privacyUrl,
                                    openInternal: false,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (isDesktopPlatform)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              kDefaultPadding,
                              kDefaultPadding,
                              kDefaultPadding,
                              0,
                            ),
                            child: OutlinedButton(
                              onPressed: () => showCupertinoDeletionDialogue(
                                context: context,
                                title: context.t.settings_logout_confirm_title,
                                description:
                                    context.t.settings_logout_confirm_desc,
                                buttonText: context.t.settings_logout,
                                onDelete: () => settingsCubit.onLogoutTap(
                                  routerBack: false,
                                  onPop: () {},
                                ),
                              ),
                              child: Text(context.t.settings_logout),
                            ),
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            kDefaultPadding,
                            kDefaultPadding,
                            kDefaultPadding,
                            0,
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            child: TextButton(
                              onPressed: () => _confirmDeleteAccount(context),
                              style: TbuttonsTheme.solidTextButtonStyle(
                                Colors.red,
                                padding: EdgeInsets.symmetric(
                                  vertical: kDefaultPadding / 2 + 2,
                                ),
                              ),
                              child: Text(
                                context.t.deleteAccount.capitalizeFirst(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 100)),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
