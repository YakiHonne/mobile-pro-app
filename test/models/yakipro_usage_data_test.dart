import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/subscription_cubit/usage_limit.dart';
import 'package:yaki_pro/models/yakipro_subscription_model.dart';
import 'package:yaki_pro/repositories/http_functions_repository.dart';

void main() {
  group('YakiProUsageData.fromJson', () {
    test('skips a null entry instead of throwing', () {
      final data = YakiProUsageData.fromJson({
        'plan': 'premium',
        'usage': {
          'chat-articles': null,
          'second-reader': {'limit': 10, 'percentage': 20},
        },
      });

      expect(data.plan, 'premium');
      expect(data.items.map((i) => i.key), ['second-reader']);
    });

    test('skips entries that are not objects', () {
      final data = YakiProUsageData.fromJson({
        'usage': {
          'chat-articles': 'oops',
          'energy-mapper': [1, 2],
          'second-reader': {'limit': -1},
        },
      });

      expect(data.items.map((i) => i.key), ['second-reader']);
    });

    test('tolerates a missing or malformed usage map', () {
      expect(YakiProUsageData.fromJson({'plan': 'basic'}).items, isEmpty);
      expect(
        YakiProUsageData.fromJson({'usage': 'nope'}).items,
        isEmpty,
      );
    });
  });

  group('non-Dio failures', () {
    // No dotenv or Dio is configured here, so building the client throws a
    // non-Dio error — the same shape as a malformed response body.
    test('yakiProGetUsage returns null instead of throwing', () async {
      HttpFunctionsRepository.dispose();
      expect(await HttpFunctionsRepository.yakiProGetUsage(), isNull);
    });

    test('checkUsageLimit reports no limit instead of throwing', () async {
      HttpFunctionsRepository.dispose();
      expect(await checkUsageLimit(kUsageKeyAskAi), isNull);
    });
  });
}
