import 'package:flutter/material.dart';

import '../../../../utils/utils.dart';
import '../../../widgets/adaptive_modal.dart';
import '../../../widgets/modal_sheet_container.dart';
import '../community_common.dart';

Future<bool> showRelaySignInSheet(BuildContext context, String host) async =>
    await showAdaptiveModal<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: kTransparent,
      builder: (_) => ModalSheetContainer(child: _RelaySignInSheet(host)),
    ) ??
    false;

class _RelaySignInSheet extends StatelessWidget {
  const _RelaySignInSheet(this.host);

  final String host;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = communityPrimaryButtonStyle(
      context,
    ).copyWith(minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)));
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(kDefaultPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: kDefaultPadding / 2,
          children: [
            Text(
              context.t.cm_sign_in_title(relay: host),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              context.t.cm_sign_in_desc,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.highlightColor,
              ),
            ),
            const SizedBox(height: kDefaultPadding / 4),
            Row(
              spacing: kDefaultPadding / 2,
              children: [
                Expanded(
                  child: TextButton(
                    style: primary.copyWith(
                      backgroundColor: WidgetStatePropertyAll(theme.cardColor),
                      foregroundColor: WidgetStatePropertyAll(
                        theme.primaryColorDark,
                      ),
                      side: WidgetStatePropertyAll(
                        BorderSide(color: theme.dividerColor, width: 0.5),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(
                      context.t.cm_not_now,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    style: primary,
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(
                      context.t.cm_sign_in,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
