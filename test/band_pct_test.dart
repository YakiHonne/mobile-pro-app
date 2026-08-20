import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/analytics_cubit/analytics_cubit.dart';

/// Width of one slice band during a full backfill: 7 sync steps split 100
/// points, and a walk back to 2021 is roughly 23 slices per step. This is the
/// case the old slice-weighted progress got wrong.
const _backfillBand = (100 / 7) / 23;

void main() {
  test('starts at the band floor and never leaves the band', () {
    expect(bandPct(20, 30, 0), 20);
    for (final pages in [1, 3, 9, 50, 5000]) {
      final pct = bandPct(20, 30, pages);
      expect(pct, greaterThanOrEqualTo(20));
      expect(pct, lessThanOrEqualTo(30));
    }
  });

  test('advances on every page, so a dense slice is never stuck', () {
    var previous = bandPct(0, 100, 0);
    for (var pages = 1; pages <= 12; pages++) {
      final pct = bandPct(0, 100, pages);
      expect(pct, greaterThan(previous), reason: 'page $pages did not advance');
      previous = pct;
    }
  });

  test('still advances inside a sub-point backfill band', () {
    // The reason syncPercent is a double. A 50-page slice here is ~100s of
    // work; rounding this band to an int would freeze the bar for all of it.
    var previous = bandPct(20, 20 + _backfillBand, 0);
    for (var pages = 1; pages <= 50; pages++) {
      final pct = bandPct(20, 20 + _backfillBand, pages);
      expect(pct, greaterThan(previous), reason: 'page $pages did not advance');
      previous = pct;
    }
    expect(previous, lessThanOrEqualTo(20 + _backfillBand));
  });

  test('is monotonic across adjacent bands', () {
    // The end of one slice's band must not read higher than the start of the
    // next, or the bar jumps backwards between slices.
    expect(bandPct(20, 30, 5000), lessThanOrEqualTo(bandPct(30, 40, 0)));
  });
}
