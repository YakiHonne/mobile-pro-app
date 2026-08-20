import 'package:flutter/material.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../../models/curation_model.dart';
import '../../../utils/utils.dart';
import '../app_icon.dart';
import '../buttons_containers_widgets.dart';
import '../common_thumbnail.dart';
import '../data_providers.dart';
import '../glass/yaki_glass_nav_app_bar.dart';
import '../glass/yaki_glass_scaffold.dart';
import '../profile_picture.dart';

class CurationView extends StatelessWidget {
  const CurationView({super.key, required this.curation});

  final Curation curation;

  @override
  Widget build(BuildContext context) {
    return YakiGlassScaffold(
      appBar: YakiGlassNavAppBar(title: t.curation),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                kDefaultPadding / 2,
                kDefaultPadding + yakiGlassScaffoldTopInset(context),
                kDefaultPadding / 2,
                kDefaultPadding / 2,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CurationHeader(curation: curation),
                  Divider(
                    thickness: 0.3,
                    height: kDefaultPadding,
                    color: Theme.of(context).dividerColor,
                  ),
                  _titleRow(context),
                  const SizedBox(height: kDefaultPadding / 2),
                  _metaRow(context),
                  if (curation.description.isNotEmpty) ...[
                    const SizedBox(height: kDefaultPadding / 2),
                    SelectableText(
                      curation.description.trim(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).highlightColor,
                      ),
                    ),
                  ],
                  if (curation.image.isNotEmpty) ...[
                    const SizedBox(height: kDefaultPadding),
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          kDefaultPadding / 2,
                        ),
                        child: CommonThumbnail(
                          image: curation.image,
                          height: 0,
                          radius: kDefaultPadding / 2,
                          useDefaultNoMedia: true,
                          compressImage: true,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: kDefaultPadding),
                  Text(
                    t.curation_items_num(
                      number: curation.eventsIds.length.toString(),
                    ),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverList.separated(
            separatorBuilder: (context, index) =>
                const Divider(thickness: 0.3, height: kDefaultPadding),
            itemCount: curation.eventsIds.length,
            itemBuilder: (context, index) {
              final coord = curation.eventsIds[index];
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding / 2,
                ),
                child: _CurationItemRow(coord: coord, index: index),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: kDefaultPadding)),
        ],
      ),
    );
  }

  Widget _titleRow(BuildContext context) {
    final title = curation.title.trim();
    return SelectableText(
      title.isEmpty ? t.no_title : title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: title.isEmpty
            ? Theme.of(context).highlightColor
            : Theme.of(context).primaryColorDark,
      ),
    );
  }

  Widget _metaRow(BuildContext context) {
    return Row(
      children: [
        Text(
          '${t.posted_from} ',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: Theme.of(context).highlightColor,
          ),
        ),
        Flexible(
          child: Text(
            curation.client.isEmpty ? 'N/A' : curation.client,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).primaryColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        DotContainer(color: Theme.of(context).highlightColor, size: 2),
        Text(
          StringUtil.formatTimeDifference(curation.createdAt),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: Theme.of(context).highlightColor,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

// ── Author header ─────────────────────────────────────────────────────────────

class _CurationHeader extends StatelessWidget {
  const _CurationHeader({required this.curation});

  final Curation curation;

  @override
  Widget build(BuildContext context) {
    return MetadataProvider(
      pubkey: curation.pubkey,
      child: (metadata, isNip05Valid) => Row(
        children: [
          ProfilePicture3(
            size: 40,
            image: metadata.picture,
            pubkey: metadata.pubkey,
            padding: 0,
            strokeWidth: 0,
            strokeColor: kTransparent,
            onClicked: () {},
          ),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.posted_by,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).highlightColor,
                  ),
                ),
                const SizedBox(height: kDefaultPadding / 4),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        metadata.getName(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).primaryColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isNip05Valid) ...[
                      const SizedBox(width: kDefaultPadding / 4),
                      AppIcon(
                        FeatureIcons.verified,
                        size: 15,
                        color: Theme.of(context).primaryColor,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Single referenced item row ────────────────────────────────────────────────

class _CurationItemRow extends StatelessWidget {
  const _CurationItemRow({required this.coord, required this.index});

  final EventCoordinates coord;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.primaryColor.withValues(alpha: 0.1),
          ),
          child: Text(
            '${index + 1}',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.primaryColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: kDefaultPadding / 2),
        Expanded(
          child: Text(
            coord.identifier.isNotEmpty ? coord.identifier : coord.pubkey,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
