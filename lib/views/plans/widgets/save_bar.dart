import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../../utils/utils.dart';

/// Height of the floating save bar.
const kPlansSaveBarHeight = 56.0;

class PlansSaveBar extends StatelessWidget {
  const PlansSaveBar({super.key, required this.isBusy, required this.onSave});
  final bool isBusy;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding / 2),
      child: TextButton(
        onPressed: isBusy ? null : onSave,
        child: isBusy
            ? SpinKitCircle(color: theme.primaryColor, size: 18)
            : Text(
                context.t.plans_save,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.primaryColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    );
  }
}
