// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../repositories/http_functions_repository.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/modal_sheet_container.dart';

enum LnPayStatus { waiting, update, error }

class LightningInvoiceSheet extends StatefulWidget {
  const LightningInvoiceSheet({
    super.key,
    required this.invoice,
    required this.planName,
    required this.sats,
    required this.pubkey,
    required this.onPaymentHint,
    required this.isCurrent,
    this.paymentStream,
  });

  final String invoice;
  final String planName;
  final String sats;
  final String pubkey;
  final Future<void> Function() onPaymentHint;
  final bool Function() isCurrent;
  final Stream<Map<String, dynamic>> Function(String pubkey)? paymentStream;

  @override
  State<LightningInvoiceSheet> createState() => _LightningInvoiceSheetState();
}

class _LightningInvoiceSheetState extends State<LightningInvoiceSheet> {
  LnPayStatus _status = LnPayStatus.waiting;
  StreamSubscription<Map<String, dynamic>>? _sub;
  Timer? _sessionCheck;
  bool _sessionExpired = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_status == LnPayStatus.error && widget.isCurrent()) {
          unawaited(widget.onPaymentHint());
        }
      },
    );
    _sessionCheck = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted && !_sessionExpired && !widget.isCurrent()) {
        setState(() => _sessionExpired = true);
        _sub?.cancel();
      }
    });
    _sub =
        (widget.paymentStream ??
                HttpFunctionsRepository.yakiProLightningPaymentStream)(
              widget.pubkey,
            )
            .listen(
              (data) {
                if (mounted &&
                    widget.isCurrent() &&
                    _status != LnPayStatus.update &&
                    data['status'] == 'paid') {
                  setState(() => _status = LnPayStatus.update);
                  unawaited(widget.onPaymentHint());
                }
              },
              onError: (_) => _onStreamLost(),
              onDone: _onStreamLost,
            );
  }

  // Paying in another app can drop the connection, so the event may be lost.
  void _onStreamLost() {
    if (!mounted || _status != LnPayStatus.waiting) return;
    setState(() => _status = LnPayStatus.error);
    if (widget.isCurrent()) unawaited(widget.onPaymentHint());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _sessionCheck?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _copyInvoice() async {
    if (!isDesktopPlatform) {
      Clipboard.setData(ClipboardData(text: widget.invoice));
      BotToastUtils.showSuccess(context.t.pricing_invoice_copied);
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: widget.invoice));
      if (mounted && widget.isCurrent()) {
        BotToastUtils.showSuccess(context.t.pricing_invoice_copied);
      }
    } catch (_) {
      if (mounted && widget.isCurrent()) {
        BotToastUtils.showError(context.t.somethingWentWrong);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return ModalSheetContainer(
      padding: EdgeInsets.fromLTRB(
        kDefaultPadding,
        0,
        kDefaultPadding,
        bottomPad + kDefaultPadding,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(
                  top: kDefaultPadding / 2,
                  bottom: kDefaultPadding,
                ),
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (_sessionExpired)
              Column(
                children: [
                  Text(
                    context.t.pricing_invoice_session_expired,
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.t.pricing_cancel),
                  ),
                ],
              )
            else
              _WaitingState(
                invoice: widget.invoice,
                planName: widget.planName,
                sats: widget.sats,
                status: _status,
                onCopy: _copyInvoice,
                onCancel: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }
}

class _WaitingState extends StatelessWidget {
  const _WaitingState({
    required this.invoice,
    required this.planName,
    required this.sats,
    required this.status,
    required this.onCopy,
    required this.onCancel,
  });

  final String invoice;
  final String planName;
  final String sats;
  final LnPayStatus status;
  final VoidCallback onCopy;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.primaryColor;
    Color contrasting(Color background) =>
        background.computeLuminance() > 0.179 ? Colors.black : Colors.white;
    final focusColor = contrasting(theme.scaffoldBackgroundColor);
    final cardTextColor = contrasting(theme.cardColor);
    final surfaceTextColor = contrasting(theme.scaffoldBackgroundColor);
    ButtonStyle actionStyle() => ButtonStyle(
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      side: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? BorderSide(color: focusColor, width: 2)
            : BorderSide.none,
      ),
      // The fluid theme supplies its own opaque builder and transparent focus
      // overlay. Keep this action's surface and focus outline predictable.
      backgroundBuilder: (context, states, child) =>
          child ?? const SizedBox.shrink(),
    );
    final truncated = invoice.length > 48
        ? '${invoice.substring(0, 48)}…'
        : invoice;

    return Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: AppIcon(LucideIcons.zap, color: primary, size: 26),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        Text(
          context.t.pricing_pay_lightning,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: kDefaultPadding / 4),
        RichText(
          text: TextSpan(
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
            children: [
              TextSpan(
                text: '${context.t.pricing_plan_label(plan: planName)}  ·  ',
              ),
              TextSpan(
                text: '$sats sats',
                style: TextStyle(color: primary, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        const SizedBox(height: kDefaultPadding),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            padding: const EdgeInsets.all(kDefaultPadding),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(kDefaultPadding),
              boxShadow: [
                BoxShadow(
                  color: primary.withValues(alpha: 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: QrImageView(
              data: invoice,
              version: QrVersions.auto,
              size: 220,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: kDefaultPadding),
        TextButton(
          onPressed: onCopy,
          style: actionStyle(),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: kDefaultPadding,
              vertical: kDefaultPadding / 2,
            ),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(kDefaultPadding / 2),
              border: Border.all(color: theme.dividerColor, width: 0.5),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    truncated,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      color: cardTextColor,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: kDefaultPadding / 2),
                Flexible(
                  child: Text(
                    context.t.copy,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: cardTextColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: kDefaultPadding),
        if (status == LnPayStatus.waiting)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: kDefaultPadding,
              vertical: kDefaultPadding / 2,
            ),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SpinKitCircle(color: primary, size: 14),
                const SizedBox(width: kDefaultPadding / 2),
                Flexible(
                  child: Text(
                    context.t.pricing_waiting,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (status == LnPayStatus.update) ...[
          const SizedBox(height: kDefaultPadding / 2),
          Text(context.t.pricing_invoice_update, textAlign: TextAlign.center),
        ],
        if (status == LnPayStatus.error) ...[
          const SizedBox(height: kDefaultPadding / 2),
          Text(
            context.t.pricing_connection_lost,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor.withValues(alpha: 0.7),
            ),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: kDefaultPadding),
        // Quiet secondary action: plain text, no fill and no outline.
        TextButton(
          onPressed: onCancel,
          style: actionStyle(),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: kDefaultPadding / 2,
              vertical: kDefaultPadding / 4,
            ),
            constraints: const BoxConstraints(minHeight: 48),
            width: double.infinity,
            alignment: Alignment.center,
            child: Text(
              context.t.pricing_cancel,
              style: theme.textTheme.labelLarge!.copyWith(
                color: surfaceTextColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
