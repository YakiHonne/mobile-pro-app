import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

/// Recreates account-owned routes on each actual signer transition, even when
/// multiple transitions arrive before Flutter draws the next frame.
class DesktopAccountScope extends StatefulWidget {
  const DesktopAccountScope({
    super.key,
    required this.signers,
    required this.initialSigner,
    required this.builder,
  });

  final Stream<EventSigner?> signers;
  final EventSigner? initialSigner;
  final WidgetBuilder builder;

  @override
  State<DesktopAccountScope> createState() => _DesktopAccountScopeState();
}

class _DesktopAccountScopeState extends State<DesktopAccountScope> {
  StreamSubscription<EventSigner?>? _subscription;
  EventSigner? _signer;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _signer = widget.initialSigner;
    _listen();
  }

  void _listen() {
    _subscription = widget.signers.listen((signer) {
      if (!identical(signer, _signer)) {
        setState(() {
          _signer = signer;
          _generation++;
        });
      }
    });
  }

  @override
  void didUpdateWidget(covariant DesktopAccountScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.signers != widget.signers) {
      _subscription?.cancel();
      _signer = widget.initialSigner;
      _generation++;
      _listen();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: ValueKey(_generation),
    child: Builder(builder: widget.builder),
  );
}
