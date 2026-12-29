// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../../models/identity_models.dart';
import '../../../models/yakipro_user_model.dart';
import '../../../models/wallet_model.dart';
import '../../../repositories/http_functions_repository.dart';
import '../../../repositories/nostr_functions_repository.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../settings/widgets/keys_section.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/glass/yaki_glass_nav_app_bar.dart';
import '../../widgets/glass/yaki_glass_scaffold.dart';
import '../../widgets/identity_field.dart';

/// The three independently claimable rows. Each one debounces and checks on its
/// own, so editing one never re-queries the others.
enum _Row { name, nostr, lightning }

const _kDebounce = Duration(milliseconds: 500);

typedef IdentityAvailability = ({bool available, bool owned, String? reason});
typedef IdentityWallet = ({
  String? lightningAddress,
  String? nwc,
  String? reason,
  bool rejected,
});

/// Injectable boundaries for controlled onboarding tests. Production uses the
/// existing repositories; none of these callbacks implies a backend transaction.
class IdentityOnboardingServices {
  const IdentityOnboardingServices({
    required this.owner,
    required this.checkUsername,
    required this.checkNip05,
    required this.checkWallet,
    required this.claimUsername,
    required this.claimNip05,
    required this.createWallet,
    required this.saveWallet,
    required this.publish,
    required this.markOnboarded,
  });
  final (Object?, String) Function() owner;
  final Future<IdentityAvailability> Function(String) checkUsername;
  final Future<IdentityAvailability> Function(String) checkNip05;
  final Future<IdentityAvailability> Function(String) checkWallet;
  final Future<String?> Function(String) claimUsername;
  final Future<String?> Function(String, String) claimNip05;
  final Future<IdentityWallet> Function(String) createWallet;
  final Future<void> Function(String, String, String) saveWallet;
  final Future<void> Function(String, String) publish;
  final Future<void> Function() markOnboarded;
}

/// Identity setup: one name claims a username, a NIP-05 and a lightning
/// address. Each derived field stays individually editable, and the claim
/// publishes a kind-0 only when the user agrees to overwrite what is there.
class IdentityOnboardingView extends StatefulWidget {
  const IdentityOnboardingView({
    super.key,
    required this.onDone,
    this.onSkip,
    this.services,
  });

  final VoidCallback onDone;
  final VoidCallback? onSkip;
  final IdentityOnboardingServices? services;

  @override
  State<IdentityOnboardingView> createState() => _IdentityOnboardingViewState();
}

class _IdentityOnboardingViewState extends State<IdentityOnboardingView> {
  final _nameCtrl = TextEditingController();
  final _nostrCtrl = TextEditingController();
  final _lnCtrl = TextEditingController();

  /// Once hand-edited, a derived field stops following the name field.
  bool _nostrDetached = false;
  bool _lnDetached = false;

  bool _saving = false;

  /// A wallet may exist without us knowing it. Never cleared by an edit, so no
  /// second one can be created here; leaving the field blank still works.
  bool _walletUncertain = false;
  final Set<_Row> _failedChecks = {};
  late final Object? _ownerSigner;
  late final String _ownerPubkey;

  bool get _sameOwner =>
      _ownerPubkey.isNotEmpty &&
      identical(_ownerNow.$1, _ownerSigner) &&
      _ownerNow.$2 == _ownerPubkey &&
      (widget.services != null ||
          (yakiProAuthCubit.state.isLoggedIn &&
              yakiProAuthCubit.state.pubkey == _ownerPubkey));

  (Object?, String) get _ownerNow =>
      widget.services?.owner() ??
      (currentSigner, currentSigner?.getPublicKey() ?? '');

  void _requireOwner() {
    if (!mounted || !_sameOwner) throw StateError(t.onboarding_claim_failed);
  }

  /// Set once every claim has landed — swaps the form for the summary.
  bool _claimed = false;
  String _error = '';

  /// NWC of a wallet created in this session — the summary offers it as a
  /// backup. Empty when no wallet was created, which hides the card.
  String _nwc = '';
  bool _showNwc = false;

