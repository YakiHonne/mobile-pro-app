import '../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../logic/ask_ai_cubit/ask_ai_cubit.dart';
import 'widgets/chat_sheet.dart';
import 'widgets/diff_sheet.dart';

Future<void> showAskAi(
  BuildContext context,
  AskAiCubit cubit, {
  String? prefill,
}) {
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: _AskAiBody(prefill: prefill),
    ),
  ).whenComplete(cubit.cancelPending);
}

class _AskAiBody extends StatefulWidget {
  const _AskAiBody({this.prefill});
  final String? prefill;

  @override
  State<_AskAiBody> createState() => _AskAiBodyState();
}

class _AskAiBodyState extends State<_AskAiBody> {
  late final TextEditingController _controller;
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.prefill ?? '');
    if (widget.prefill != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focusNode.requestFocus();
        _controller.selection = TextSelection.collapsed(
          offset: _controller.text.length,
        );
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AskAiCubit, AskAiState>(
      buildWhen: (p, c) => p.view != c.view,
      builder: (_, state) => state.view == AskAiView.diff
          ? const AiDiffSheet()
          : AiChatSheet(controller: _controller, focusNode: _focusNode),
    );
  }
}
