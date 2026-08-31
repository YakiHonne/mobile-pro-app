import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

/// Tinted, bracket-cornered box that marks premium (nip63) content, ported
/// from the mobile-app sibling project's `PremiumContainer`.
class PremiumContainer extends StatelessWidget {
  const PremiumContainer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _CornerBracketsPainter(
        color: kPremiumColor.withValues(alpha: 0.55),
      ),
      child: child,
    );
  }
}

class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key, this.large = false});

  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? kDefaultPadding / 2 : 6,
        vertical: large ? kDefaultPadding / 4 : 3,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kDefaultPadding),
        color: kPremiumColor.withValues(alpha: large ? 0.18 : 0.1),
        border: Border.all(
          color: kPremiumColor.withValues(alpha: large ? 0.9 : 0.4),
          width: large ? 1 : 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: kDefaultPadding / 4,
        children: [
          AppIcon(
            FeatureIcons.crown,
            size: large ? 15 : 12,
            color: kPremiumColor,
          ),
          Text(
            context.t.content_premium,
            style:
                (large
                        ? Theme.of(context).textTheme.labelMedium
                        : Theme.of(context).textTheme.labelSmall)
                    ?.copyWith(
                      color: Theme.of(context).textTheme.bodyMedium?.color,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
          ),
        ],
      ),
    );
  }
}

/// Draws an L-shaped mark at the top-left and bottom-right corners only.
class _CornerBracketsPainter extends CustomPainter {
  const _CornerBracketsPainter({required this.color});

  final Color color;

  static const _radius = kDefaultPadding / 2 + 2;

  @override
  void paint(Canvas canvas, Size size) {
    final armX = size.width * 0.55;
    final armY = size.height * 0.55;

    void drawArm(Path path, Offset from, Offset to) {
      canvas.drawPath(
        path,
        Paint()
          ..strokeWidth = 1.25
          ..style = PaintingStyle.stroke
          ..shader = ui.Gradient.linear(from, to, [
            color,
            color.withValues(alpha: 0),
          ]),
      );
    }

    drawArm(
      Path()
        ..moveTo(0, _radius)
        ..arcToPoint(
          const Offset(_radius, 0),
          radius: const Radius.circular(_radius),
        )
        ..lineTo(armX, 0),
      Offset.zero,
      Offset(armX, 0),
    );
    drawArm(
      Path()
        ..moveTo(0, _radius)
        ..lineTo(0, armY),
      Offset.zero,
      Offset(0, armY),
    );

    drawArm(
      Path()
        ..moveTo(size.width, size.height - _radius)
        ..arcToPoint(
          Offset(size.width - _radius, size.height),
          radius: const Radius.circular(_radius),
        )
        ..lineTo(size.width - armX, size.height),
      Offset(size.width, size.height),
      Offset(size.width - armX, size.height),
    );
    drawArm(
      Path()
        ..moveTo(size.width, size.height - _radius)
        ..lineTo(size.width, size.height - armY),
      Offset(size.width, size.height),
      Offset(size.width, size.height - armY),
    );
  }

  @override
  bool shouldRepaint(_CornerBracketsPainter oldDelegate) =>
      oldDelegate.color != color;
}
