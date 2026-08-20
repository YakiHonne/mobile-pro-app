import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:yaki_pro/routes/navigator.dart';

import '../../../logic/metadata_cubit/metadata_cubit.dart';
import '../../../logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import '../../../models/yakipro_user_model.dart';
import '../../../utils/utils.dart';
import '../../settings/settings_screen.dart';
import '../../subscription/subscription_screen.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/profile_picture.dart';
import '../../widgets/response_snackbar.dart';
import '../../yaki_points/yaki_points_screen.dart';

/// Standard Material drawer width — how far the body is pushed when the
/// glass drawer opens. GlassScaffold has no drawer slot, so HomeScreen parks
/// the drawer behind the body and slides the body aside to reveal it.
const kMainDrawerWidth = 304.0;

/// Drawer width for the current form factor — a touch wider on tablets where
/// the body has room to spare.
double mainDrawerWidth(BuildContext context) =>
    context.isTablet ? 360.0 : kMainDrawerWidth;

class YakiDrawer extends StatelessWidget {
  const YakiDrawer({super.key, required this.open});

  /// Toggles the drawer. HomeScreen owns it and slides the body aside in sync.
  final ValueNotifier<bool> open;

  void _close() => open.value = false;

  void _confirmLogout(BuildContext context) {
    showCupertinoDeletionDialogue(
      context: context,
      title: context.t.settings_logout_confirm_title,
      description: context.t.settings_logout_confirm_desc,
      buttonText: context.t.settings_logout,
      onDelete: () {
        Navigator.of(context).pop();
        settingsCubit.onLogoutTap(onPop: () => YNavigator.pop(context));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final pubkey = currentSigner?.getPublicKey() ?? '';

    return Container(
      width: mainDrawerWidth(context),
      padding: EdgeInsets.only(
        top: topPad + kDefaultPadding,
        bottom: bottomPad + kDefaultPadding,
        left: kDefaultPadding / 1.5,
        right: kDefaultPadding / 1.5,
      ),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(
          right: BorderSide(color: theme.dividerColor, width: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BlocBuilder<MetadataCubit, MetadataState>(
            buildWhen: (prev, curr) =>
                prev.metadataCache[pubkey] != curr.metadataCache[pubkey],
            builder: (context, metaState) {
              final meta = metaState.metadataCache[pubkey];
              final picture = meta?.picture ?? '';
              final displayName =
                  (meta?.displayName.isNotEmpty == true
                      ? meta!.displayName
                      : meta?.name) ??
                  '';
              final nip05 = meta?.nip05 ?? '';
              return BlocBuilder<YakiProAuthCubit, YakiProAuthState>(
                builder: (context, authState) => DrawerHeader(
                  picture: picture,
                  displayName: displayName,
                  nip05: nip05,
                  user: authState.user,
                ),
              );
            },
          ),
          Divider(height: 1, thickness: 0.5, color: theme.dividerColor),
          const SizedBox(height: kDefaultPadding / 4),
          DrawerItem(
            icon: FeatureIcons.reward,
            label: context.t.drawer_yaki_points,
            onTap: () {
              _close();
              final user = context.read<YakiProAuthCubit>().state.user;
              if (user != null) {
                Navigator.of(context).push(YakiPointsScreen.route(user));
              }
            },
          ),
          DrawerItem(
            icon: FeatureIcons.card,
            label: context.t.subscription,
            onTap: () {
              _close();
              Navigator.of(context).push(SubscriptionScreen.route());
            },
          ),
          DrawerItem(
            icon: FeatureIcons.settings,
            label: context.t.drawer_settings,
            onTap: () {
              _close();
              Navigator.of(context).push(SettingsScreen.route());
            },
          ),
          const Spacer(),
          Divider(height: 1, thickness: 0.5, color: theme.dividerColor),
          DrawerItem(
            icon: FeatureIcons.log,
            label: context.t.settings_logout,
            isDestructive: true,
            onTap: () {
              _confirmLogout(context);
            },
          ),
        ],
      ),
    );
  }
}

class DrawerHeader extends StatelessWidget {
  const DrawerHeader({
    super.key,
    required this.picture,
    required this.displayName,
    required this.nip05,
    required this.user,
  });

  final String picture;
  final String displayName;
  final String nip05;
  final YakiProUser? user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pubkey = currentSigner?.getPublicKey() ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding / 4,
        kDefaultPadding / 2,
        kDefaultPadding / 4,
        kDefaultPadding / 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProfilePicture2(
                size: 52,
                image: picture,
                pubkey: pubkey,
                padding: 0,
                strokeWidth: 1.5,
                strokeColor: theme.dividerColor,
                onClicked: () {},
              ),
              const SizedBox(width: kDefaultPadding / 2 + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (displayName.isNotEmpty)
                      Row(
                        spacing: kDefaultPadding / 4,
                        children: [
                          Flexible(
                            child: Text(
                              displayName,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                          _PlanBadge(user: user),
                        ],
                      ),
                    if (nip05.isNotEmpty) ...[
                      const SizedBox(height: kDefaultPadding / 4 - 3),
                      Text(
                        nip05,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.highlightColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: kDefaultPadding / 2),
        ],
      ),
    );
  }
}

class _PlanBadge extends StatelessWidget {
  const _PlanBadge({required this.user});
  final YakiProUser? user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPro = user?.isPro == true;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2 - 2,
        vertical: kDefaultPadding / 4 - 2,
      ),
      decoration: BoxDecoration(
        color: isPro ? theme.primaryColor : theme.dividerColor,
        borderRadius: BorderRadius.circular(kDefaultPadding),
      ),
      child: Text(
        isPro ? context.t.drawer_premium_badge : context.t.drawer_plan_basic,
        style: TextStyle(
          color: isPro ? Colors.white : theme.highlightColor,
          fontSize: 10,
          fontWeight: isPro ? FontWeight.w700 : FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class DrawerItem extends StatelessWidget {
  const DrawerItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isDestructive ? Colors.red : theme.primaryColorDark;

    return Theme(
      data: theme.copyWith(highlightColor: Colors.transparent),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.only(left: kDefaultPadding / 4),
        horizontalTitleGap: kDefaultPadding / 2,
        visualDensity: const VisualDensity(vertical: -1),
        splashColor: Colors.transparent,
        leading: AppIcon(icon, size: 24, color: color),
        title: Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w500,
            color: isDestructive ? Colors.red : null,
          ),
        ),
      ),
    );
  }
}
