import '../../utils/theme/no_hover_theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yaki_pro/utils/theme/custom/buttons_theme.dart';
import 'package:yaki_pro/views/widgets/custom_icon_buttons.dart';
import 'package:yaki_pro/views/widgets/dotted_container.dart';

import '../../../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../../../utils/utils.dart';

// ponytail: plain Text in a GestureDetector, not TextButton — the theme's
// TextButtonThemeData and solidTextButtonStyle paint fills through separate
// ButtonStyle slots, so no style override reliably left the button unpainted.
// No fill here means the dialog's own background shows through exactly.
Widget _dialogAction({
  required BuildContext context,
  required String label,
  required VoidCallback onTap,
  Color? textColor,
  bool isDestructive = true,
}) {
  if (isDesktopPlatform) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = textColor == null
        ? (dark ? Colors.white : Colors.black)
        : !isDestructive
        ? textColor
        : (dark ? const Color(0xffffb4ab) : const Color(0xffa01818));
    return TextButton(
      onPressed: onTap,
      style:
          TextButton.styleFrom(
                foregroundColor: foreground,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              )
              .copyWith(
                overlayColor: noHoverOverlay(
                  Theme.of(context).colorScheme.onSurface,
                ),
              )
              .copyWith(
                backgroundBuilder: (context, states, child) => DecoratedBox(
                  decoration: BoxDecoration(
                    border: states.contains(WidgetState.focused)
                        ? Border.all(color: foreground, width: 2)
                        : null,
                  ),
                  child: child,
                ),
              ),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: textColor ?? Theme.of(context).primaryColorDark,
        ),
      ),
    ),
  );
}

void showCupertinoAccountDeletedDialogue({
  required BuildContext context,
  required Function() onClicked,
}) {
  showCupertinoDialog(
    context: context,
    builder: (alertContext) => CupertinoAlertDialog(
      title: Text(
        context.t.warning.capitalizeFirst(),
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [Text(context.t.accountDeleted, textAlign: TextAlign.center)],
      ),
      actions: [
        _dialogAction(
          context: alertContext,
          label: context.t.ok,
          textColor: kRed,
          onTap: onClicked,
        ),
      ],
    ),
  );
}

void showCupertinoDeletionDialogue({
  required BuildContext context,
  required String title,
  required String description,
  required String buttonText,
  required Function() onDelete,
  bool? setMaxLine,
  String? toBeCopied,
}) {
  showCupertinoDialog(
    context: context,
    builder: (alertContext) {
      return CupertinoAlertDialog(
        title: Text(
          title,
          textAlign: TextAlign.center,
          maxLines: setMaxLine != null ? 3 : (isDesktopPlatform ? 100 : null),
          overflow: TextOverflow.ellipsis,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(description, textAlign: TextAlign.center),
            if (toBeCopied != null) ...[
              const SizedBox(height: kDefaultPadding / 2),
              _dotterContainer(context, toBeCopied),
              const SizedBox(height: kDefaultPadding / 2),
              Text(
                context.t.deleteWalletConfirmation.capitalizeFirst(),
                style: Theme.of(context).textTheme.labelSmall!.copyWith(
                  color: Theme.of(context).primaryColor,
                ),
              ),
            ],
          ],
        ),
        actions: [
          _dialogAction(
            context: alertContext,
            label: buttonText,
            textColor: kRed,
            onTap: () {
              Navigator.pop(alertContext);
              onDelete();
            },
          ),
          _dialogAction(
            context: alertContext,
            label: context.t.cancel.capitalizeFirst(),
            onTap: () => Navigator.pop(alertContext),
          ),
        ],
      );
    },
  );
}

