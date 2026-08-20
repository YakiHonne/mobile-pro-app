// ignore_for_file: public_member_api_docs, sort_constructors_first, depend_on_referenced_packages
import 'package:convert/convert.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:markdown/markdown.dart' as m;
import 'package:markdown_widget/markdown_widget.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../models/article_model.dart';
import '../../models/curation_model.dart';
import '../../models/detailed_note_model.dart';
import '../../routes/navigator.dart';
import '../../utils/utils.dart';
import '../../views/widgets/common_thumbnail.dart';
import '../../views/widgets/content_renderer/content_renderer.dart';
import '../../views/widgets/data_providers.dart';
import '../../views/widgets/media_components/article_view.dart';
import '../../views/widgets/media_components/curation_view.dart';
import '../../views/widgets/profile_picture.dart';
import '../common_regex.dart';

enum ArticleNaddrTypes { article, curation }

SpanNodeGeneratorWithTag nostrGenerator = SpanNodeGeneratorWithTag(
  tag: _nostrTag,
  generator: (e, config, visitor) =>
      NostrNode(e.attributes, e.textContent, config),
);

const _nostrTag = 'nostr';

class NostrSyntax extends m.InlineSyntax {
  NostrSyntax() : super(nostrSchemeRegex.pattern, caseSensitive: false);

  @override
  bool onMatch(m.InlineParser parser, Match match) {
    final input = match.input.toLowerCase();
    final matchValue = input.substring(match.start, match.end);
    String content = '';

    const initial = 'nostr:';

    if (matchValue.startsWith(initial)) {
      content = matchValue.substring(6, matchValue.length);
    } else {
      content = matchValue;
    }

    final m.Element el = m.Element.text(_nostrTag, matchValue);
    el.attributes['content'] = content;

    parser.addNode(el);
    return true;
  }
}

class NostrNode extends SpanNode {
  final Map<String, String> attributes;
  final String textContent;
  final MarkdownConfig config;

  NostrNode(this.attributes, this.textContent, this.config);

  @override
  InlineSpan build() {
    final content = attributes['content'] ?? '';
    final map = getMap(content);

    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: getView(nostrDecode: map),
    );
  }

  Map<String, dynamic> getMap(String content) {
    try {
      final RegExpMatch? selectedMatch = Nip19.nip19regex.firstMatch(content);
      final key = selectedMatch!.group(2)! + selectedMatch.group(3)!;
      Map<String, dynamic> map = {};

      if (selectedMatch.group(2) == 'npub1') {
        map['prefix'] = 'npub';
        map['special'] = Nip19.decodePubkey(key);
      } else if (selectedMatch.group(2) == 'note1') {
        map['prefix'] = 'note';
        map['special'] = Nip19.decodeNote(key);
      } else {
        map = Nip19.decodeShareableEntity(key);
      }

      return map;
    } catch (_) {
      return {};
    }
  }

  Widget getView({required Map<String, dynamic> nostrDecode}) {
    if (nostrDecode['prefix'] == 'nprofile' ||
        nostrDecode['prefix'] == 'npub') {
      if (nostrDecode['special'] == '') {
        return RegularText(text: attributes['content'] ?? '');
      } else {
        return ArticleNprofile(pubkey: nostrDecode['special']);
      }
    } else if (nostrDecode['prefix'] == 'note' ||
        nostrDecode['prefix'] == 'nevent') {
      return ArticleNote(noteId: nostrDecode['special']);
    } else if (nostrDecode['prefix'] == 'naddr' &&
        nostrDecode['kind'] == EventKind.LONG_FORM) {
      final hexCode = hex.decode(nostrDecode['special']);
      final id = String.fromCharCodes(hexCode);
      return NaddrArticleContainer(
        eventId: id,
        pubkey: nostrDecode['author'],
        naddrType: ArticleNaddrTypes.article,
      );
    } else if (nostrDecode['prefix'] == 'naddr' &&
        nostrDecode['kind'] == EventKind.CURATION_ARTICLES) {
      final hexCode = hex.decode(nostrDecode['special']);
      final id = String.fromCharCodes(hexCode);
      return NaddrArticleContainer(
        eventId: id,
        pubkey: nostrDecode['author'],
        naddrType: ArticleNaddrTypes.curation,
      );
    } else {
      return RegularText(text: attributes['content'] ?? '');
    }
  }
}

class RegularText extends StatelessWidget {
  final String text;

  const RegularText({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(text, style: Theme.of(context).textTheme.bodyMedium);
  }
}

class ArticleNprofile extends StatelessWidget {
  const ArticleNprofile({super.key, required this.pubkey});

  final String pubkey;

  @override
  Widget build(BuildContext context) {
    return MetadataProvider(
      pubkey: pubkey,
      child: (metadata, nip05) => OptimizedMetadataContainer(
        metadata: metadata,
        onOpen: () {},
        linkStyle: Theme.of(
          context,
        ).textTheme.bodyMedium!.copyWith(color: Theme.of(context).primaryColor),
      ),
    );
  }
}

class NaddrArticleContainer extends HookWidget {
  const NaddrArticleContainer({
    super.key,
    required this.pubkey,
    required this.eventId,
    required this.naddrType,
  });

