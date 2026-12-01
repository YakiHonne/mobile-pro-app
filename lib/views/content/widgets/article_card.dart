import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pull_down_button/pull_down_button.dart';
import 'package:share_plus/share_plus.dart';
import 'package:yaki_pro/routes/navigator.dart';

import '../../../desktop/workspace/desktop_workspace_shell.dart';
import '../../../logic/content_cubit/content_cubit.dart';
import '../../../models/article_model.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common_thumbnail.dart';
import '../../widgets/media_components/article_view.dart';
import '../../write_article/article_editor_screen.dart';
import 'content_helpers.dart';
import 'premium_container.dart';

class ArticleCard extends StatelessWidget {
  const ArticleCard({super.key, required this.article});
  final Article article;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    void openArticle() {
      if (isDesktopPlatform) {
        DesktopPaneNavigation.push(
          context,
          article.isDraft
              ? ArticleEditorScreen.route(article: article)
              : MaterialPageRoute<void>(
                  builder: (_) => ArticleView(article: article),
                ),
        );
      } else {
        YNavigator.pushPage(
          context,
          (context) => ArticleView(article: article),
        );
      }
    }

    final baseColor = isDesktopPlatform
        ? theme.scaffoldBackgroundColor
        : theme.cardColor;

    final card = Container(
      height: isDesktopPlatform ? null : 96,
      constraints: isDesktopPlatform
          ? const BoxConstraints(minHeight: 110)
          : null,
      decoration: BoxDecoration(
        color: article.isPremium
            ? Color.alphaBlend(
                kPremiumColor.withValues(alpha: 0.04),
                baseColor,
              )
            : baseColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
        border: Border.all(
          color: article.isPremium
              ? kPremiumColor.withValues(alpha: 0.3)
              : theme.dividerColor,
          width: isDesktopPlatform ? .5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Builder(
        builder: (context) {
          final contents = Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CommonThumbnail(
                image: article.image,
                width: 80,
                height: isDesktopPlatform ? 100 : 96,
                fit: BoxFit.cover,
                isLeftRound: true,
                radius: kDefaultPadding / 2 + 2,
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    kDefaultPadding / 2,
                    isDesktopPlatform
                        ? kDefaultPadding / 2
                        : kDefaultPadding / 2 - 2,
                    kDefaultPadding / 4,
                    isDesktopPlatform
                        ? kDefaultPadding / 2
                        : kDefaultPadding / 2 - 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              article.title.isEmpty
                                  ? context.t.no_title
                                  : article.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                height: 1.3,
                              ),
                            ),
                          ),
                          _ArticleMenu(article: article),
                        ],
                      ),
                      if (article.summary.isNotEmpty) ...[
                        const SizedBox(height: kDefaultPadding / 4),
                        Text(
                          article.summary,
                          maxLines: isDesktopPlatform ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: isDesktopPlatform
                                ? theme.primaryColorDark
                                : theme.highlightColor,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: kDefaultPadding / 4),
                      Builder(
                        builder: (context) {
                          final metadata = <Widget>[
                            Text(
                              formatContentDate(article.createdAt),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isDesktopPlatform
                                    ? theme.primaryColorDark
                                    : theme.highlightColor,
                                fontSize: 11,
                              ),
                            ),
                            if (article.isDraft) ...[
                              const SizedBox(width: kDefaultPadding / 4),
                              ContentBadge(
                                label: context.t.content_filter_drafts,
                                primary: false,
                              ),
                            ] else ...[
                              if (article.isPremium) ...[
                                const SizedBox(width: kDefaultPadding / 4),
                                ContentBadge(
                                  label: context.t.content_premium,
                                  primary: true,
                                ),
                              ],
                              if (article.isSensitive) ...[
                                const SizedBox(width: kDefaultPadding / 4),
                                ContentBadge(
                                  label: context.t.publish_modal_sensitive,
                                  primary: false,
                                ),
                              ],
                            ],
                          ];
                          return isDesktopPlatform
                              ? Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: metadata,
                                )
                              : Row(children: metadata);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
          return isDesktopPlatform
              ? IntrinsicHeight(child: contents)
              : contents;
        },
      ),
    );
    final styledCard = article.isPremium
        ? PremiumContainer(child: card)
        : card;
    return isDesktopPlatform
        ? _DesktopArticleAction(onTap: openArticle, child: styledCard)
        : GestureDetector(onTap: openArticle, child: styledCard);
  }
}

