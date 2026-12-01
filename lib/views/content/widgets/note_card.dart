import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pull_down_button/pull_down_button.dart';
import 'package:share_plus/share_plus.dart';

import '../../../logic/content_cubit/content_cubit.dart';
import '../../../models/detailed_note_model.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import 'content_helpers.dart';
import 'premium_container.dart';

class NoteCard extends StatelessWidget {
  const NoteCard({super.key, required this.note});
  final DetailedNoteModel note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final baseColor = isDesktopPlatform
        ? theme.scaffoldBackgroundColor
        : theme.cardColor;

    final card = Container(
      decoration: BoxDecoration(
        color: note.isPaid
            ? Color.alphaBlend(
                kPremiumColor.withValues(alpha: 0.04),
                baseColor,
              )
            : baseColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
        border: Border.all(
          color: note.isPaid
              ? kPremiumColor.withValues(alpha: 0.3)
              : theme.dividerColor,
          width: isDesktopPlatform ? .5 : 1,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding / 2 + 2,
        kDefaultPadding / 2,
        kDefaultPadding / 4,
        kDefaultPadding / 2 + 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Builder(
            builder: (context) {
              final children = <Widget>[
                Text(
                  formatContentDate(note.createdAt),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isDesktopPlatform
                        ? theme.primaryColorDark
                        : theme.highlightColor,
                    fontSize: 11,
                  ),
                ),
                if (note.isPaid) ...[
                  const SizedBox(width: kDefaultPadding / 4),
                  ContentBadge(label: context.t.content_premium, primary: true),
                ],
                if (!isDesktopPlatform) const Spacer(),
                _NoteMenu(note: note),
              ];
              return isDesktopPlatform
                  ? Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: children,
                    )
                  : Row(children: children);
            },
          ),
          const SizedBox(height: kDefaultPadding / 4),
          Padding(
            padding: const EdgeInsets.only(right: kDefaultPadding / 2 - 2),
            child: ParsedText(
              text: note.content,
              onClicked: () async {
                final scheme = await note.getSchemeWithRelays();
                await launchInstantUrl('${baseUrl}notes/$scheme');
              },
            ),
          ),
        ],
      ),
    );

    return note.isPaid ? PremiumContainer(child: card) : card;
  }
}

class _NoteMenu extends StatelessWidget {
  const _NoteMenu({required this.note});
  final DetailedNoteModel note;

  @override
  Widget build(BuildContext context) {
    final noteId = note.getScheme();
    return PullDownButton(
      routeTheme: PullDownMenuRouteTheme(
        backgroundColor: Theme.of(context).cardColor,
      ),
      itemBuilder: (context) => [
        PullDownMenuItem(
          title: context.t.content_copy_id,
          onTap: () =>
              copyToClipboard(context, noteId, context.t.content_id_copied),
          iconWidget: AppIcon(
            FeatureIcons.copy,
            size: 18,
            color: Theme.of(context).primaryColorDark,
          ),
        ),
        PullDownMenuItem(
          title: context.t.content_copy_content,
          onTap: () => copyToClipboard(
            context,
            note.content,
            context.t.content_content_copied,
          ),
          iconWidget: AppIcon(
            FeatureIcons.copy,
            size: 18,
            color: Theme.of(context).primaryColorDark,
          ),
        ),
        PullDownMenuItem(
          title: context.t.content_share,
          onTap: () =>
              SharePlus.instance.share(ShareParams(text: 'nostr:$noteId')),
          iconWidget: AppIcon(
            FeatureIcons.share,
            size: 18,
            color: Theme.of(context).primaryColorDark,
          ),
        ),
        PullDownMenuItem(
          title: context.t.content_delete_note,
          isDestructive: true,
          onTap: () => confirmContentDelete(
            context: context,
            title: context.t.content_delete_note_title,
            desc: context.t.content_delete_note_desc,
            onDelete: () async {
              final ok = await context.read<ContentCubit>().deleteNote(note);
              if (context.mounted) {
                ok
                    ? BotToastUtils.showSuccess(context.t.content_note_deleted)
                    : BotToastUtils.showError(context.t.content_delete_failed);
              }
            },
          ),
          iconWidget: AppIcon(FeatureIcons.trash, size: 18, color: kRed),
        ),
      ],
      buttonBuilder: (context, showMenu) => GestureDetector(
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
