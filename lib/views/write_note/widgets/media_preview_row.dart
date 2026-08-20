import 'package:extended_image/extended_image.dart' hide MediaType;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mention_tag_text_field/mention_tag_text_field.dart';

import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class NoteMediaPreviewRow extends StatelessWidget {
  const NoteMediaPreviewRow({
    super.key,
    required this.medias,
    required this.controller,
    required this.onRemove,
  });

  final List<String> medias;
  final MentionTagTextEditingController controller;
  final void Function(int) onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: medias.length,
        separatorBuilder: (_, _) => const SizedBox(width: kDefaultPadding / 2),
        itemBuilder: (context, i) => AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(kDefaultPadding / 2),
                child: ExtendedImage.network(
                  medias[i],
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.cover,
                  cache: true,
                ),
              ),
              Positioned(
                top: kDefaultPadding / 4,
                right: kDefaultPadding / 4,
                child: GestureDetector(
                  onTap: () => onRemove(i),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(kDefaultPadding / 4),
                    child: const AppIcon(
                      LucideIcons.x,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
