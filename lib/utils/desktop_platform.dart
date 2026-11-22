import 'dart:io';

import 'package:flutter/foundation.dart';

bool get isDesktopPlatform =>
    !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

enum MobileStore { apple, google }

/// Selects a supported mobile store; macOS StoreKit is not supported here.
MobileStore? mobileStoreForPlatform({
  required String operatingSystem,
  required bool isWeb,
}) {
  if (isWeb) return null;
  return switch (operatingSystem) {
    'ios' => MobileStore.apple,
    'android' => MobileStore.google,
    _ => null,
  };
}

MobileStore? get mobileStore => kIsWeb
    ? null
    : mobileStoreForPlatform(
        operatingSystem: Platform.operatingSystem,
        isWeb: false,
      );

bool get isMobileStorePlatform => mobileStore != null;