DottedBorder _dotterContainer(BuildContext context, String toBeCopied) {
  return DottedBorder(
    color: Theme.of(context).primaryColorDark,
    strokeCap: StrokeCap.round,
    borderType: BorderType.rRect,
    radius: const Radius.circular(kDefaultPadding / 2),
    padding: const EdgeInsets.only(left: kDefaultPadding / 4),
    dashPattern: const [4],
    child: Row(
      children: [
        Expanded(
          child: Text(toBeCopied, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        CustomIconButton(
          onClicked: () {
            Clipboard.setData(ClipboardData(text: toBeCopied));

            BotToastUtils.showSuccess(context.t.nwcCopied.capitalize());
          },
          icon: FeatureIcons.copy,
          size: 15,
          backgroundColor: kTransparent,
        ),
      ],
    ),
  );
}

Future<void> showCupertinoCustomDialogue({
  required BuildContext context,
  required String title,
  required String description,
  required String buttonText,
  required Color buttonTextColor,
  required Function() onClicked,
  bool? setTitleMaxLine,
  bool? setDescriptionMaxLine,
  bool useRootNavigator = true,
  bool isDestructive = true,
}) async {
  return showCupertinoDialog(
    context: context,
    useRootNavigator: useRootNavigator,
    builder: (alertContext) {
      return CupertinoAlertDialog(
        title: Text(
          title,
          textAlign: TextAlign.center,
          maxLines: setTitleMaxLine != null
              ? 3
              : (isDesktopPlatform ? 100 : null),
          overflow: TextOverflow.ellipsis,
        ),
        content: Text(
          description,
          textAlign: TextAlign.center,
          maxLines: setDescriptionMaxLine != null ? 20 : null,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          _dialogAction(
            context: alertContext,
            label: buttonText,
            textColor: buttonTextColor,
            isDestructive: isDestructive,
            onTap: onClicked,
          ),
          _dialogAction(
            context: alertContext,
            label: context.t.cancel.capitalizeFirst(),
            onTap: () {
              if (alertContext.mounted) {
                Navigator.pop(alertContext);
              }
            },
          ),
        ],
      );
    },
  );
}

void showAccountDeletionDialogue({
  required BuildContext context,
  required Function() onDelete,
}) {
  showCupertinoDialog(
    context: context,
    builder: (alertContext) =>
        _AccountDeletionDialog(parentContext: context, onDelete: onDelete),
  );
}

/// Owns the confirmation controller so it is disposed with the dialog, after
/// the exit transition rather than when the route is popped.
class _AccountDeletionDialog extends StatefulWidget {
  const _AccountDeletionDialog({
    required this.parentContext,
    required this.onDelete,
  });

  final BuildContext parentContext;
  final Function() onDelete;

  @override
  State<_AccountDeletionDialog> createState() => _AccountDeletionDialogState();
}

class _AccountDeletionDialogState extends State<_AccountDeletionDialog> {
  final _confirm = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: Text(
        widget.parentContext.t.deleteAccount.capitalizeFirst(),
        textAlign: TextAlign.center,
      ),
      content: _deleteColumn(widget.parentContext, _formKey, _confirm),
      actions: [
        _deleteButton(_formKey, widget.onDelete, context),
        _cancelButton(context),
      ],
    );
  }
}

Widget _cancelButton(BuildContext context) {
  return _dialogAction(
    context: context,
    label: context.t.cancel.capitalizeFirst(),
    onTap: () => Navigator.pop(context),
  );
}

Widget _deleteButton(
  GlobalKey<FormState> formKey,
  Function() onDelete,
  BuildContext context,
) {
  return _dialogAction(
    context: context,
    label: context.t.delete.capitalizeFirst(),
    textColor: kRed,
    onTap: () {
      if (formKey.currentState!.validate()) {
        onDelete.call();
      }
    },
  );
}

Column _deleteColumn(
  BuildContext context,
  GlobalKey<FormState> formKey,
  TextEditingController confirm,
) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        context.t.deleteAccountDesc.capitalizeFirst(),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: kDefaultPadding),
      Form(
        key: formKey,
        child: Material(
          type: MaterialType.transparency,
          child: TextFormField(
            controller: confirm,
            decoration: InputDecoration(hintText: context.t.typeDelete),
            validator: (value) {
              if (value == null || value.isEmpty || value != 'DELETE') {
                return context.t.invalidInput;
              }

              return null;
            },
          ),
        ),
      ),
    ],
  );
}

void showDeletedAccountDialogue({required BuildContext context}) {
  showDialog(
    context: context,
    builder: (_) {
      return AlertDialog(
        title: Text(
          context.t.deleteAccount.capitalizeFirst(),
          textAlign: TextAlign.center,
        ),
        titleTextStyle: Theme.of(
          context,
        ).textTheme.titleLarge!.copyWith(fontWeight: FontWeight.w800),
        content: Text(
          context.t.deleteAccountMessage.capitalizeFirst(),
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            style: TbuttonsTheme.solidTextButtonStyle(
              Theme.of(context).colorScheme.surfaceContainerHigh,
            ),
            child: Text(
              context.t.exit.capitalizeFirst(),
              style: TextStyle(color: Theme.of(context).primaryColorDark),
            ),
          ),
        ],
      );
    },
  );
}
