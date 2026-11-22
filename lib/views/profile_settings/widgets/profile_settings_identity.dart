import '../../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/profile_settings_cubit/profile_settings_cubit.dart';
import '../../../models/identity_models.dart';
import '../../../repositories/http_functions_repository.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/dotted_container.dart';
import '../../widgets/identity_field.dart';
import '../../widgets/modal_sheet_container.dart';

/// Yaki username row. Hidden unless the user is a paid subscriber; once a name
/// is claimed it renders read-only, since a username cannot be changed.
class YakiUsernameField extends HookWidget {
  const YakiUsernameField({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProfileSettingsCubit>();
    final controller = useTextEditingController(text: cubit.state.username);

    useEffect(() {
      void listener() => cubit.onUsernameChanged(controller.text);
      controller.addListener(listener);
      return () => controller.removeListener(listener);
    }, [controller]);

    return BlocConsumer<ProfileSettingsCubit, ProfileSettingsState>(
      listenWhen: (p, c) => p.username != c.username,
      listener: (context, state) {
        // A fresh claim seeds the field, which is what makes it read-only.
        if (state.username.isNotEmpty && controller.text != state.username) {
          controller.text = state.username;
        }
      },
      builder: (context, state) {
        final claimed = state.username.isNotEmpty;
        final theme = Theme.of(context);

        // A claimed name is settled and unchangeable: the crown marks it as the
        // paid handle, and copying is the only action left on it. The status is
        // forced to `unchecked` to suppress the chip, so the lock has to be
        // stated outright rather than derived from `alreadySet`.
        final field = IdentityField(
          label: context.t.yakiUsername,
          controller: controller,
          status: claimed ? AddressStatus.unchecked : state.usernameStatus,
          readOnly: claimed,
          prefix: '$kNip05Domain/',
          hint: context.t.onboarding_name_hint,
          labelIcon: claimed ? LucideIcons.crown : null,
          trailing: claimed
              ? _CopyUsernameButton(value: '$kNip05Domain/${state.username}')
              : null,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            field,
            // No description and no claim button: an available name is claimed
            // by the update-profile press, alongside the metadata.
            if (state.identityError.isNotEmpty) ...[
              const SizedBox(height: kDefaultPadding / 4),
              Text(
                state.identityError,
                style: theme.textTheme.labelSmall?.copyWith(color: Colors.red),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Copies the claimed handle. The only action left on a settled username.
class _CopyUsernameButton extends StatelessWidget {
  const _CopyUsernameButton({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () {
        Clipboard.setData(ClipboardData(text: value));
        BotToastUtils.showSuccess(context.t.textSuccesfulyCopied);
      },
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
      icon: AppIcon(
        LucideIcons.copy,
        size: 16,
        color: Theme.of(context).highlightColor,
      ),
    );
  }
}

/// Opens the Yaki NIP-05 sheet. The sheet builds outside the caller's provider
/// subtree, so an existing [cubit] must be passed down explicitly. A caller
/// with no cubit of its own — Settings — omits it and the sheet creates and
/// closes one for itself.
///
/// [onLinked] receives the address once it is published, letting a caller that
/// holds a NIP-05 field keep it in sync. Callers without one pass nothing.
///
/// [currentValue] is the caller's unsaved field value, when it has one. The
/// sheet only reads as settled if the address is both published *and* still in
/// that field — otherwise clearing the field by hand would leave the sheet
/// claiming an address the form no longer carries.
Future<void> showYakiNip05Sheet({
  required BuildContext context,
  ProfileSettingsCubit? cubit,
  ValueChanged<String>? onLinked,
  String? currentValue,
}) {
  final owned = cubit == null ? ProfileSettingsCubit() : null;

  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: kTransparent,
    builder: (_) => BlocProvider.value(
      value: cubit ?? owned!,
      child: _YakiNip05Sheet(onLinked: onLinked, currentValue: currentValue),
    ),
  ).whenComplete(() => owned?.close());
}

class _YakiNip05Sheet extends HookWidget {
  const _YakiNip05Sheet({this.onLinked, this.currentValue});

  final ValueChanged<String>? onLinked;

  /// The caller's live NIP-05 field, when it has one. Null means the caller
  /// holds no field of its own, so the published value stands alone.
  final String? currentValue;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProfileSettingsCubit>();
    final initial = cubit.state;

    // The caller's unsaved field wins over the published one — it is what the
    // user last chose to have on the profile.
    final profileNip05 = currentValue ?? initial.nip05;

    // Seeds from the account claim, falling back to the profile address when it
    // is already a yakihonne.com one.
    final seed = initial.accountNip05.isNotEmpty
        ? initial.accountNip05
        : profileNip05.endsWith('@$kNip05Domain')
        ? profileNip05.split('@').first
        : '';

    final controller = useTextEditingController(text: seed);
    final status = useState(seedNip05Status(seed, initial.accountNip05));

    // An owned name opens read-only; this is what unlocks it so a different one
    // can be typed.
    final editing = useState(false);

    // The button's enabled state reads the field, so the sheet has to rebuild
    // as it is typed into — status changes alone lag a keystroke behind.
    useValueListenable(controller);

    return BlocBuilder<ProfileSettingsCubit, ProfileSettingsState>(
      builder: (context, state) {
        final theme = Theme.of(context);
        final owned = state.accountNip05;

        // The address is settled — the button offers Change rather than a
        // claim. Once editing starts this is false, even if the owned name is
        // typed back in, so the button stays a claim the user can complete.
        final inUse =
            owned.isNotEmpty &&
            !editing.value &&
            profileNip05 == '$owned@$kNip05Domain' &&
            controller.text.trim() == owned;

        // Only a name the server has confirmed free — or one this account
        // already owns — can be claimed. `unchecked` covers an untouched field
        // and an illegal name, so it must not pass.
        final canClaim =
            !state.isClaiming &&
            controller.text.trim().isNotEmpty &&
            (status.value == AddressStatus.available ||
                status.value == AddressStatus.alreadySet);

        return ReadableColumn(
          alignment: Alignment.bottomCenter,
          child: ModalSheetContainer(
            // The name field sits low in the sheet, so the keyboard would cover
            // it and the claim button without this.
            padding: EdgeInsets.fromLTRB(
              kDefaultPadding,
              kDefaultPadding / 1.5,
              kDefaultPadding,
              kDefaultPadding / 1.5 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Center(child: ModalBottomSheetHandle()),
                Text(
                  context.t.yakiNip05,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: kDefaultPadding),
                if (inUse) ...[
                  _LinkedAddressRow(address: '$owned@$kNip05Domain'),
                  const SizedBox(height: kDefaultPadding / 2),
                  Text(
                    context.t.yakiNip05AlreadySet,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                  const SizedBox(height: kDefaultPadding),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () {
                        editing.value = true;
                        controller.clear();
                        // The field's read-only state is derived from the
                        // status, so it must be reset here too. The row's
                        // listener runs against the pre-tap `editing` value and
                        // would otherwise settle it back to `alreadySet`,
                        // leaving the field locked.
                        status.value = AddressStatus.unchecked;
                      },
                      child: Text(context.t.yakiNip05ChangeName),
                    ),
                  ),
                ] else ...[
                  _Nip05NameRow(
                    controller: controller,
                    status: status,
                    ownedName: owned,
                    editing: editing,
                  ),
                  // Only a replacement carries a warning; a first claim has
                  // nothing to overwrite.
                  if (owned.isNotEmpty) ...[
                    const SizedBox(height: kDefaultPadding / 2),
                    Text(
                      context.t.yakiNip05ReplaceWarning,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.highlightColor,
                      ),
                    ),
                  ],
                  const SizedBox(height: kDefaultPadding),
                  Row(
                    children: [
                      Expanded(
                        // Faded rather than theme-disabled: the filled button
                        // paints its background regardless of the disabled
                        // state and would still read as live.
                        child: AbsorbPointer(
                          absorbing: !canClaim,
                          child: AnimatedOpacity(
                            opacity: canClaim ? 1 : 0.4,
                            duration: const Duration(milliseconds: 150),
                            child: TextButton(
                              onPressed: () => _claim(
                                context: context,
                                cubit: cubit,
                                name: controller.text.trim(),
                                owned: owned,
                                status: status.value,
                              ),
                              child: state.isClaiming
                                  ? const SpinKitCircle(color: kWhite, size: 16)
                                  : Text(context.t.yakiNip05ClaimAndUse),
                            ),
                          ),
                        ),
                      ),
                      // Nothing to revert to on a first claim, so the second
                      // action only appears once an address is owned.
                      if (owned.isNotEmpty) ...[
                        const SizedBox(width: kDefaultPadding / 2),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: state.isClaiming
                                ? null
                                : () {
                                    editing.value = false;
                                    // Restores the owned name and its settled
                                    // status, so the sheet reads as it did on
                                    // open.
                                    controller.text = owned;
                                    status.value = AddressStatus.alreadySet;
                                  },
                            child: Text(context.t.yakiNip05Revert),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                if (state.identityError.isNotEmpty) ...[
                  const SizedBox(height: kDefaultPadding / 4),
                  Text(
                    state.identityError,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.red,
                    ),
                  ),
                ],
                const SizedBox(height: kDefaultPadding / 2),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _claim({
    required BuildContext context,
    required ProfileSettingsCubit cubit,
    required String name,
    required String owned,
    required AddressStatus status,
  }) async {
    final linkedMsg = context.t.onboarding_done_desc;
    final failedMsg = context.t.onboarding_claim_failed;

    // A name already owned needs no second claim — linking it to the profile is
    // all that is left.
    final claimed = status == AddressStatus.alreadySet && owned == name
        ? '$name@$kNip05Domain'
        : await cubit.claimAccountNip05(name);

    if (claimed == null) return;

    // Publish first, then sync the caller: the field must never hold an address
    // the profile does not carry, or the next update would revert it.
    final published = await cubit.linkNip05ToProfile(claimed);

    if (!published) {
      BotToastUtils.showError(failedMsg);
      return;
    }

    onLinked?.call(claimed);

    if (context.mounted) Navigator.pop(context);

    BotToastUtils.showSuccess(linkedMsg);
  }
}

/// The address currently on the profile, shown instead of an input when there
/// is nothing to type — the settled half of the Yaki NIP-05 sheet.
class _LinkedAddressRow extends StatelessWidget {
  const _LinkedAddressRow({required this.address});

  final String address;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding / 1.5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          AppIcon(LucideIcons.zap, size: 18, color: theme.primaryColorDark),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Text(
              address,
              style: theme.textTheme.bodyLarge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: kDefaultPadding / 2),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: kDefaultPadding / 2,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: kGreen,
              borderRadius: BorderRadius.circular(kDefaultPadding),
            ),
            child: Text(
              context.t.active,
              style: theme.textTheme.labelSmall?.copyWith(
                color: kWhite,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The name field inside the sheet, with its own debounced availability check.
/// Kept local because it drives a sheet-scoped value, not cubit state.
class _Nip05NameRow extends HookWidget {
  const _Nip05NameRow({
    required this.controller,
    required this.status,
    required this.ownedName,
    required this.editing,
  });

  final TextEditingController controller;
  final ValueNotifier<AddressStatus> status;
  final String ownedName;

  /// While editing, the owned name is treated like any other input. Otherwise
  /// retyping it would settle the row again and re-lock the field, leaving no
  /// way back out except closing the sheet.
  ///
  /// A notifier rather than a bool: the listener below is registered once and
  /// closes over whatever it captured, so a plain value would go stale the
  /// instant editing is toggled — which is exactly when the field must unlock.
  final ValueNotifier<bool> editing;

  @override
  Widget build(BuildContext context) {
    final seq = useRef(0);

    // The debounce and the request outlive the sheet: closing it disposes
    // `status` while a check is still in flight, and writing to a disposed
    // notifier throws. Neither the seq nor the text guard catches that — the
    // sheet closing changes neither.
    final alive = useRef(true);
    useEffect(
      () =>
          () => alive.value = false,
      const [],
    );

    useEffect(
      () {
        void listener() {
          final name = controller.text.trim();

          // The account's own name always reads as taken by the server, but
          // there is nothing left to claim for it.
          if (name.isEmpty) {
            status.value = AddressStatus.unchecked;
            return;
          }
          if (name == ownedName && !editing.value) {
            status.value = AddressStatus.alreadySet;
            return;
          }

          status.value = AddressStatus.checking;
          final current = ++seq.value;

          Future.delayed(const Duration(milliseconds: 500), () async {
            if (!alive.value ||
                current != seq.value ||
                controller.text.trim() != name) {
              return;
            }

            final result = await HttpFunctionsRepository.checkNip05Availability(
              name,
            );

            if (!alive.value ||
                current != seq.value ||
                controller.text.trim() != name) {
              return;
            }

            status.value = addressStatusOf(result);
          });
        }

        controller.addListener(listener);
        return () => controller.removeListener(listener);
      },
      // Not keyed on `editing`: it is a notifier read live inside the listener,
      // so re-registering on every toggle would only risk the listener missing
      // the very edit that triggered it.
      [controller, ownedName],
    );

    return IdentityField(
      label: context.t.onboarding_nostr_address,
      controller: controller,
      status: status.value,
      suffix: '@$kNip05Domain',
      hint: context.t.onboarding_name_hint,
    );
  }
}
