import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/subscribers_cubit/subscribers_cubit.dart';

PaymentEntry entry(double amount, String currency) => PaymentEntry(
  amount: amount,
  currency: currency,
  interval: 'weekly',
  status: 'paid',
  paymentMethod: '',
  subscribedAt: 0,
  provider: 'stripe',
  subscriberPubkey: '',
);

void main() {
  test('amounts are rendered in major units, never divided', () {
    expect(entry(2, 'sats').formattedAmount, '2 sats');
    expect(entry(11.99, 'usd').formattedAmount, 'USD 11.99');
    expect(entry(10000, 'myr').formattedAmount, 'MYR 10,000.00');
    expect(entry(0, '').formattedAmount, '—');
  });

  test('status chip reflects whatever the backend sends', () {
    PaymentEntry withStatus(String status, {String display = ''}) =>
        PaymentEntry.fromMap({
          'status': status,
          'display_status': display,
          'amount': 1,
          'currency': 'sats',
        });

    expect(withStatus('paid').statusLabel, 'Paid');
    expect(withStatus('paid').statusTone, PaymentStatusTone.good);
    expect(withStatus('expired').statusLabel, 'Expired');
    expect(withStatus('expired').statusTone, PaymentStatusTone.muted);
    expect(withStatus('past_due').statusLabel, 'Past due');
    expect(withStatus('past_due').statusTone, PaymentStatusTone.bad);
    // A scheduled cancellation keeps raw status "active" — show the schedule.
    final canceling = withStatus('active', display: 'canceling');
    expect(canceling.statusLabel, 'Canceling');
    expect(canceling.statusTone, PaymentStatusTone.warning);
  });

  test('subscriber summary carries its own history and end date', () {
    final s = SubscriberSummary.fromMap({
      'subscriber_pubkey': 'abc',
      'status': 'active',
      'display_status': 'canceling',
      'amount': 12,
      'currency': 'myr',
      'cancel_at': 1787544603,
      'next_subscription': 1794895369,
      'history': [
        {
          'amount': 2,
          'currency': 'sats',
          'status': 'paid',
          'payment_method': 'lightning',
          'subscribed_at': 1781776466,
        },
      ],
    });

    expect(s.statusLabel, 'Canceling');
    expect(s.formattedAmount, 'MYR 12.00');
    expect(s.paymentMethod, 'lightning');
    expect(s.history.single.formattedAmount, '2 sats');
    // A scheduled cancellation ends at cancel_at, not at the next renewal.
    expect(s.subscriptionDate, 1787544603);
  });

  test('lightning entries missing stripe ids parse without throwing', () {
    final e = PaymentEntry.fromMap({
      'amount': 2,
      'currency': 'sats',
      'interval': 'weekly',
      'status': 'paid',
      'payment_method': 'lightning',
      'subscribed_at': 1781776466,
      'provider': 'lightning',
      'subscriber_pubkey': 'abc',
      'subscriber_profile': null,
    });
    expect(e.formattedAmount, '2 sats');
    expect(e.subscriberName, '');
  });
}
