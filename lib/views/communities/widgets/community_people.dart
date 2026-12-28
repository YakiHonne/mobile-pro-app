import 'package:flutter/material.dart';

import '../../../models/creator_community_data.dart';
import '../../../utils/utils.dart';
import '../../widgets/data_providers.dart';
import '../../widgets/profile_picture.dart';
import 'community_common.dart';

/// A sliver, because hundreds of subscribers can be waiting.
class CommunityPeople extends StatelessWidget {
  const CommunityPeople({
    super.key,
    required this.title,
    required this.people,
    required this.detail,
  });

  final String title;
  final List<CommunityPerson> people;
  final String Function(CommunityPerson person) detail;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) return const SliverToBoxAdapter();
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: CommunitySectionLabel(title)),
        DecoratedSliver(
          decoration: communityRowsDecoration(context),
          sliver: SliverList.separated(
            itemCount: people.length,
            separatorBuilder: (context, _) => communityRowDivider(context),
            itemBuilder: (context, index) =>
                _PersonRow(people[index].pubkey, detail(people[index])),
          ),
        ),
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow(this.pubkey, this.detail);

  final String pubkey;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: kCommunityRowPadding,
      child: Row(
        spacing: kDefaultPadding / 2,
        children: [
          Expanded(
            child: MetadataProvider(
              pubkey: pubkey,
              child: (metadata, _) => Row(
                spacing: kDefaultPadding / 2,
                children: [
                  ProfilePicture2(
                    size: 32,
                    image: metadata.picture,
                    pubkey: pubkey,
                    padding: 0,
                    strokeWidth: 0,
                    strokeColor: kTransparent,
                    onClicked: () {},
                  ),
                  Expanded(
                    child: Text(
                      metadata.getName(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kDefaultPadding * 8),
            child: Text(
              detail,
              textAlign: TextAlign.end,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.highlightColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
