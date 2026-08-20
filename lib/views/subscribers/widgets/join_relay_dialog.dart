import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/subscribers_cubit/subscribers_cubit.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class JoinRelayDialog extends StatefulWidget {
  const JoinRelayDialog({super.key, required this.relayUrl});
  final String relayUrl;

  @override
  State<JoinRelayDialog> createState() => _JoinRelayDialogState();
}

class _JoinRelayDialogState extends State<JoinRelayDialog> {
  final _ctrl = TextEditingController();
  bool _joining = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _ctrl.text.trim();
    if (code.isEmpty) return;
    final cubit = context.read<SubscribersCubit>();
    final failed = context.t.relays_join_failed;
    setState(() => _joining = true);
    final ok = await cubit.joinRelay(widget.relayUrl, code);
    if (mounted) {
      setState(() => _joining = false);
      Navigator.pop(context, ok);
      if (!ok) BotToastUtils.showError(failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        kDefaultPadding,
        kDefaultPadding,
        kDefaultPadding,
        kDefaultPadding + bottomInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.t.relays_join_title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const AppIcon(LucideIcons.x),
              ),
            ],
          ),
          const SizedBox(height: kDefaultPadding / 4),
          Text(
            context.t.relays_join_desc,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
          ),
          const SizedBox(height: kDefaultPadding),
          TextField(
            controller: _ctrl,
            autofocus: true,
            decoration: InputDecoration(
              hintText: context.t.relays_invite_code,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
                borderSide: BorderSide(color: theme.dividerColor),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding / 2 + 4,
                vertical: kDefaultPadding / 2 + 2,
              ),
            ),
          ),
          const SizedBox(height: kDefaultPadding),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: _joining ? null : _join,
              child: _joining
                  ? SpinKitCircle(color: kWhite, size: 18)
                  : Text(context.t.relays_join_btn),
            ),
          ),
        ],
      ),
    );
  }
}
