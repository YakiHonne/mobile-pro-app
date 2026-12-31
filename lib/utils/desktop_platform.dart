import 'dart:io';

import 'package:flutter/foundation.dart';

/// Lets tests run the phone code on a computer.
@visibleForTesting
bool? debugDesktopPlatform;

bool get isDesktopPlatform =>
    debugDesktopPlatform ??
    (!kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux));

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

/// Lets tests run the store code, which desktop skips.
@visibleForTesting
MobileStore? debugMobileStore;

MobileStore? get mobileStore =>
    debugMobileStore ??
    (kIsWeb
        ? null
        : mobileStoreForPlatform(
            operatingSystem: Platform.operatingSystem,
            isWeb: false,
          ));

bool get isMobileStorePlatform => mobileStore != null;
