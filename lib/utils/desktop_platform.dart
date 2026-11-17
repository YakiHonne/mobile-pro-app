import 'dart:io';

import 'package:flutter/foundation.dart';

bool get isDesktopPlatform =>
    !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);
