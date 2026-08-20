import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/metadata_cubit/metadata_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/profile_picture.dart';

class SubscriberTile extends StatefulWidget {
  const SubscriberTile({
    super.key,
    required this.pubkey,
    required this.showRemove,
    this.onRemove,
  });

  final String pubkey;
  final bool showRemove;
  final VoidCallback? onRemove;

  @override
  State<SubscriberTile> createState() => _SubscriberTileState();
}

class _SubscriberTileState extends State<SubscriberTile> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MetadataCubit>().requestMetadata(widget.pubkey);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<MetadataCubit, MetadataState>(
      buildWhen: (prev, curr) =>
          prev.metadataCache[widget.pubkey] !=
          curr.metadataCache[widget.pubkey],
      builder: (context, metaState) {
        final meta = metaState.metadataCache[widget.pubkey];
        final name =
            (meta?.displayName.isNotEmpty == true
                ? meta!.displayName
                : meta?.name) ??
            '';
        final picture = meta?.picture ?? '';

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openProfileOnYakiHonne(widget.pubkey),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: theme.dividerColor, width: 0.5),
              borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            ),
            padding: const EdgeInsets.all(kDefaultPadding / 2),
            child: Row(
              children: [
                ProfilePicture2(
                  size: 40,
                  pubkey: widget.pubkey,
                  image: picture,
                  padding: 0,
                  strokeWidth: 1,
                  strokeColor: theme.dividerColor,
                  onClicked: () => openProfileOnYakiHonne(widget.pubkey),
                ),
                const SizedBox(width: kDefaultPadding / 2 + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (name.isNotEmpty)
                        Text(
                          name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text(
                        '${widget.pubkey.substring(0, 8)}…'
                        '${widget.pubkey.substring(widget.pubkey.length - 8)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.highlightColor,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.showRemove && widget.onRemove != null)
                  IconButton(
                    onPressed: widget.onRemove,
                    icon: const AppIcon(
                      LucideIcons.circleMinus,
                      color: Colors.red,
                      size: 22,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class SubscribersEmptyState extends StatelessWidget {
  const SubscribersEmptyState({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(kDefaultPadding * 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            LucideIcons.users,
            size: 56,
            color: theme.highlightColor.withValues(alpha: 0.4),
          ),
          const SizedBox(height: kDefaultPadding),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.highlightColor,
            ),
          ),
        ],
      ),
    );
  }
}
