import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../../logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import '../../../utils/utils.dart';
import '../../profile_settings/profile_settings_screen.dart';
import '../../widgets/common_thumbnail.dart';

class SettingsHeader extends StatelessWidget {
  const SettingsHeader({super.key, required this.pubkey, required this.meta});

  final String pubkey;
  final dynamic meta;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final picture = meta?.picture ?? '';
    final displayName =
        (meta?.displayName.isNotEmpty == true
            ? meta!.displayName
            : meta?.name) ??
        '';
    final npub = pubkey.isNotEmpty ? Nip19.encodePubkey(pubkey) : '';
    final shortNpub = npub.length > 16
        ? '${npub.substring(0, 8)}…${npub.substring(npub.length - 6)}'
        : npub;

    return BlocBuilder<YakiProAuthCubit, YakiProAuthState>(
      bloc: yakiProAuthCubit,
      buildWhen: (p, c) =>
          p.user?.plan != c.user?.plan || p.user?.active != c.user?.active,
      builder: (context, authState) {
        final user = authState.user;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            kDefaultPadding,
            kDefaultPadding,
            kDefaultPadding,
            0,
          ),
          child: Row(
            children: [
              CommonThumbnail(
                image: picture,
                width: 52,
                height: 52,
                fit: BoxFit.cover,
                isRound: true,
                isPfp: true,
              ),
              const SizedBox(width: kDefaultPadding / 2 + 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            displayName.isNotEmpty ? displayName : shortNpub,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (user?.isPro == true) ...[
                          const SizedBox(width: kDefaultPadding / 4),
                          _PlanChip(label: user!.plan),
                        ],
                      ],
                    ),
                    if (displayName.isNotEmpty && shortNpub.isNotEmpty)
                      Text(
                        shortNpub,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.highlightColor,
                          fontFamily: 'monospace',
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: kDefaultPadding / 2),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).push(ProfileSettingsScreen.route()),
                child: Text('Edit'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlanChip extends StatelessWidget {
  const _PlanChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2 - 2,
        vertical: kDefaultPadding / 4 - 3,
      ),
      decoration: BoxDecoration(
        color: theme.primaryColor,
        borderRadius: BorderRadius.circular(kDefaultPadding),
      ),
      child: Text(
        label[0].toUpperCase() + label.substring(1),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
