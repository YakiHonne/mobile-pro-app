import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../utils/utils.dart';
import 'app_icon.dart';

class NoMediaPlaceHolder extends StatelessWidget {
  const NoMediaPlaceHolder({
    super.key,
    this.isPfp = false,
    this.isRound,
    this.value,
    this.isTopRounded,
    this.isLeftRounded,
    this.height,
    this.width,
  });

  final bool isPfp;
  final bool? isRound;
  final bool? isTopRounded;
  final bool? isLeftRounded;
  final double? value;
  final double? height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final s = SizedBox(
      width: width,
      height: height,
      child: NoImage2PlaceHolder(
        icon: isPfp ? FeatureIcons.user : FeatureIcons.noImage,
        isRound: isRound,
        isTopRounded: isTopRounded,
        isLeftRounded: isLeftRounded,
        value: value,
      ),
    );

    return height != null && width != null
        ? SizedBox(width: width, height: height, child: s)
        : LayoutBuilder(builder: (context, constraints) => s);
  }
}

class LoadingMediaPlaceHolder extends StatelessWidget {
  const LoadingMediaPlaceHolder({
    super.key,
    this.isRound,
    this.value,
    this.isTopRounded,
    this.isLeftRounded,
    this.height,
    this.width,
    this.isPfp = false,
  });

  final bool? isRound;
  final bool? isTopRounded;
  final bool? isLeftRounded;
  final double? value;
  final double? height;
  final double? width;
  final bool isPfp;

  @override
  Widget build(BuildContext context) {
    final s = Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: isTopRounded != null
            ? BorderRadius.only(
                topLeft: Radius.circular(value ?? kDefaultPadding),
                topRight: Radius.circular(value ?? kDefaultPadding),
              )
            : isLeftRounded != null
            ? BorderRadius.only(
                topLeft: Radius.circular(value ?? kDefaultPadding),
                bottomLeft: Radius.circular(value ?? kDefaultPadding),
              )
            : BorderRadius.circular(
                isRound != null
                    ? isRound!
                          ? value ?? 300
                          : 0
                    : kDefaultPadding,
              ),
      ),
      child: isPfp
          ? Center(
              child: SpinKitCircle(
                color: Theme.of(context).primaryColorDark,
                size: 20,
              ),
            )
          : null,
    );

    return height != null && width != null
        ? SizedBox(width: width, height: height, child: s)
        : LayoutBuilder(builder: (context, constraints) => s);
  }
}

class NoImagePlaceHolder extends StatelessWidget {
  const NoImagePlaceHolder({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          gradient: const LinearGradient(
            colors: [Color(0xffED213A), Color(0xff93291E)],
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(kDefaultPadding / 2),
            child: const AppIcon(
              FeatureIcons.forbidden,
              color: kWhite,
              size: 30,
            ),
          ),
        ),
      ),
    );
  }
}

class NoImage2PlaceHolder extends StatelessWidget {
  const NoImage2PlaceHolder({
    super.key,
    required this.icon,
    this.isRound,
    this.isTopRounded,
    this.isLeftRounded,
    this.value,
  });

  final IconData icon;
  final bool? isRound;
  final bool? isTopRounded;
  final bool? isLeftRounded;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final radius = isTopRounded != null
        ? BorderRadius.only(
            topLeft: Radius.circular(value ?? kDefaultPadding),
            topRight: Radius.circular(value ?? kDefaultPadding),
          )
        : isLeftRounded != null
        ? BorderRadius.only(
            topLeft: Radius.circular(value ?? kDefaultPadding),
            bottomLeft: Radius.circular(value ?? kDefaultPadding),
          )
        : BorderRadius.circular(
            isRound != null
                ? isRound!
                      ? value ?? 300
                      : 0
                : kDefaultPadding,
          );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border.all(color: Theme.of(context).dividerColor, width: 0.5),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(kDefaultPadding / 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AppIcon(icon, color: Theme.of(context).primaryColorDark),
          ),
        ),
      ),
    );
  }
}

class ImageLoadingPlaceHolder extends StatelessWidget {
  const ImageLoadingPlaceHolder({super.key, this.round});

  final double? round;

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 25,
        height: 25,
        child: SpinKitCircle(color: kWhite, size: 25),
      ),
    );
  }
}

class NoThumbnailPlaceHolder extends StatelessWidget {
  const NoThumbnailPlaceHolder({
    super.key,
    this.isRound,
    this.value,
    this.isTopRounded,
    this.isRightRounded,
    this.isMonoColor,
    required this.isError,
    required this.icon,
  });

  final bool? isRound;
  final bool? isTopRounded;
  final bool? isRightRounded;
  final double? value;
  final String? icon;
  final bool? isMonoColor;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: isTopRounded != null
            ? const BorderRadius.only(
                topLeft: Radius.circular(kDefaultPadding),
                topRight: Radius.circular(kDefaultPadding),
              )
            : isRightRounded != null
            ? const BorderRadius.only(
                bottomRight: Radius.circular(kDefaultPadding),
                topRight: Radius.circular(kDefaultPadding),
              )
            : BorderRadius.circular(
                isRound != null
                    ? isRound!
                          ? value ?? 300
                          : 0
                    : kDefaultPadding,
              ),
        gradient: isMonoColor == null
            ? const LinearGradient(
                colors: [Color(0xff8E2DE2), Color(0xff4B1248)],
              )
            : null,
        color: isMonoColor != null ? kDimGrey2 : null,
      ),
      child: Center(
        child: SvgPicture.asset(
          icon != null && icon!.isNotEmpty ? icon! : LogosIcons.logoMarkWhite,
          colorFilter: const ColorFilter.mode(kWhite, BlendMode.srcIn),
          width: 35,
          height: 35,
        ),
      ),
    );
  }
}
