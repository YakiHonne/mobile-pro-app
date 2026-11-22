import 'package:flutter/material.dart';

/// Ignores a platform-provided initial route on desktop; preserves the
/// framework's default initial-route selection on other platforms.
InitialRouteListFactory? initialRoutesForPlatform({
  required bool isDesktop,
  required WidgetBuilder rootBuilder,
}) => isDesktop
    ? (_) => [
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/'),
          builder: rootBuilder,
        ),
      ]
    : null;

/// Discards platform-delivered routes while desktop incoming links are excluded.
/// Register before WidgetsApp so it sees the route before the app navigator.
class DesktopRouteDropper with WidgetsBindingObserver {
  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async => true;
}

/// Installs the exclusion before initialization can yield to platform events.
Future<void> initializeWithRouteExclusion({
  required WidgetsBinding binding,
  required bool isDesktop,
  required Future<void> Function() initialize,
}) async {
  if (isDesktop) binding.addObserver(DesktopRouteDropper());
  await initialize();
}
