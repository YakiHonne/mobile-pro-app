import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../logic/bot_utils_loading_progress_cubit/bot_utils_loading_progress_cubit.dart';
import '../views/widgets/fluid_toast.dart';
import 'utils.dart';

class BotToastUtils {
  static int toastDuration = 3;

  static void showError(String message) {
    FluidToast.show(
      message: message,
      type: FluidToastType.error,
      duration: Duration(seconds: toastDuration),
    );
  }

  static void showInformation(String message) {
    FluidToast.show(
      message: message,
      type: FluidToastType.info,
      duration: Duration(seconds: toastDuration),
    );
  }

  static void showSuccess(String message) {
    FluidToast.show(
      message: message,
      type: FluidToastType.success,
      duration: Duration(seconds: toastDuration),
    );
  }

  static void showWarning(String message) {
    FluidToast.show(
      message: message,
      type: FluidToastType.warning,
      duration: Duration(seconds: toastDuration),
    );
  }

  static CancelFunc showLoading() {
    final ctx = gc;

    return BotToast.showCustomLoading(
      align: Alignment.center,
      onClose: () {
        botUtilsLoadingProgressCubit.emitStatus('');
      },
      toastBuilder: (cancelFunc) {
        return BlocProvider.value(
          value: botUtilsLoadingProgressCubit,
          child:
              BlocBuilder<
                BotUtilsLoadingProgressCubit,
                BotUtilsLoadingProgressState
              >(
                builder: (context, state) {
                  return UnconstrainedBox(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      constraints: BoxConstraints(
                        minHeight: 70,
                        maxHeight: state.status.isEmpty ? 70 : 120,
                        minWidth: 70,
                        maxWidth: state.status.isEmpty ? 70 : 120,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).cardColor,
                        borderRadius: BorderRadius.circular(
                          kDefaultPadding / 2,
                        ),
                        border: Border.all(
                          color: Theme.of(ctx).dividerColor,
                          width: 0.5,
                        ),
                      ),
                      padding: const EdgeInsets.all(kDefaultPadding / 2),
                      child: Center(
                        child: ClipRect(
                          child: SingleChildScrollView(
                            physics: const NeverScrollableScrollPhysics(),
                            child: Column(
                              spacing: kDefaultPadding / 4,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SpinKitCircle(
                                  color: Theme.of(ctx).primaryColor,
                                  size: 25,
                                ),
                                if (state.status.isNotEmpty)
                                  Text(
                                    state.status,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge!
                                        .copyWith(
                                          color: Theme.of(
                                            context,
                                          ).highlightColor,
                                        ),
                                    textAlign: TextAlign.center,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
        );
      },
    );
  }
}