  final String pubkey;
  final String eventId;
  final ArticleNaddrTypes naddrType;

  @override
  Widget build(BuildContext context) {
    useMemoized(() {
      metadataCubit.requestMetadata(pubkey);
    });

    return MetadataProvider(
      pubkey: pubkey,
      child: (metadata, nip05) {
        return SingleEventProvider(
          id: eventId,
          isReplaceable: true,
          child: (event) {
            final component = event != null
                ? naddrType == ArticleNaddrTypes.article
                      ? Article.fromEvent(event)
                      : Curation.fromEvent(event, '')
                : null;

            if (component == null) {
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(kDefaultPadding),
                  color: Theme.of(context).primaryColorLight,
                ),
                padding: const EdgeInsets.all(kDefaultPadding / 2),
                child: Center(
                  child: Column(
                    children: [
                      Text(
                        'This is ${naddrType == ArticleNaddrTypes.article ? 'an article' : 'a curation'} event',
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'By: ',
                            style: Theme.of(context).textTheme.labelSmall!
                                .copyWith(
                                  color: Theme.of(context).primaryColorDark,
                                ),
                          ),
                          Text(
                            metadata.getName(),
                            style: Theme.of(context).textTheme.labelLarge!
                                .copyWith(
                                  color: Theme.of(context).primaryColor,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }

            final article = naddrType == ArticleNaddrTypes.article
                ? component as Article
                : null;
            final curation = naddrType == ArticleNaddrTypes.curation
                ? component as Curation
                : null;

            final title = article?.title ?? curation?.title ?? '';
            final about = article?.summary ?? curation?.description ?? '';
            final backgroundImage = article?.image ?? curation?.image ?? '';
            final createdAt =
                article?.createdAt ?? curation?.createdAt ?? DateTime.now();

            return GestureDetector(
              onTap: () {
                if (article != null) {
                  YNavigator.pushPage(
                    context,
                    (context) => ArticleView(article: article),
                  );
                } else if (curation != null) {
                  YNavigator.pushPage(
                    context,
                    (context) => CurationView(curation: curation),
                  );
                }
              },
              behavior: HitTestBehavior.translucent,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(kDefaultPadding + 5),
                  color: Theme.of(context).cardColor,
                ),
                margin: const EdgeInsets.symmetric(
                  vertical: kDefaultPadding / 4,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(
                            bottom: kDefaultPadding,
                          ),
                          foregroundDecoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Theme.of(context).cardColor,
                                kTransparent,
                              ],
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              stops: const [0.1, 0.5],
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(kDefaultPadding),
                              topRight: Radius.circular(kDefaultPadding),
                            ),
                            child: CommonThumbnail(
                              image: backgroundImage,
                              width: double.infinity,
                              height: 70,
                              radius: 0,
                              isRound: false,
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                left: kDefaultPadding / 2,
                              ),
                              child: ProfilePicture2(
                                size: 60,
                                image: metadata.picture,
                                pubkey: metadata.pubkey,
                                padding: 0,
                                strokeWidth: 3,
                                strokeColor: Theme.of(context).cardColor,
                                onClicked: () {},
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Align(
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                right: kDefaultPadding / 2,
                                top: kDefaultPadding / 2,
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(
                                    kDefaultPadding / 2,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: kDefaultPadding / 4,
                                  horizontal: kDefaultPadding / 2,
                                ),
                                child: Text(
                                  naddrType == ArticleNaddrTypes.article
                                      ? 'Article'
                                      : 'Curation',
                                  style: Theme.of(context).textTheme.labelSmall!
                                      .copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: Theme.of(context).primaryColor,
                                      ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Align(
                            alignment: Alignment.bottomRight,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                right: kDefaultPadding / 2,
                              ),
                              child: Text(
                                metadata.getName(),
                                style: Theme.of(context).textTheme.titleSmall!
                                    .copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(
                        left: kDefaultPadding,
                        right: kDefaultPadding,
                        bottom: kDefaultPadding,
                        top: kDefaultPadding / 2,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (title.isNotEmpty) ...[
                            Text(
                              title,
                              style: Theme.of(context).textTheme.titleSmall!
                                  .copyWith(fontWeight: FontWeight.w800),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                            const SizedBox(height: kDefaultPadding / 4),
                          ],
                          if (about.isNotEmpty) ...[
                            Text(
                              about,
                              style: Theme.of(context).textTheme.labelSmall,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                            const SizedBox(height: kDefaultPadding / 4),
                          ],
                          Text(
                            StringUtil.formatTimeDifference(createdAt),
                            style: Theme.of(context).textTheme.labelSmall!
                                .copyWith(
                                  color: Theme.of(context).highlightColor,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class ArticleNote extends StatelessWidget {
  const ArticleNote({super.key, required this.noteId});

  final String noteId;

  @override
  Widget build(BuildContext context) {
    return SingleEventProvider(
      id: noteId,
      isReplaceable: false,
      child: (event) {
        final note = event != null ? DetailedNoteModel.fromEvent(event) : null;

        if (note == null) {
          return Text(Nip19.encodeNote(noteId));
        }

        return NoteContainer(note: note);
      },
    );
  }
}
