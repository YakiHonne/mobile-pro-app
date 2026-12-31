// ignore_for_file: public_member_api_docs, sort_constructors_first
part of 'checkout_cubit.dart';

class CheckoutState extends Equatable {
  const CheckoutState({
    this.phase = CheckoutPhase.paying,
    this.error = '',
    this.notice = '',
    this.wait = CheckoutWait.store,
    this.invoice,
    this.storePrice = '',
  });

  final CheckoutPhase phase;
  final String error;
  final String notice;

  /// What [CheckoutPhase.waiting] waits for.
  final CheckoutWait wait;

  /// Set when a Lightning invoice is ready; the screen opens the sheet on it.
  final String? invoice;

  /// The price of the product the store is about to sell.
  final String storePrice;

  CheckoutState copyWith({
    CheckoutPhase? phase,
    String? error,
    String? notice,
    CheckoutWait? wait,
    String? invoice,
    bool? clearInvoice,
    String? storePrice,
  }) {
    return CheckoutState(
      phase: phase ?? this.phase,
      error: error ?? this.error,
      notice: notice ?? this.notice,
      wait: wait ?? this.wait,
      invoice: (clearInvoice ?? false) ? null : invoice ?? this.invoice,
      storePrice: storePrice ?? this.storePrice,
    );
  }

  @override
  List<Object?> get props => [phase, error, notice, wait, invoice, storePrice];
}
