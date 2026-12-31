import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/subscription_cubit/subscription_cubit.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../pricing/widgets/plain_text_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/response_snackbar.dart';

/// Restores the store purchases of the signed-in account and says how it went.
/// A restore that lifts the block removes the blocked screen by itself.
class RestorePurchasesButton extends StatelessWidget {
  const RestorePurchasesButton({super.key, this.isPlain = false});

  /// Text only, for the blocked screen, where the plans come first.
  final bool isPlain;

  Future<void> _restore(BuildContext context) async {
    final outcome = await subscriptionCubit.restorePurchases();
    if (!context.mounted) return;
    switch (outcome) {
      case RestoreOutcome.restored:
      case RestoreOutcome.busy:
        break;
      case RestoreOutcome.alreadyActive:
        BotToastUtils.showSuccess(context.t.pricing_restore_already_active);
      case RestoreOutcome.ownedByOtherAccount:
        BotToastUtils.showError(context.t.pricing_restore_other_account);
      case RestoreOutcome.pending:
        BotToastUtils.showInformation(context.t.pricing_restore_pending);
      case RestoreOutcome.nothingFound:
        BotToastUtils.showError(context.t.pricing_restore_nothing);
      case RestoreOutcome.checkFailed:
        await _offerRetry(context, context.t.pricing_restore_check_failed);
      case RestoreOutcome.failed:
        await _offerRetry(context, context.t.pricing_error_restore_failed);
    }
  }

  Future<void> _offerRetry(BuildContext context, String reason) =>
      showCupertinoCustomDialogue(
        context: context,
        title: context.t.pricing_restore_purchases,
        description: reason,
        setDescriptionMaxLine: true,
        buttonText: context.t.checkout_retry,
        buttonTextColor: Theme.of(context).primaryColor,
        onClicked: () {
          Navigator.of(context, rootNavigator: true).pop();
          _restore(context);
        },
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<SubscriptionCubit, SubscriptionState>(
      bloc: subscriptionCubit,
      buildWhen: (prev, next) =>
          prev.restoringPurchases != next.restoringPurchases,
      builder: (context, state) {
        final onPressed = state.restoringPurchases
            ? null
            : () => _restore(context);
        if (isPlain) {
          return Center(
            child: state.restoringPurchases
                ? SizedBox(
                    height: 44,
                    child: SpinKitCircle(color: theme.primaryColor, size: 20),
                  )
                : PlainTextButton(
                    label: context.t.pricing_restore_purchases,
                    onPressed: onPressed,
                  ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onPressed,
              icon: state.restoringPurchases
                  ? SpinKitCircle(color: theme.primaryColor, size: 14)
                  : const AppIcon(LucideIcons.rotateCcw, size: 18),
              label: Text(context.t.pricing_restore_purchases),
            ),
          ),
        );
      },
    );
  }
}
