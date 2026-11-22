import 'package:flutter/material.dart';

import '../../i18n/translations/translations.g.dart';

/// Shown instead of starting a media operation that has not been approved.
class DesktopMediaUnavailable extends StatelessWidget {
  const DesktopMediaUnavailable({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t.desktop_media_files_unavailable),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t.ok),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Inline placeholder for deferred playback, thumbnails, and embeds.
class DesktopMediaPlaceholder extends StatelessWidget {
  const DesktopMediaPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Text(t.desktop_media_files_unavailable),
  );
}
