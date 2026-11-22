import 'package:flutter/material.dart';
import '../../../utils/desktop_platform.dart';
import 'package:flutter/services.dart';

import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../widgets/response_snackbar.dart';

class ContentBadge extends StatelessWidget {
  const ContentBadge({super.key, required this.label, required this.primary});
  final String label;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 4,
        vertical: kDefaultPadding / 4 - 3,
      ),
      decoration: BoxDecoration(
        color: primary
            ? theme.primaryColor.withValues(alpha: 0.12)
            : theme.highlightColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(kDefaultPadding / 4),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: isDesktopPlatform
              ? theme.primaryColorDark
              : (primary ? theme.primaryColor : theme.highlightColor),
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

String formatContentDate(DateTime dt) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
}

Future<void> copyToClipboard(
  BuildContext context,
  String text,
  String toast,
) async {
  if (!isDesktopPlatform) {
    Clipboard.setData(ClipboardData(text: text));
    BotToastUtils.showSuccess(toast);
    return;
  }
  final error = context.t.somethingWentWrong;
  try {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) BotToastUtils.showSuccess(toast);
  } catch (_) {
    if (context.mounted) BotToastUtils.showError(error);
  }
}

void confirmContentDelete({
  required BuildContext context,
  required String title,
  required String desc,
  required Future<void> Function() onDelete,
}) {
  showCupertinoDeletionDialogue(
    context: context,
    title: title,
    description: desc,
    buttonText: context.t.delete,
    onDelete: () {
      Navigator.of(context, rootNavigator: true).pop();
      onDelete();
    },
  );
}
