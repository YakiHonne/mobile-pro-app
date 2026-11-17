import 'package:flutter/material.dart';

import '../../../utils/utils.dart';
import '../../../utils/desktop_platform.dart';

class LoginBrandColumn extends StatelessWidget {
  const LoginBrandColumn({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.primaryColor;

    return Padding(
      padding: const EdgeInsets.only(left: 60, right: 40, top: 60, bottom: 60),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SvgPicture.asset(
                theme.brightness == Brightness.dark
                    ? LogosIcons.logoMarkWhite
                    : LogosIcons.logoMarkBlack,
                width: 44,
                height: 44,
              ),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.08),
                  border: Border.all(color: primary.withValues(alpha: 0.3)),
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Text(
                  context.t.login_builtOnNostr,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: primary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                context.t.login_tagline,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.t.login_platformDesc,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.highlightColor,
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 28),
              ...[
                context.t.login_factSelfSovereign,
                context.t.login_factLightning,
                context.t.login_factCensorshipResistant,
                context.t.login_factRelayRedundant,
              ].map(
                (f) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Text(
                        '+  ',
                        style: TextStyle(
                          color: primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (isDesktopPlatform)
                        Expanded(
                          child: Text(
                            f,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        )
                      else
                        Text(
                          f,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LoginMiniHero extends StatelessWidget {
  const LoginMiniHero({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.primaryColor;

    return Column(
      children: [
        SvgPicture.asset(
          theme.brightness == Brightness.dark
              ? LogosIcons.logoMarkWhite
              : LogosIcons.logoMarkBlack,
          width: 40,
          height: 40,
        ),
        const SizedBox(height: 14),
        Text(
          context.t.app_name,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.08),
            border: Border.all(color: primary.withValues(alpha: 0.3)),
            borderRadius: BorderRadius.circular(9999),
          ),
          child: Text(
            context.t.login_builtOnNostr,
            style: theme.textTheme.labelSmall?.copyWith(
              color: primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }
}
