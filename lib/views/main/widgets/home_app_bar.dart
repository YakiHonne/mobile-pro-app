import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../logic/metadata_cubit/metadata_cubit.dart';
import '../../../utils/theme/glass_settings.dart';
import '../../../utils/utils.dart';
import '../../widgets/glass/yaki_glass_icon_button.dart';
import '../../widgets/glass/yaki_glass_title_pill.dart';
import '../../widgets/profile_picture.dart';

class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HomeAppBar({
    super.key,
    required this.title,
    required this.onAvatarTap,
    this.onActionTap,
    this.actionIcon,
  });

  final String title;
  final VoidCallback onAvatarTap;
  final VoidCallback? onActionTap;
  final IconData? actionIcon;

  static const _toolbarHeight = 48.0;
  static const _avatarWidth = 45.0;
  static const _trailingWidth = _avatarWidth + kDefaultPadding / 1.5;

  @override
  Size get preferredSize => const Size.fromHeight(_toolbarHeight);

  @override
  Widget build(BuildContext context) {
    return GlassAppBar(
      toolbarHeight: _toolbarHeight,
      buttonSettings: GlassSettings.appBar(context),
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding / 1.5),
      leading: Padding(
        padding: const EdgeInsets.only(right: kDefaultPadding / 1.5),
        child: GlassButton.custom(
          width: _avatarWidth,
          height: _avatarWidth,
          useOwnLayer: true,
          settings: GlassSettings.appBar(context),
          onTap: onAvatarTap,
          child: _AvatarButton(onTap: onAvatarTap),
        ),
      ),
      title: YakiGlassTitlePill(title: title, glass: false),
      actions: [
        SizedBox(
          width: _trailingWidth,
          child: onActionTap == null || actionIcon == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(left: kDefaultPadding / 1.5),
                  child: YakiGlassIconButton(
                    icon: actionIcon!,
                    onTap: onActionTap!,
                    size: _avatarWidth,
                    settings: GlassSettings.appBar(context),
                  ),
                ),
        ),
      ],
    );
  }
}

class _AvatarButton extends StatelessWidget {
  const _AvatarButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pubkey = currentSigner?.getPublicKey() ?? '';

    return BlocBuilder<MetadataCubit, MetadataState>(
      buildWhen: (prev, curr) =>
          prev.metadataCache[pubkey] != curr.metadataCache[pubkey],
      builder: (context, metaState) {
        final picture = metaState.metadataCache[pubkey]?.picture ?? '';
        return ProfilePicture2(
          size: 39,
          image: picture,
          pubkey: pubkey,
          padding: 0,
          strokeWidth: 1,
          strokeColor: theme.dividerColor,
          onClicked: onTap,
        );
      },
    );
  }
}
