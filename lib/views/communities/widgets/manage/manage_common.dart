import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../../../logic/manage_community_cubit/manage_community_cubit.dart';
import '../../../../utils/bot_toast_util.dart';
import '../../../../utils/utils.dart';
import '../../../widgets/response_snackbar.dart';
import '../community_common.dart';

/// The glass tab bar has this much empty space above and below it.
const double kManageTabsOverlap = 16;

void showManageResult(
  BuildContext context,
  ManageResult result, {
  required String success,
}) {
  switch (result) {
    case ManageResult.done:
      BotToastUtils.showSuccess(success);
    case ManageResult.refused:
      BotToastUtils.showError(context.t.cm_refused);
    case ManageResult.signInNeeded:
      BotToastUtils.showError(context.t.cm_sign_in_needed);
    case ManageResult.notSigned:
      BotToastUtils.showError(context.t.cm_action_failed);
    case ManageResult.noAnswer:
      BotToastUtils.showError(context.t.cm_no_answer);
    case ManageResult.notAllowed:
      BotToastUtils.showError(context.t.cm_not_allowed);
    case ManageResult.alreadyMember:
      BotToastUtils.showWarning(context.t.cm_already_member);
    case ManageResult.notLoaded:
      BotToastUtils.showError(context.t.cm_load_failed);
    case ManageResult.plansUnknown:
      BotToastUtils.showError(context.t.cm_plans_unknown);
    // Both ask the user something instead.
    case ManageResult.confirmPublic || ManageResult.stillInPlans:
      break;
  }
}

Future<bool> confirmManageAction(
  BuildContext context, {
  required String title,
  required String description,
  required String button,
  bool isDestructive = false,
}) async {
  var isConfirmed = false;
  await showCupertinoCustomDialogue(
    context: context,
    title: title,
    description: description,
    // Without these the dialog cuts both off after one line.
    setTitleMaxLine: true,
    setDescriptionMaxLine: true,
    buttonText: button,
    buttonTextColor: isDestructive ? kRed : Theme.of(context).primaryColorDark,
    onClicked: () {
      isConfirmed = true;
      Navigator.of(context, rootNavigator: true).pop();
    },
  );
  return isConfirmed && context.mounted;
}

class ManageButton extends StatelessWidget {
  const ManageButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.onPressed,
  });

  final String label;
  final bool isLoading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    style: communityPrimaryButtonStyle(
      context,
    ).copyWith(minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48))),
    onPressed: isLoading ? null : onPressed,
    child: isLoading
        ? SpinKitCircle(color: Theme.of(context).primaryColorDark, size: 20)
        : Text(label),
  );
}

class ManageHeading extends StatelessWidget {
  const ManageHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: kDefaultPadding,
      bottom: kDefaultPadding / 2,
    ),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

/// A bold title with its icon, and an explanation under it.
class ManageLabel extends StatelessWidget {
  const ManageLabel({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          spacing: 8,
          children: [
            Icon(icon, size: 16, color: theme.primaryColorDark),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        Text(
          description,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.highlightColor,
          ),
        ),
      ],
    );
  }
}

class ManageCard extends StatelessWidget {
  const ManageCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: communityRowsDecoration(context, isFilled: true),
    child: child,
  );
}

/// In place of a tab while the relay has not described the community.
class ManagePlaceholder extends StatelessWidget {
  const ManagePlaceholder({
    super.key,
    required this.status,
    required this.message,
    required this.onRetry,
  });

  final ManageStatus status;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => status == ManageStatus.loading
      ? SpinKitCircle(color: Theme.of(context).primaryColorDark, size: 24)
      : CommunityRetryCard(message: message, onRetry: onRetry);
}
