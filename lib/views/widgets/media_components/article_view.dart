import 'package:flutter/material.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:share_plus/share_plus.dart';

import '../../../models/article_model.dart';
import '../../../utils/utils.dart';
import '../../gallery_view/gallery_view.dart';
import '../app_icon.dart';
import '../buttons_containers_widgets.dart';
import '../common_thumbnail.dart';
import '../data_providers.dart';
import '../glass/yaki_glass_icon_button.dart';
import '../glass/yaki_glass_nav_app_bar.dart';
import '../glass/yaki_glass_scaffold.dart';
import '../mark_down_widget.dart';
import '../profile_picture.dart';

class ArticleView extends StatelessWidget {
  const ArticleView({super.key, required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    return YakiGlassScaffold(
      appBar: YakiGlassNavAppBar(
        title: article.title,
        actions: [
          YakiGlassIconButton(
            icon: FeatureIcons.share,
            onTap: () {
              final naddr = article.getScheme();
              SharePlus.instance.share(
                ShareParams(text: 'https://yakihonne.com/article/$naddr'),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.only(
          top: kDefaultPadding + yakiGlassScaffoldTopInset(context),
          left: kDefaultPadding / 2,
          right: kDefaultPadding / 2,
          bottom: kDefaultPadding,
        ),
        physics: const ClampingScrollPhysics(),
        children: [
          _ArticleHeader(article: article),
          Divider(
            thickness: 0.3,
            height: kDefaultPadding,
            color: Theme.of(context).dividerColor,
          ),
          _ArticleBody(article: article),
          const SizedBox(height: kDefaultPadding),
        ],
      ),
    );
  }
}

// ── Author header ─────────────────────────────────────────────────────────────

class _ArticleHeader extends StatelessWidget {
  const _ArticleHeader({required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    lg.i(article.pubkey);
    return MetadataProvider(
      pubkey: article.pubkey,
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

// ── Article body ──────────────────────────────────────────────────────────────

class _ArticleBody extends StatelessWidget {
  const _ArticleBody({required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title
        SelectableText(
          article.title.trim().isEmpty ? t.no_title : article.title.trim(),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: article.title.trim().isEmpty
                ? theme.highlightColor
                : theme.primaryColorDark,
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),

        // Posted-from + date
        Row(
          children: [
            Text(
              '${t.posted_from} ',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.highlightColor,
              ),
            ),
            Flexible(
              child: Text(
                article.client.isEmpty ? 'N/A' : article.client,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.primaryColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DotContainer(color: theme.highlightColor, size: 2),
            Text(
              StringUtil.formatTimeDifference(article.createdAt),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.highlightColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),

        // Summary
        if (article.summary.trim().isNotEmpty) ...[
          const SizedBox(height: kDefaultPadding / 2),
          SelectableText(
            article.summary.trim(),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.highlightColor,
            ),
          ),
        ],

        // Hashtags
        if (article.hashTags.isNotEmpty) ...[
          const SizedBox(height: kDefaultPadding / 2),
          Wrap(
            spacing: kDefaultPadding / 3,
            runSpacing: kDefaultPadding / 3,
            children: article.hashTags
                .where((tag) => tag.trim().isNotEmpty)
                .map(
                  (tag) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: theme.primaryColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(
                          FeatureIcons.hashtag,
                          size: 11,
                          color: theme.primaryColor,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          tag,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.primaryColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],

        const SizedBox(height: kDefaultPadding),

        // Cover image
        if (article.image.isNotEmpty) ...[
          GestureDetector(
            onTap: () => openGallery(
              source: MapEntry(article.image, UrlType.image),
              index: 0,
              context: context,
            ),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: CommonThumbnail(
                image: article.image,
                width: double.infinity,
                radius: kDefaultPadding,
              ),
            ),
          ),
          const SizedBox(height: kDefaultPadding / 2),
        ],

        // Markdown body
        MarkDownWidget(
          content: article.content,
          onLinkClicked: (link) => openWebPage(url: link),
        ),
      ],
    );
  }
}
