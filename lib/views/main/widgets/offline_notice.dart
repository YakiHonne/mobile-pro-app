import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../login/widgets/login_failure_notice.dart';
import '../../widgets/app_icon.dart';

/// Shown on the home screen while our server has not answered for the account.
class OfflineNotice extends StatefulWidget {
  const OfflineNotice({super.key});

  @override
  State<OfflineNotice> createState() => _OfflineNoticeState();
}

class _OfflineNoticeState extends State<OfflineNotice> {
  bool _isTrying = false;

  Future<void> _retry() async {
    setState(() => _isTrying = true);
    final failure = await yakiProAuthCubit.reconnect(isUserAsked: true);
    if (failure != null) {
      BotToastUtils.showError(loginFailureMessage(t, failure));
    }
    if (mounted) setState(() => _isTrying = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<YakiProAuthCubit, YakiProAuthState>(
      bloc: yakiProAuthCubit,
      buildWhen: (prev, curr) => prev.isOffline != curr.isOffline,
      builder: (context, state) {
        if (!state.isOffline) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
          decoration: BoxDecoration(
            color: theme.cardColor,
            border: Border.all(color: theme.dividerColor),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              AppIcon(
                LucideIcons.cloudOff,
                size: 18,
                color: theme.highlightColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    context.t.offline_notice,
                    style: theme.textTheme.labelMedium?.copyWith(height: 1.4),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _isTrying ? null : _retry,
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: 44,
                      minWidth: 72,
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: _isTrying
                        ? SpinKitCircle(color: theme.primaryColor, size: 18)
                        : Text(
                            context.t.storage_failure_retry,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.primaryColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