  AddressStatus _nameStatus = AddressStatus.unchecked;
  AddressStatus _nostrStatus = AddressStatus.unchecked;
  AddressStatus _lnStatus = AddressStatus.unchecked;

  /// Existing kind-0 values that a claim would replace. Empty when there is
  /// nothing to overwrite, which is what hides the checkbox.
  String _existingNip05 = '';
  String _existingLud16 = '';
  bool _overrideMetadata = true;

  final Map<_Row, Timer> _debounce = {};

  /// Per-row sequence numbers: a slow response for an older value must not
  /// overwrite a newer one.
  final Map<_Row, int> _seq = {};

  bool get _checking =>
      [_nameStatus, _nostrStatus, _lnStatus].contains(AddressStatus.checking);

  String get _name => _nameCtrl.text.trim();
  String get _nostrName => _nostrCtrl.text.trim();
  String get _lnName => _lnCtrl.text.trim();

  String get _nostrAddress =>
      _nostrName.isEmpty ? '' : '$_nostrName@$kNip05Domain';
  String get _lnAddress => _lnName.isEmpty ? '' : '$_lnName@$kWalletDomain';

  bool get _hasConflict =>
      _existingNip05.isNotEmpty || _existingLud16.isNotEmpty;

  bool get _nameValid => isValidUsername(_name);

  /// A row that is already ours creates nothing, so it never blocks.
  bool get _isWalletBlocked =>
      _walletUncertain &&
      _lnName.isNotEmpty &&
      _lnStatus != AddressStatus.alreadySet;

  bool get _canClaim =>
      !_saving &&
      !_isWalletBlocked &&
      _sameOwner &&
      !_checking &&
      _nameValid &&
      _nostrName.isNotEmpty &&
      [_nameStatus, _nostrStatus, _lnStatus].every(
        (s) =>
            s != AddressStatus.unchecked &&
            s != AddressStatus.checking &&
            s != AddressStatus.taken,
      );