class _DesktopArticleAction extends StatefulWidget {
  const _DesktopArticleAction({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_DesktopArticleAction> createState() => _DesktopArticleActionState();
}

class _DesktopArticleActionState extends State<_DesktopArticleAction> {
  bool focused = false;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: widget.onTap,
      onFocusChange: (value) => setState(() => focused = value),
      borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
      child: Stack(
        children: [
          widget.child,
          if (focused)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      kDefaultPadding / 2 + 2,
                    ),
                    border: Border.all(
                      color: Theme.of(context).primaryColorDark,
                      width: 3,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _ArticleMenu extends StatelessWidget {
  const _ArticleMenu({required this.article});
  final Article article;

  @override
  Widget build(BuildContext context) {
    final naddr = article.getScheme();
    return PullDownButton(
      routeTheme: PullDownMenuRouteTheme(
        backgroundColor: Theme.of(context).cardColor,
      ),
      itemBuilder: (context) => [
        PullDownMenuItem(
          title: context.t.edit,
          onTap: () => isDesktopPlatform
              ? DesktopPaneNavigation.push(
                  context,
                  ArticleEditorScreen.route(article: article),
                )
              : YNavigator.pushPage(
                  context,
                  (context) => ArticleEditorScreen(article: article),
                ),
          iconWidget: AppIcon(
            FeatureIcons.edit,
            size: 18,
            color: Theme.of(context).primaryColorDark,
          ),
        ),
        if (!article.isDraft) ...[
          PullDownMenuItem(
            title: context.t.content_copy_id,
            onTap: () =>
                copyToClipboard(context, naddr, context.t.content_id_copied),
            iconWidget: AppIcon(
              FeatureIcons.copyNaddr,
              size: 18,
              color: Theme.of(context).primaryColorDark,
            ),
          ),
          PullDownMenuItem(
            title: context.t.content_share,
            onTap: () =>
                SharePlus.instance.share(ShareParams(text: 'nostr:$naddr')),
            iconWidget: AppIcon(
              FeatureIcons.share,
              size: 18,
              color: Theme.of(context).primaryColorDark,
            ),
          ),
        ],
        PullDownMenuItem(
          title: context.t.content_copy_content,
          onTap: () => copyToClipboard(
            context,
            article.content,
            context.t.content_content_copied,
          ),
          iconWidget: AppIcon(
            FeatureIcons.copy,
            size: 18,
            color: Theme.of(context).primaryColorDark,
          ),
        ),
        PullDownMenuItem(
          title: article.isDraft
              ? context.t.content_delete_draft
              : context.t.content_delete_article,
          isDestructive: true,
          onTap: () => confirmContentDelete(
            context: context,
            title: article.isDraft
                ? context.t.content_delete_draft_title
                : context.t.content_delete_article_title,
            desc: article.isDraft
                ? context.t.content_delete_draft_desc
                : context.t.content_delete_article_desc,
            onDelete: () async {
              final ok = await context.read<ContentCubit>().deleteArticle(
                article,
              );
              if (context.mounted) {
                ok
                    ? BotToastUtils.showSuccess(
                        article.isDraft
                            ? context.t.content_draft_deleted
                            : context.t.content_article_deleted,
                      )
                    : BotToastUtils.showError(context.t.content_delete_failed);
              }
            },
          ),
          iconWidget: AppIcon(FeatureIcons.trash, size: 18, color: kRed),
        ),
      ],
      buttonBuilder: (context, showMenu) => isDesktopPlatform
          ? Semantics(
              container: true,
              button: true,
              label: context.t.more,
              onTap: showMenu,
              child: ExcludeSemantics(
                child: IconButton(
                  tooltip: context.t.more,
                  onPressed: showMenu,
                  icon: AppIcon(
                    FeatureIcons.more,
                    size: 16,
                    color: Theme.of(context).primaryColorDark,
                  ),
                ),
              ),
            )
          : GestureDetector(
              onTap: showMenu,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding / 2 - 2,
                  vertical: kDefaultPadding / 4,
                ),
                child: AppIcon(
                  FeatureIcons.more,
                  size: 16,
                  color: isDesktopPlatform
                      ? Theme.of(context).primaryColorDark
                      : Theme.of(context).highlightColor,
                ),
              ),
            ),
    );
  }
}
