import 'package:flutter/material.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:share_plus/share_plus.dart';

import '../../../common/functions/diverse_functions.dart';
import '../../../models/article_model.dart';
import '../../../utils/utils.dart';
import '../../content/widgets/premium_container.dart';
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
import '../zap_goal_view.dart';

// Reading measure for the article column: on a phone the screen is narrower
// than this so it's a no-op; it only kicks in on larger screens (tablets).
const double _kMaxReadingWidth = 700;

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
          // Center passes loose constraints down; without it the ConstrainedBox
          // inherits the ListView's tight width and the cap does nothing.
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _kMaxReadingWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ArticleAuthorRow(article: article),
                  const SizedBox(height: kDefaultPadding),
                  _ArticleBody(article: article),
                ],
              ),
            ),
          ),
          const SizedBox(height: kDefaultPadding),
        ],
      ),
    );
  }
}

// ── Author row ────────────────────────────────────────────────────────────────

class _ArticleAuthorRow extends StatelessWidget {
  const _ArticleAuthorRow({required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    return MetadataProvider(
      pubkey: article.pubkey,
      child: (metadata, isNip05Valid) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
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
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    metadata.getName(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).primaryColorDark,
                      fontWeight: FontWeight.w600,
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Title
        SelectableText(
          article.title.trim().isEmpty ? t.no_title : article.title.trim(),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: article.title.trim().isEmpty
                ? theme.highlightColor
                : theme.primaryColorDark,
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),

        // Premium tag
        if (article.isPremium) ...[
          const Center(child: PremiumBadge(large: true)),
          const SizedBox(height: kDefaultPadding / 2),
        ],

        // Posted-from + date + read time
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${t.posted_from} ',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.highlightColor,
              ),
            ),
            Text(
              article.client.isEmpty ? 'N/A' : article.client,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.primaryColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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
            DotContainer(color: theme.highlightColor, size: 2),
            Text(
              t.read_time(time: estimateReadingTime(article.content)),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.highlightColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        if (!article.isDraft)
          MetadataProvider(
            pubkey: article.pubkey,
            child: (metadata, _) =>
                ZapGoalView(owner: metadata, article: article),
          ),

        // Summary
        if (article.summary.trim().isNotEmpty) ...[
          const SizedBox(height: kDefaultPadding),
          SelectableText(
            article.summary.trim(),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.highlightColor,
            ),
          ),
        ],

        // Hashtags
        if (article.hashTags.isNotEmpty) ...[
          const SizedBox(height: kDefaultPadding / 2),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: kDefaultPadding / 3,
            runSpacing: kDefaultPadding / 3,
            children: [
              ...article.hashTags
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
                ),
            ],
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
        Directionality(
          textDirection: getTextDirect(article.content),
          child: MarkDownWidget(
            content: article.content,
            onLinkClicked: (link) => openWebPage(url: link),
          ),
        ),
      ],
    );
  }
}