  @override
  void initState() {
    super.initState();
    final owner = _ownerNow;
    _ownerSigner = owner.$1;
    _ownerPubkey = owner.$2;
    final pubkey = _ownerPubkey;
    final meta = metadataCubit.state.metadataCache[pubkey];
    final user = yakiProAuthCubit.state.user;

    _existingNip05 = meta?.nip05 ?? '';
    _existingLud16 = meta?.lud16 ?? '';

    // The account object is the authority for what is already claimed; kind-0
    // only says what the profile currently advertises.
    final claimed = [
      user?.username ?? '',
      user?.nip05.name ?? '',
    ].firstWhere((s) => s.isNotEmpty, orElse: () => '');
    _nameCtrl.text = claimed.isNotEmpty ? claimed : _sanitize(meta?.name ?? '');

    final ownedNip05 = user?.nip05.name ?? '';
    _nostrCtrl.text = ownedNip05.isNotEmpty ? ownedNip05 : _name;

    final ownedWallet = user?.wallets.firstOrNull ?? '';
    _lnCtrl.text = ownedWallet.isNotEmpty ? ownedWallet : _name;

    _nameCtrl.addListener(_onNameChanged);
    _nostrCtrl.addListener(_onNostrEdited);
    _lnCtrl.addListener(_onLnEdited);

    // Seed each row that has a value; rows already owned come back alreadySet.
    // Deferred a frame because _check calls setState.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final row in _Row.values) {
        if (_valueOf(row).isNotEmpty) _check(row);
      }
    });
  }

  /// Best-effort conversion of a display name into a legal username.
  String _sanitize(String s) {
    final stripped = s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_-]'), '');
    return stripped.substring(0, stripped.length.clamp(0, 30));
  }

  @override
  void dispose() {
    for (final t in _debounce.values) {
      t.cancel();
    }
    _nameCtrl.dispose();
    _nostrCtrl.dispose();
    _lnCtrl.dispose();
    super.dispose();
  }

  void _onNameChanged() {
    setState(() {
      _error = '';
      if (_nameStatus != AddressStatus.alreadySet) {
        _nameStatus = AddressStatus.unchecked;
      }
      // An attached row mirrors the username, so it needs rechecking too.
      if (!_nostrDetached && _nostrStatus != AddressStatus.alreadySet) {
        _nostrCtrl.text = _name;
        _nostrStatus = AddressStatus.unchecked;
      }
      if (!_lnDetached && _lnStatus != AddressStatus.alreadySet) {
        _lnCtrl.text = _name;
        _lnStatus = AddressStatus.unchecked;
      }
    });
    _schedule(_Row.name);
    if (!_nostrDetached) _schedule(_Row.nostr);
    if (!_lnDetached) _schedule(_Row.lightning);
  }

  void _onNostrEdited() {
    if (_nostrName == _name) return;
    setState(() {
      _nostrDetached = true;
      _error = '';
      if (_nostrStatus != AddressStatus.alreadySet) {
        _nostrStatus = AddressStatus.unchecked;
      }
    });
    _schedule(_Row.nostr);
  }

  void _onLnEdited() {
    if (_lnName == _name) return;
    setState(() {
      _lnDetached = true;
      _error = '';
      if (_lnStatus != AddressStatus.alreadySet) {
        _lnStatus = AddressStatus.unchecked;
      }
    });
    _schedule(_Row.lightning);
  }

  /// Restarts one row's debounce. Only that row is re-queried, so editing the
  /// NIP-05 field never costs a username or wallet lookup.
  void _schedule(_Row row) {
    _debounce[row]?.cancel();
    _failedChecks.remove(row);
    if (_valueOf(row).isEmpty) {
      // Nothing to look up; drop any in-flight result for this row.
      _seq[row] = (_seq[row] ?? 0) + 1;
      setState(() => _setStatus(row, _blankStatus(row)));
      return;
    }
    if (row == _Row.name && !_nameValid) {
      _seq[row] = (_seq[row] ?? 0) + 1;
      setState(() => _setStatus(row, AddressStatus.unchecked));
      return;
    }
    _debounce[row] = Timer(_kDebounce, () => _check(row));
  }

  String _valueOf(_Row row) => switch (row) {
    _Row.name => _name,
    _Row.nostr => _nostrName,
    _Row.lightning => _lnName,
  };

  /// A blank username or NIP-05 is simply unchecked; a blank lightning field is
  /// a deliberate opt-out.
  AddressStatus _blankStatus(_Row row) =>
      row == _Row.lightning ? AddressStatus.skipped : AddressStatus.unchecked;

  void _setStatus(_Row row, AddressStatus s) {
    switch (row) {
      case _Row.name:
        _nameStatus = s;
      case _Row.nostr:
        _nostrStatus = s;
      case _Row.lightning:
        _lnStatus = s;
    }
  }

  void _retryChecks() {
    setState(() => _error = '');
    for (final row in [..._failedChecks]) {
      _check(row);
    }
  }

  Future<IdentityWallet> _createWallet(String name) async {
    if (widget.services case final services?) {
      return services.createWallet(name);
    }
    final wallet = await HttpFunctionsRepository.createLightningWallet(name);
    return (
      lightningAddress: wallet.lightningAddress,
      nwc: wallet.nwc,
      reason: wallet.reason,
      rejected: wallet.refused,
    );
  }

  Future<void> _check(_Row row) async {
    final name = _valueOf(row);
    if (name.isEmpty || !_sameOwner) return;
    final seq = (_seq[row] ?? 0) + 1;
    _seq[row] = seq;

    setState(() {
      _failedChecks.remove(row);
      _setStatus(row, AddressStatus.checking);
    });

    late final IdentityAvailability result;
    try {
      result = await switch (row) {
        _Row.name =>
          widget.services?.checkUsername(name) ??
              HttpFunctionsRepository.checkUsernameAvailability(
                name,
                strict: true,
              ),
        _Row.nostr =>
          widget.services?.checkNip05(name) ??
              HttpFunctionsRepository.checkNip05Availability(
                name,
                strict: true,
              ),
        _Row.lightning =>
          widget.services?.checkWallet(name) ??
              HttpFunctionsRepository.checkWalletAvailability(
                name,
                strict: true,
              ),
      };
    } catch (_) {
      if (mounted && _sameOwner && seq == _seq[row] && _valueOf(row) == name) {
        setState(() {
          _failedChecks.add(row);
          _setStatus(row, AddressStatus.unchecked);
          _error = t.onboarding_claim_failed;
        });
      }
      return;
    }

    // Discard a superseded check, and one whose field moved on while in flight.
    if (!mounted || !_sameOwner || seq != _seq[row] || _valueOf(row) != name) {
      return;
    }
    setState(() {
      _setStatus(row, addressStatusOf(result));
      if (!result.available && !result.owned) {
        _error = result.reason ?? '';
      } else if (_error == (result.reason ?? '')) {
        _error = '';
      }
    });
  }

  Future<void> _claim() async {
    if (!_canClaim) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = '';
    });
    final pubkey = _ownerPubkey;
    try {
      _requireOwner();
      if (_nameStatus != AddressStatus.alreadySet) {
        final reason =
            await (widget.services?.claimUsername ??
                HttpFunctionsRepository.yakiProClaimUsername)(_name);
        _requireOwner();
        if (reason != null) {
          _fail(() => _nameStatus = AddressStatus.taken, reason);
          return;
        }
        setState(() => _nameStatus = AddressStatus.alreadySet);
      }

      // Wallet before NIP-05: it is the one claim with an external side effect
      // that cannot be undone, so it should not run after a partial failure.
      var lud16 = '';
      if (_lnStatus == AddressStatus.alreadySet) {
        lud16 = _lnAddress;
      } else if (_lnName.isNotEmpty) {
        _walletUncertain = true;
        final wallet = await _createWallet(_lnName);
        // Keep the returned credential accessible even if storage or a later step fails.
        if (wallet.nwc != null && wallet.nwc!.isNotEmpty && mounted) {
          setState(() => _nwc = wallet.nwc!);
        }
        if (wallet.nwc == null || wallet.nwc!.isEmpty) {
          _requireOwner();
          if (wallet.rejected) {
            _walletUncertain = false;
            _fail(() {
              if (wallet.reason != null) _lnStatus = AddressStatus.taken;
            }, wallet.reason);
            return;
          }
          // A failed response may follow a committed creation. Do not assert
          // that the name is taken or issue another create from this screen.
          _fail(() {}, t.onboarding_wallet_uncertain);
          return;
        }

        lud16 = wallet.lightningAddress!;
        if (widget.services case final services?) {
          await services.saveWallet(wallet.nwc!, lud16, pubkey);
        } else {
          await saveCreatedWallet(
            nwc: wallet.nwc!,
            fallbackLud16: lud16,
            pubkey: pubkey,
          );
        }
        _requireOwner();
        _walletUncertain = false;
        setState(() {
          _nwc = wallet.nwc!;
          _lnStatus = AddressStatus.alreadySet;
        });
      }

      if (_nostrStatus != AddressStatus.alreadySet) {
        final reason = widget.services == null
            ? await HttpFunctionsRepository.yakiProClaimNip05(
                name: _nostrName,
                pubkey: pubkey,
              )
            : await widget.services!.claimNip05(_nostrName, pubkey);
        _requireOwner();
        if (reason != null) {
          _fail(() => _nostrStatus = AddressStatus.taken, reason);
          return;
        }
        setState(() => _nostrStatus = AddressStatus.alreadySet);
      }

      _requireOwner();
      final existing = yakiProAuthCubit.state.user;
      if (existing != null) {
        yakiProAuthCubit.updateUser(
          existing.copyWith(
            username: _name,
            nip05: YakiProNip05(name: _nostrName, isActive: true),
            wallets: _lnName.isEmpty || existing.wallets.contains(_lnName)
                ? existing.wallets
                : [...existing.wallets, _lnName],
            onboarded: existing.onboarded,
          ),
        );
      }

      // Unchecking leaves the Nostr profile exactly as it was; the names are
      // still claimed on the account, they are just not advertised in kind-0.
      if (_overrideMetadata || !_hasConflict) {
        if (widget.services case final services?) {
          await services.publish(pubkey, lud16);
        } else {
          await _publishKind0(pubkey, lud16);
        }
        _requireOwner();
      }
      await (widget.services?.markOnboarded ??
          HttpFunctionsRepository.yakiProMarkOnboarded)();
      _requireOwner();
      final updated = yakiProAuthCubit.state.user;
      if (updated != null) {
        yakiProAuthCubit.updateUser(updated.copyWith(onboarded: true));
      }
      if (mounted) setState(() => _claimed = true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = t.onboarding_claim_failed;
        });
      }
    }
  }

  Future<void> _downloadNwc() async {
    final outcome = await shareTextFile(
      fileName: 'yaki-wallet-nwc.txt',
      content: '${t.onboarding_wallet_backup_desc}\n-----\n$_nwc',
    );
    if (outcome == TextFileShareOutcome.failed) {
      BotToastUtils.showError(t.onboarding_wallet_backup_failed);
    }
  }

  /// Stops the save, marking one row as the blocker. Rows claimed before this
  /// point keep their `alreadySet` status so a retry skips them.
  void _fail(VoidCallback markRow, String? reason) {
    setState(() {
      _saving = false;
      markRow();
      _error = reason ?? t.onboarding_claim_failed;
    });
  }

  Future<void> _publishKind0(String pubkey, String lud16) async {
    final m = metadataCubit.state.metadataCache[pubkey];
    final event = await Event.genEvent(
      kind: EventKind.METADATA,
      tags: [],
      content: jsonEncode({
        'name': m?.name ?? _name,
        'display_name': m?.displayName ?? '',
        'picture': m?.picture ?? '',
        'banner': m?.banner ?? '',
        'about': m?.about ?? '',
        'lud06': m?.lud06 ?? '',
        'lud16': lud16.isNotEmpty ? lud16 : (m?.lud16 ?? ''),
        'website': m?.website ?? '',
        'nip05': _nostrAddress.isNotEmpty ? _nostrAddress : (m?.nip05 ?? ''),
      }),
      signer: currentSigner,
    );
    if (event == null) throw StateError(t.onboarding_claim_failed);
    _requireOwner();
    final sent = await NostrFunctionsRepository.sendEvent(
      event: event,
      relays: currentUserRelayList.writes,
      setProgress: false,
    );
    _requireOwner();
    if (!sent) throw StateError(t.onboarding_claim_failed);
    final meta = Metadata.fromEvent(event);
    if (meta != null) await metadataCubit.saveMetadata(meta);
  }

  @override
  Widget build(BuildContext context) {
    return YakiGlassScaffold(
      appBar: YakiGlassNavAppBar(
        title: context.t.onboarding_title,
        // The form is gone once the names are claimed, so back means done.
        onBack: _claimed ? widget.onDone : null,
      ),
      body: SafeArea(
        top: false,
        child: ReadableColumn(
          maxWidth: 520,
          child: _claimed ? _success(context) : _fields(context),
        ),
      ),
    );
  }

  Widget _success(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              kDefaultPadding,
              yakiGlassScaffoldTopInset(context) + kDefaultPadding,
              kDefaultPadding,
              kDefaultPadding,
            ),
            children: [
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: kGreen.withValues(alpha: 0.14),
                    border: Border.all(color: kGreen.withValues(alpha: 0.4)),
                  ),
                  child: const AppIcon(
                    LucideIcons.check,
                    size: 34,
                    color: kGreen,
                  ),
                ),
              ),
              const SizedBox(height: kDefaultPadding),
              Text(
                context.t.onboarding_done_title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: kDefaultPadding / 3),
              Text(
                context.t.onboarding_done_desc,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
              const SizedBox(height: kDefaultPadding),
              _ClaimedRow(value: '$kNip05Domain/$_name'),
              const SizedBox(height: kDefaultPadding / 2),
              _ClaimedRow(value: _nostrAddress),
              if (_lnName.isNotEmpty) ...[
                const SizedBox(height: kDefaultPadding / 2),
                _ClaimedRow(value: _lnAddress),
              ],
              if (_nwc.isNotEmpty && _sameOwner) ...[
                const SizedBox(height: kDefaultPadding),
                Container(
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(
                      kDefaultPadding / 2 + 2,
                    ),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KeyRow(
                        label: context.t.onboarding_wallet_backup,
                        value: _nwc,
                        revealed: _showNwc,
                        onToggle: () => setState(() => _showNwc = !_showNwc),
                        onCopy: () {
                          Clipboard.setData(ClipboardData(text: _nwc));
                          BotToastUtils.showSuccess(context.t.nwcCopied);
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          kDefaultPadding,
                          0,
                          kDefaultPadding,
                          kDefaultPadding / 2,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.t.onboarding_wallet_backup_desc,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.highlightColor,
                              ),
                            ),
                            const SizedBox(height: kDefaultPadding / 2),
                            GestureDetector(
                              onTap: _downloadNwc,
                              behavior: HitTestBehavior.translucent,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: kDefaultPadding / 4,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AppIcon(
                                      LucideIcons.download,
                                      size: 15,
                                      color: theme.primaryColorDark,
                                    ),
                                    const SizedBox(width: kDefaultPadding / 3),
                                    Text(
                                      context.t.media_download,
                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(
                                            color: theme.primaryColorDark,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kDefaultPadding,
            kDefaultPadding / 2,
            kDefaultPadding,
            kDefaultPadding / 2,
          ),
          child: SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: widget.onDone,
              child: Text(context.t.onboarding_done_cta),
            ),
          ),
        ),
      ],
    );
  }

  Widget _fields(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        kDefaultPadding,
        yakiGlassScaffoldTopInset(context) - kDefaultPadding,
        kDefaultPadding,
        kDefaultPadding,
      ),
      children: [
        Text(
          context.t.onboarding_eyebrow.toUpperCase(),
          textAlign: TextAlign.center,
          style: theme.textTheme.labelLarge?.copyWith(
            color: kMainColor,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),

        const SizedBox(height: kDefaultPadding / 2),
        Text(
          context.t.onboarding_heading,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        Text(
          context.t.onboarding_desc,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.highlightColor,
          ),
        ),
        const SizedBox(height: kDefaultPadding),
        IdentityField(
          key: const ValueKey('onboarding-name'),
          label: context.t.onboarding_name_label,
          controller: _nameCtrl,
          status: _nameStatus,
          readOnly: _saving || _nameStatus == AddressStatus.alreadySet,
          prefix: '$kNip05Domain/',
          hint: context.t.onboarding_name_hint,
        ),
        const SizedBox(height: kDefaultPadding / 2),
        IdentityField(
          label: context.t.onboarding_nostr_address,
          controller: _nostrCtrl,
          status: _nostrStatus,
          readOnly: _saving || _nostrStatus == AddressStatus.alreadySet,
          suffix: '@$kNip05Domain',
          hint: context.t.onboarding_name_hint,
        ),
        const SizedBox(height: kDefaultPadding / 2),
        IdentityField(
          label: context.t.onboarding_lightning_address,
          controller: _lnCtrl,
          status: _lnStatus,
          readOnly: _saving || _lnStatus == AddressStatus.alreadySet,
          suffix: '@$kWalletDomain',
          hint: context.t.onboarding_name_hint,
        ),
        const SizedBox(height: kDefaultPadding / 2),
        Text(
          // A name that fails the pattern disables the button, so say why
          // rather than leaving it inert with no explanation.
          _name.isNotEmpty && !_nameValid
              ? context.t.onboarding_username_invalid
              : context.t.onboarding_username_rules,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: _name.isNotEmpty && !_nameValid
                ? Colors.red
                : theme.highlightColor,
          ),
        ),
        if (_hasConflict) ...[
          const SizedBox(height: kDefaultPadding / 2),
          _OverrideCheckbox(
            value: _overrideMetadata,
            label: _overrideLabel(context),
            description: context.t.onboarding_override_desc(
              current: [
                _existingNip05,
                _existingLud16,
              ].where((e) => e.isNotEmpty).join(' · '),
            ),
            onChanged: (v) {
              if (!_saving) setState(() => _overrideMetadata = v);
            },
          ),
        ],

        if (_error.isNotEmpty) ...[
          const SizedBox(height: kDefaultPadding / 2),
          Text(
            _error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.red, fontSize: 12),
          ),
        ],
        if (_failedChecks.isNotEmpty && !_checking && !_saving)
          TextButton(
            onPressed: _retryChecks,
            child: Text(context.t.checkout_retry),
          ),
        if (_isWalletBlocked &&
            !_saving &&
            _error != context.t.onboarding_wallet_uncertain) ...[
          const SizedBox(height: kDefaultPadding / 2),
          Text(
            context.t.onboarding_wallet_uncertain,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (_nwc.isNotEmpty && _sameOwner) ...[
          const SizedBox(height: kDefaultPadding / 2),
          KeyRow(
            label: context.t.onboarding_wallet_backup,
            value: _nwc,
            revealed: _showNwc,
            onToggle: () => setState(() => _showNwc = !_showNwc),
            onCopy: () => Clipboard.setData(ClipboardData(text: _nwc)),
          ),
          Text(context.t.onboarding_wallet_backup_desc),
          TextButton(
            onPressed: _downloadNwc,
            child: Text(context.t.media_download),
          ),
        ],
        _actions(context),
      ],
    );
  }

  String _overrideLabel(BuildContext context) {
    if (_existingNip05.isNotEmpty && _existingLud16.isNotEmpty) {
      return context.t.onboarding_override_both;
    }
    return _existingNip05.isNotEmpty
        ? context.t.onboarding_override_nip05
        : context.t.onboarding_override_lud16;
  }

  Widget _actions(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding,
        kDefaultPadding / 2,
        kDefaultPadding,
        kDefaultPadding / 2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            child: _saving
                ? Padding(
                    padding: const EdgeInsets.all(kDefaultPadding / 2),
                    child: Center(
                      child: SpinKitCircle(
                        color: Theme.of(context).primaryColor,
                        size: 28,
                      ),
                    ),
                  )
                // Faded rather than themed-disabled, so the greying reads as a
                // state of this button rather than a different button.
                : AnimatedOpacity(
                    opacity: _canClaim ? 1 : 0.4,
                    duration: const Duration(milliseconds: 150),
                    child: TextButton(
                      onPressed: _canClaim ? _claim : null,
                      child: Text(context.t.onboarding_claim),
                    ),
                  ),
          ),

          if (widget.onSkip != null && !_saving) ...[
            const SizedBox(height: kDefaultPadding / 4),
            GestureDetector(
              onTap: () {
                if (!_sameOwner) return;
                unawaited(
                  (widget.services?.markOnboarded ??
                          HttpFunctionsRepository.yakiProMarkOnboarded)()
                      .catchError((_) {}),
                );
                widget.onSkip!();
              },
              behavior: HitTestBehavior.translucent,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding / 2,
                  vertical: kDefaultPadding / 4,
                ),
                width: double.infinity,
                alignment: Alignment.center,
                child: Text(
                  context.t.onboarding_maybe_later,
                  style: Theme.of(context).textTheme.labelLarge!.copyWith(
                    color: Theme.of(context).primaryColorDark,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClaimedRow extends StatelessWidget {
  const _ClaimedRow({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2 + 2,
        vertical: kDefaultPadding / 2 + 2,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          const AppIcon(LucideIcons.check, size: 15, color: kGreen),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _OverrideCheckbox extends StatelessWidget {
  const _OverrideCheckbox({
    required this.value,
    required this.label,
    required this.description,
    required this.onChanged,
  });

  final bool value;
  final String label;
  final String description;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(kDefaultPadding / 2),
      child: Padding(
        padding: const EdgeInsets.all(kDefaultPadding / 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: Checkbox(
                value: value,
                visualDensity: VisualDensity.compact,
                onChanged: (v) => onChanged(v ?? false),
              ),
            ),
            const SizedBox(width: kDefaultPadding / 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
