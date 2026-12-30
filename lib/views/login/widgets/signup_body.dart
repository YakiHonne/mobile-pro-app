import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/logify_cubit/logify_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import 'login_method_bodies.dart';

/// Account creation: name + avatar. Everything else the mobile onboarding asks
/// for (wallet, interests, follow packs) is optional and skipped here.
class SignupBody extends HookWidget {
  const SignupBody({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<LogifyCubit>();
    final nameController = useTextEditingController(text: cubit.state.name);

    return BlocBuilder<LogifyCubit, LogifyState>(
      builder: (context, state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.t.signup_desc,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.highlightColor,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: GestureDetector(
                onTap: state.isSettingAccount ? null : cubit.selectPicture,
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.cardColor,
                    border: Border.all(color: theme.dividerColor),
                    image: state.picture != null
                        ? DecorationImage(
                            image: FileImage(state.picture!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: state.picture == null
                      ? AppIcon(
                          LucideIcons.imagePlus,
                          size: 24,
                          color: theme.highlightColor,
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: state.isSettingAccount ? null : cubit.selectPicture,
                style: TextButton.styleFrom(
                  backgroundBuilder: (_, _, child) => child!,
                  backgroundColor: Colors.transparent,
                ),
                child: Text(
                  state.picture != null
                      ? context.t.signup_editPicture
                      : context.t.signup_addPicture,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameController,
              textCapitalization: TextCapitalization.sentences,
              onChanged: cubit.setName,
              decoration: InputDecoration(hintText: context.t.signup_nameHint),
            ),
            const SizedBox(height: 12),
            LoginPrimaryButton(
              label: context.t.signup_createAccount,
              loading: state.isSettingAccount,
              enabled: state.name.trim().isNotEmpty,
              onTap: onContinue,
            ),
          ],
        );
      },
    );
  }
}
