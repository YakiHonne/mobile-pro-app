import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../logic/profile_settings_cubit/profile_settings_cubit.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import '../pricing/premium_gate.dart';
import '../widgets/app_icon.dart';
import '../widgets/glass/yaki_glass_nav_app_bar.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import '../widgets/identity_field.dart';
import 'widgets/profile_settings_identity.dart';
import 'widgets/profile_settings_media.dart';
import 'widgets/wallets_sheet.dart';

class ProfileSettingsScreen extends HookWidget {
  ProfileSettingsScreen({super.key}) {
    umamiAnalytics.trackEvent(screenName: 'Profile settings screen');
  }

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => ProfileSettingsScreen());

  @override
  Widget build(BuildContext context) {
    final name = useTextEditingController();
    final displayName = useTextEditingController();
    final website = useTextEditingController();
    final description = useTextEditingController();
    final nip05 = useTextEditingController();
    final lud16 = useTextEditingController();
    final picture = useTextEditingController();
    final cover = useTextEditingController();

    return BlocProvider(
      create: (context) => ProfileSettingsCubit(),
      child: YakiGlassScaffold(
        appBar: isDesktopPlatform
            ? null
            : YakiGlassNavAppBar(title: context.t.editProfile),
        body: SafeArea(
          top: false,
          child: Stack(
            children: [
              ReadableColumn(
                maxWidth: 600,
                child: Column(
                  children: [
                    Expanded(
                      child: CustomScrollView(
                        slivers: [
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: isDesktopPlatform
                                  ? 0
                                  : yakiGlassScaffoldTopInset(context),
                            ),
                          ),
                          const SliverToBoxAdapter(
                            child: ProfileSettingsMedia(),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.all(kDefaultPadding / 2),
                            sliver: SliverToBoxAdapter(
                              child: ProfileSettingsMetadata(
                                description: description,
                                name: name,
                                displayName: displayName,
                                website: website,
                                nip05: nip05,
                                lud16: lud16,
                                cover: cover,
                                picture: picture,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _UpdateButton(
                      fields: {
                        'about': description,
                        'displayName': displayName,
                        'name': name,
                        'website': website,
                        'nip05': nip05,
                        'lud16': lud16,
                        'picture': picture,
                        'banner': cover,
                      },
                    ),
                  ],
                ),
              ),
              if (isDesktopPlatform)
                Positioned(
                  left: kDefaultPadding / 2,
                  top: kDefaultPadding / 2,
                  child: IconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(LucideIcons.chevronLeft),
                    style: IconButton.styleFrom(
                      backgroundColor: Theme.of(
                        context,
                      ).scaffoldBackgroundColor.withValues(alpha: 0.8),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpdateButton extends StatelessWidget {
  const _UpdateButton({required this.fields});

  final Map<String, TextEditingController> fields;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding,
        kDefaultPadding / 2,
        kDefaultPadding,
        kDefaultPadding / 2,
      ),
      child: SizedBox(
        width: double.infinity,
        child: BlocBuilder<ProfileSettingsCubit, ProfileSettingsState>(
          builder: (context, state) {
            return AbsorbPointer(
              absorbing: state.isUploading,
              child: TextButton(
                onPressed: () =>
                    context.read<ProfileSettingsCubit>().updateMetadata(
                      data: fields.map((k, c) => MapEntry(k, c.text.trim())),
                      onFailure: BotToastUtils.showError,
                      onSuccess: BotToastUtils.showSuccess,
                    ),
                child: Text(
                  state.isUploading
                      ? context.t.uploadingImage
                      : context.t.updateProfile,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A compact pill that sits inside a field, right of the input. Small enough
/// not to compete with the value it sits beside.
class _InlineFieldAction extends StatelessWidget {
  const _InlineFieldAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      // Not scaffoldBackgroundColor: in the light theme it sits within a few
      // points of cardColor, leaving the pill with no edge.
      color: theme.dividerColor.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(kDefaultPadding),
      child: InkWell(
        highlightColor: Colors.transparent,
        splashColor: Colors.transparent,
        onTap: onPressed,
        borderRadius: BorderRadius.circular(kDefaultPadding),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kDefaultPadding / 1.5,
            vertical: kDefaultPadding / 2.5,
          ),
          child: Text(
            label,
            // A long label in a translated locale would otherwise overflow.
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileSettingsMetadata extends HookWidget {
  const ProfileSettingsMetadata({
    super.key,
    required this.description,
    required this.name,
    required this.displayName,
    required this.website,
    required this.nip05,
    required this.lud16,
    required this.picture,
    required this.cover,
  });

  final TextEditingController description;
  final TextEditingController name;
  final TextEditingController displayName;
  final TextEditingController website;
  final TextEditingController nip05;
  final TextEditingController lud16;
  final TextEditingController picture;
  final TextEditingController cover;

  void _syncControllers(ProfileSettingsState state) {
    description.text = state.description;
    name.text = state.name;
    displayName.text = state.displayName;
    website.text = state.website;
    lud16.text = state.lud16;
    picture.text = state.imageLink;
    cover.text = state.bannerLink;
    nip05.text = state.nip05;
  }

  @override
  Widget build(BuildContext context) {
    final isExpanded = useState(false);
    final seed = useMemoized(() {
      final state = context.read<ProfileSettingsCubit>().state;
      _syncControllers(state);
      return state.refresh;
    });
    final lastRefresh = useRef(seed);

    return BlocConsumer<ProfileSettingsCubit, ProfileSettingsState>(
      // Only a metadata resync should overwrite the controllers. The identity
      // rows emit on every keystroke, and an unguarded listener would snap
      // every other field back to its stored value mid-edit. The two media
      // links are the exception: they change only from the picker or the
      // delete button, and their controllers are what the update actually
      // submits — leaving them stale posts the old (often empty) url.
      listenWhen: (p, c) =>
          p.refresh != c.refresh ||
          p.imageLink != c.imageLink ||
          p.bannerLink != c.bannerLink,
      listener: (context, state) {
        if (state.refresh != lastRefresh.value) {
          lastRefresh.value = state.refresh;
          _syncControllers(state);
          return;
        }
        picture.text = state.imageLink;
        cover.text = state.bannerLink;
      },
      builder: (context, state) {
        const spacer = SizedBox(height: kDefaultPadding / 1.5);

        // Both Yaki rows are part of the paid identity — a trial does not
        // entitle a user to claim a name.
        final isSubscribed =
            yakiProAuthCubit.state.user?.isActivePaidSub ?? false;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isSubscribed) ...[const YakiUsernameField(), spacer],
            // The two short names pair on one row; everything below is a
            // full-width row of the same card field.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: IdentityField(
                    label: context.t.displayName,
                    controller: displayName,
                    hint: context.t.yourDisplayName,
                    capitalize: true,
                  ),
                ),
                const SizedBox(width: kDefaultPadding / 2),
                Expanded(
                  child: IdentityField(
                    label: context.t.userName,
                    controller: name,
                    hint: context.t.yourName,
                    prefixIcon: LucideIcons.atSign,
                    capitalize: true,
                  ),
                ),
              ],
            ),
            spacer,
            IdentityField(
              label: context.t.aboutYou,
              controller: description,
              hint: context.t.writeSomethingAboutYou,
              maxLines: 4,
              capitalize: true,
            ),
            spacer,
            IdentityField(
              label: context.t.website,
              controller: website,
              hint: context.t.yourWebsite,
            ),
            spacer,
            IdentityField(
              label: context.t.verifyNip05,
              controller: nip05,
              hint: context.t.enterNip05,
              trailing: _InlineFieldAction(
                label: context.t.yakiNip05,
                onPressed: () {
                  if (!requireSubscription(context)) return;
                  showYakiNip05Sheet(
                    context: context,
                    cubit: context.read<ProfileSettingsCubit>(),
                    currentValue: nip05.text.trim(),
                    onLinked: (address) => nip05.text = address,
                  );
                },
              ),
            ),
            spacer,
            IdentityField(
              label: context.t.lightningAddress,
              controller: lud16,
              hint: context.t.enterLn,
              trailing: _InlineFieldAction(
                label: context.t.linkWallet,
                onPressed: () {
                  if (!requireSubscription(context)) return;
                  showWalletsSheet(
                    context: context,
                    currentValue: lud16.text.trim(),
                    onSelected: (address) => lud16.text = address,
                  );
                },
              ),
            ),
            const SizedBox(height: kDefaultPadding / 2),
            Align(
              child: TextButton.icon(
                onPressed: () => isExpanded.value = !isExpanded.value,
                style: TextButton.styleFrom(
                  backgroundBuilder: (_, _, child) => child!,
                  backgroundColor: kTransparent,
                ),
                icon: Text(
                  isExpanded.value ? context.t.less : context.t.more,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: Theme.of(context).primaryColor,
                  ),
                ),
                label: AppIcon(
                  isExpanded.value
                      ? LucideIcons.chevronUp
                      : LucideIcons.chevronDown,
                  color: Theme.of(context).primaryColor,
                  size: 20,
                ),
              ),
            ),
            if (isExpanded.value) ...[
              IdentityField(
                label: context.t.pictureUrl,
                controller: picture,
                hint: context.t.enterPictureUrl,
              ),
              spacer,
              IdentityField(
                label: context.t.coverUrl,
                controller: cover,
                hint: context.t.enterCoverUrl,
              ),
            ],
            const SizedBox(height: kDefaultPadding),
          ],
        );
      },
    );
  }
}
