import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/common/notifications/local_notification_manager.dart';
import 'package:yaki_pro/common/notifications/notification_helper.dart';
import 'package:yaki_pro/utils/desktop_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'desktop notification entry points stop before plugin or push work',
    () async {
      expect(isDesktopPlatform, isTrue);
      final manager = LocalNotificationManager.instance;
      await manager.initNotifications();
      await manager.showLocalNotification(1, 'synthetic', 'synthetic');
      await manager.onMessage(Uint8List.fromList([1, 2, 3]), 'fixture');
      manager.handleNotificationTap('synthetic');
      expect(notificationChannel, isNull);
      final helper = NotificationHelper.sharedInstance;
      expect(helper.isPushNotificationEnabled(), isFalse);
      await helper.init();
      helper.startHeartBeat();
      expect(helper.timer, isNull);
      expect(await helper.setNotification('synthetic', [1]), isFalse);
      expect(await helper.logout(), isFalse);
      await helper.setOffline();
    },
  );
}
