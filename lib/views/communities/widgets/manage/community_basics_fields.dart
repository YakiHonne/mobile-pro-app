import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../common/media_handler/media_handler.dart';
import '../../../../utils/bot_toast_util.dart';
import '../../../../utils/desktop_platform.dart';
import '../../../../utils/utils.dart';
import '../../../widgets/common_thumbnail.dart';
import '../../../widgets/dotted_container.dart';

/// Null when nothing was chosen, empty when the upload failed.
typedef PickCommunityImage =
    Future<String?> Function(VoidCallback onUploadStarted);

Future<String?> pickCommunityImage(VoidCallback onUploadStarted) async {
  final signer = currentSigner;
  final File? file = isDesktopPlatform
      ? await MediaHandler.selectDesktopImage()
      : await MediaHandler.selectMedia(MediaType.image);
  // The upload is signed: not with an account that was switched to meanwhile.
  if (file == null || !identical(currentSigner, signer)) return null;
  onUploadStarted();
  final media = await MediaHandler.uploadMediaWithData(
    file,
    isAllowedOnDesktop: true,
  );
  return media['url'] ?? '';
}

enum _Image { picture, banner }

/// Name, description, picture and banner of a community.
class CommunityBasicsFields extends StatefulWidget {
  const CommunityBasicsFields({
    super.key,
    required this.name,
    required this.about,
    required this.picture,
    required this.banner,
    required this.onName,
    required this.onAbout,
    required this.onPicture,
    required this.onBanner,
    this.pickImage = pickCommunityImage,
  });

  final String name;
  final String about;
  final String picture;
  final String banner;
  final ValueChanged<String> onName;
  final ValueChanged<String> onAbout;
  final ValueChanged<String> onPicture;
  final ValueChanged<String> onBanner;
  final PickCommunityImage pickImage;

  @override
  State<CommunityBasicsFields> createState() => _CommunityBasicsFieldsState();
}

class _CommunityBasicsFieldsState extends State<CommunityBasicsFields> {
  static const double _bannerHeight = 120;
  static const double _pictureSize = 72;

  late final _name = TextEditingController(text: widget.name);
  late final _about = TextEditingController(text: widget.about);
  bool _isPicking = false;
  _Image? _uploading;

  @override
  void didUpdateWidget(CommunityBasicsFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Someone else can change them while this is open.
    if (widget.name != oldWidget.name && _name.text != widget.name) {
      _name.text = widget.name;
    }
    if (widget.about != oldWidget.about && _about.text != widget.about) {
      _about.text = widget.about;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  Future<void> _pick(_Image image, ValueChanged<String> onUploaded) async {
    if (_isPicking) return;
    _isPicking = true;
    final url = await widget.pickImage(() {
      if (mounted) setState(() => _uploading = image);
    });
    _isPicking = false;
    // Also when another tab was opened in the meantime.
    if (url != null && url.isNotEmpty) onUploaded(url);
    if (!mounted) return;
    setState(() => _uploading = null);
    if (url != null && url.isEmpty) {
      BotToastUtils.showError(context.t.errorUploadingMedia);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: _bannerHeight + _pictureSize / 2,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: _bannerHeight,
                child: Semantics(
                  button: true,
                  label: context.t.cm_add_banner,
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => unawaited(_pick(.banner, widget.onBanner)),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: _banner(context),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                start: kDefaultPadding,
                bottom: 0,
                child: Semantics(
                  button: true,
                  label: context.t.cm_add_picture,
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => unawaited(_pick(.picture, widget.onPicture)),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: _picture(theme),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _label(theme, context.t.plans_name),
        TextField(
          controller: _name,
          onChanged: widget.onName,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          style: theme.textTheme.labelLarge,
          decoration: communityFieldDecoration(theme),
        ),
        const SizedBox(height: 12),
        _label(theme, context.t.cm_about),
        TextField(
          controller: _about,
          onChanged: widget.onAbout,
          textCapitalization: TextCapitalization.sentences,
          keyboardType: TextInputType.multiline,
          minLines: 3,
          maxLines: 6,
          style: theme.textTheme.labelLarge,
          decoration: communityFieldDecoration(theme),
        ),
        const SizedBox(height: 10),
        Text(
          context.t.cm_pictures_note,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.highlightColor,
          ),
        ),
      ],
    );
  }

  Widget _label(ThemeData theme, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Text(
      text,
      style: theme.textTheme.labelMedium?.copyWith(color: theme.highlightColor),
    ),
  );

  Widget _banner(BuildContext context) {
    final theme = Theme.of(context);
    final isUploading = _uploading == _Image.banner;
    if (widget.banner.isNotEmpty && !isUploading) {
      return CommonThumbnail(
        image: widget.banner,
        width: double.infinity,
        height: _bannerHeight,
        radius: 16,
        isRound: true,
      );
    }
    return DottedBorder(
      color: theme.highlightColor,
      strokeWidth: 0.5,
      borderType: BorderType.rRect,
      radius: const Radius.circular(16),
      dashPattern: const [4, 4],
      padding: EdgeInsets.zero,
      child: Container(
        width: double.infinity,
        height: _bannerHeight,
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: isUploading
            ? SpinKitCircle(color: theme.primaryColorDark, size: 24)
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 5,
                children: [
                  Icon(
                    LucideIcons.imagePlus,
                    size: 22,
                    color: theme.highlightColor,
                  ),
                  Text(
                    context.t.cm_add_banner,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _picture(ThemeData theme) => Container(
    width: _pictureSize,
    height: _pictureSize,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Color.alphaBlend(theme.cardColor, theme.scaffoldBackgroundColor),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: theme.scaffoldBackgroundColor, width: 3),
    ),
    child: _uploading == _Image.picture
        ? SpinKitCircle(color: theme.primaryColorDark, size: 20)
        : widget.picture.isEmpty
        ? Icon(LucideIcons.camera, size: 22, color: theme.primaryColorDark)
        : CommonThumbnail(
            image: widget.picture,
            width: _pictureSize,
            height: _pictureSize,
            isPfp: true,
          ),
  );
}

InputDecoration communityFieldDecoration(ThemeData theme) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color, width: 0.5),
  );
  return InputDecoration(
    fillColor: theme.cardColor,
    contentPadding: const EdgeInsets.all(14),
    enabledBorder: border(theme.dividerColor),
    disabledBorder: border(theme.dividerColor),
    focusedBorder: border(theme.primaryColor),
  );
}
