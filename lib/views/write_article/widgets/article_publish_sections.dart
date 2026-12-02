import 'package:extended_image/extended_image.dart' hide MediaType;
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../utils/theme/glass_settings.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class PublishSectionLabel extends StatelessWidget {
  const PublishSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}

class PublishSection extends StatelessWidget {
  const PublishSection({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: kDefaultPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PublishSectionLabel(label),
          const SizedBox(height: kDefaultPadding / 2),
          child,
        ],
      ),
    );
  }
}

InputDecoration publishInputDecoration(
  BuildContext context,
  String hintText, {
  bool isDense = false,
}) {
  return InputDecoration(
    hintText: hintText,
    isDense: isDense,
    contentPadding: const EdgeInsets.all(kDefaultPadding / 2),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(kDefaultPadding / 2),
      borderSide: BorderSide(color: Theme.of(context).dividerColor),
    ),
  );
}

class PublishOptionsCard extends StatelessWidget {
  const PublishOptionsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        border: Border.all(color: theme.dividerColor),
      ),
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding / 2),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) Divider(height: 1, color: theme.dividerColor),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

class PublishToggleRow extends StatelessWidget {
  const PublishToggleRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListTile(
      title: Text(title, style: theme.textTheme.bodyMedium),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.highlightColor,
              ),
            ),
      contentPadding: EdgeInsets.zero,
      onTap: onChanged,
      trailing: GlassSwitch(
        value: value,
        onChanged: (_) => onChanged(),
        useOwnLayer: true,
        settings: GlassSettings.glassSwitch(context),
        activeColor: theme.primaryColor,
      ),
    );
  }
}

class PublishCoverPicker extends StatelessWidget {
  const PublishCoverPicker({
    super.key,
    required this.url,
    required this.onPick,
    required this.onRemove,
  });

  final String url;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  static const double _height = 140;

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) {
      final theme = Theme.of(context);
      return GestureDetector(
        onTap: onPick,
        child: CustomPaint(
          painter: _DashedBorderPainter(color: theme.dividerColor),
          child: SizedBox(
            width: double.infinity,
            height: _height,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    LucideIcons.imagePlus,
                    size: 22,
                    color: theme.highlightColor,
                  ),
                  const SizedBox(height: kDefaultPadding / 4),
                  Text(
                    t.publish_modal_cover_upload,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          child: ExtendedImage.network(
            url,
            width: double.infinity,
            height: _height,
            fit: BoxFit.cover,
            cache: true,
          ),
        ),
        Positioned(
          top: kDefaultPadding / 4,
          right: kDefaultPadding / 4,
          child: Row(
            children: [
              _ActionChip(label: t.publish_modal_cover_change, onTap: onPick),
              const SizedBox(width: kDefaultPadding / 4),
              _ActionChip(label: t.publish_modal_cover_remove, onTap: onRemove),
            ],
          ),
        ),
      ],
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = kDefaultPadding / 2;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    const dashWidth = 6.0;
    const dashGap = 4.0;
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0, metric.length)),
          paint,
        );
        distance = next + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldPainter) =>
      oldPainter.color != color;
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding / 2,
          vertical: kDefaultPadding / 4,
        ),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(kDefaultPadding),
        ),
        child: Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 11),
        ),
      ),
    );
  }
}
