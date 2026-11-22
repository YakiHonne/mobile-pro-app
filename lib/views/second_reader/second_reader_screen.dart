import '../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../logic/second_reader_cubit/second_reader_cubit.dart';
import '../../utils/utils.dart';
import '../widgets/modal_sheet_container.dart';
import 'widgets/active_view.dart';
import 'widgets/picker_view.dart';

Future<void> showSecondReader(
  BuildContext context,
  String content, {
  required void Function(String prefill) onFixWithAi,
  String? owner,
  bool Function()? isEditorActive,
  @visibleForTesting SecondReaderCubit Function()? createCubit,
}) {
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _SecondReaderSheet(
      content: content,
      onFixWithAi: onFixWithAi,
      owner: owner,
      isEditorActive: isEditorActive,
      createCubit: createCubit,
    ),
  );
}

class _SecondReaderSheet extends StatefulWidget {
  const _SecondReaderSheet({
    required this.content,
    required this.onFixWithAi,
    this.owner,
    this.isEditorActive,
    this.createCubit,
  });
  final String content;
  final void Function(String prefill) onFixWithAi;
  final String? owner;
  final bool Function()? isEditorActive;
  final SecondReaderCubit Function()? createCubit;

  @override
  State<_SecondReaderSheet> createState() => _SecondReaderSheetState();
}

class _SecondReaderSheetState extends State<_SecondReaderSheet> {
  late final SecondReaderCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit =
        widget.createCubit?.call() ??
        SecondReaderCubit(
          owner: widget.owner,
          isEditorActive: widget.isEditorActive,
        );
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: ReadableColumn(
        alignment: Alignment.bottomCenter,
        child: ModalSheetContainer(
          child: DraggableScrollableSheet(
            initialChildSize: DesktopModalSurface.contains(context) ? 1 : 0.7,
            minChildSize: DesktopModalSurface.contains(context) ? 1 : 0.4,
            maxChildSize: DesktopModalSurface.contains(context) ? 1 : 0.95,
            expand: false,
            builder: (context, scrollController) =>
                BlocBuilder<SecondReaderCubit, SecondReaderState>(
                  buildWhen: (p, c) => p.view != c.view,
                  builder: (_, state) => Column(
                    children: [
                      Expanded(
                        child: state.view == SecondReaderView.picker
                            ? SecondReaderPickerView(
                                content: widget.content,
                                scrollController: scrollController,
                              )
                            : SecondReaderActiveView(
                                content: widget.content,
                                onFixWithAi: widget.onFixWithAi,
                                scrollController: scrollController,
                              ),
                      ),
                    ],
                  ),
                ),
          ),
        ),
      ),
    );
  }
}
