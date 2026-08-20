import 'package:flutter/material.dart';
import 'package:nostr_core_enhanced/models/models.dart';

import '../../../utils/utils.dart';
import '../../widgets/profile_picture.dart';

class MentionSuggestionList extends StatelessWidget {
  const MentionSuggestionList({
    super.key,
    required this.suggestions,
    required this.onSelect,
  });

  final List<Metadata> suggestions;
  final void Function(Metadata) onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 220),
      child: Container(
        color: theme.scaffoldBackgroundColor,
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.symmetric(
            horizontal: kDefaultPadding / 2,
            vertical: kDefaultPadding / 4,
          ),
          itemCount: suggestions.length,
          separatorBuilder: (_, _) =>
              const SizedBox(height: kDefaultPadding / 2),
          itemBuilder: (context, i) {
            final meta = suggestions[i];
            return GestureDetector(
              onTap: () => onSelect(meta),
              behavior: HitTestBehavior.translucent,
              child: Row(
                children: [
                  ProfilePicture3(
                    size: 38,
                    pubkey: meta.pubkey,
                    image: meta.picture,
                    padding: 0,
                    strokeWidth: 0,
                    strokeColor: Colors.transparent,
                    onClicked: () => onSelect(meta),
                  ),
                  const SizedBox(width: kDefaultPadding / 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meta.getName(),
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (meta.nip05.isNotEmpty)
                          Text(
                            meta.nip05,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.highlightColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
