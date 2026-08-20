import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

enum PomStepState { pending, running, done, failed }

class PomStepRow {
  const PomStepRow({required this.label, required this.state});

  final String label;
  final PomStepState state;
}

/// Registration progress: one row per phase, operators listed individually so a
/// partial failure is visible rather than hidden behind a single spinner.
class PomSetupStepper extends StatelessWidget {
  const PomSetupStepper({super.key, required this.steps});

  final List<PomStepRow> steps;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: steps
          .map(
            (step) => Padding(
              padding: const EdgeInsets.only(bottom: kDefaultPadding / 2),
              child: _StepRow(step: step),
            ),
          )
          .toList(),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step});

  final PomStepRow step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final (Widget icon, Color color) = switch (step.state) {
      PomStepState.done => (
        AppIcon(
          LucideIcons.circleCheck,
          size: 18,
          color: theme.primaryColor,
          key: const ValueKey('done'),
        ),
        theme.textTheme.bodyMedium!.color!,
      ),
      PomStepState.running => (
        SpinKitCircle(
          color: theme.primaryColor,
          size: 18,
          key: const ValueKey('running'),
        ),
        theme.textTheme.bodyMedium!.color!,
      ),
      PomStepState.failed => (
        const AppIcon(
          LucideIcons.circleX,
          size: 18,
          color: kRed,
          key: ValueKey('failed'),
        ),
        kRed,
      ),
      PomStepState.pending => (
        AppIcon(
          LucideIcons.circle,
          size: 18,
          color: theme.highlightColor,
          key: const ValueKey('pending'),
        ),
        theme.highlightColor,
      ),
    };

    return Row(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: icon,
        ),
        const SizedBox(width: kDefaultPadding / 1.5),
        Expanded(
          child: Text(
            step.label,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: color,
              fontWeight: step.state == PomStepState.running
                  ? FontWeight.w600
                  : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}
