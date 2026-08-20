import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/analytics_cubit/analytics_cubit.dart';

const _day = 24 * 3600;

void main() {
  test('doubles over empty history, capped at 2 years', () {
    var span = 90 * _day;
    final widths = <int>[];
    for (var i = 0; i < 8; i++) {
      span = nextSliceSpan(span, 0);
      widths.add(span ~/ _day);
    }
    expect(widths, [180, 360, 720, 730, 730, 730, 730, 730]);
  });

  test('snaps back to the floor as soon as a slice returns data', () {
    expect(nextSliceSpan(730 * _day, 1), 90 * _day);
    expect(nextSliceSpan(180 * _day, 12), 90 * _day);
  });

  test('walks 2021→now in far fewer slices when history is empty', () {
    // The case this exists for: an account created recently still pays for a
    // walk back to the 2021 genesis, once per sync step.
    int slices(int span, bool Function(int end) hasData) {
      var count = 0;
      for (var end = 2000 * _day; end > 0; count++) {
        final start = (end - span).clamp(0, end);
        span = nextSliceSpan(span, hasData(end) ? 1 : 0);
        if (start <= 0) break;
        end = start - 1;
      }
      return count;
    }

    // No history at all: fixed 90-day slices need 22 to cover 2000 days.
    expect(slices(90 * _day, (_) => false), lessThan(9));
    // Dense history everywhere: unchanged, still the fine-grained grid.
    expect(slices(90 * _day, (_) => true), 22);
  });
}
