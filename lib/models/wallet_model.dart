import 'dart:convert';

import 'package:equatable/equatable.dart';

import '../utils/utils.dart';
import 'identity_models.dart';

/// Kind of a NWC wallet entry. Matches `mobile-app`'s `NostrWalletConnectKind`.
const kNwcWalletKind = 1;

/// A NWC connection the user has linked. Persisted as a subset of mobile-app's
/// `NostrWalletConnectModel` — same key names, so the missing fields (relays,
/// secret, walletPubkey, permissions) can be filled in later without a rename.
/// yaki_pro never spends from the wallet, so parsing the URI is not needed.
///
/// The shared shape does not make the payload portable: mobile-app's `fromMap`
/// hard-casts those missing fields, and one entry written here would fail its
/// whole parse. Each app keeps its own secure storage, so nothing crosses over.
class NwcWalletModel extends Equatable {
  const NwcWalletModel({
    required this.id,
    required this.lud16,
    required this.connectionString,
  });

  factory NwcWalletModel.fromMap(Map<String, dynamic> map) => NwcWalletModel(
    id: map['id']?.toString() ?? '',
    lud16: map['lud16']?.toString() ?? '',
    connectionString: map['connectionString']?.toString() ?? '',
  );

  final String id;
  final String lud16;
  final String connectionString;

  Map<String, dynamic> toMap() => {
    'id': id,
    'kind': kNwcWalletKind,
    'lud16': lud16,
    'connectionString': connectionString,
  };

  @override
  List<Object?> get props => [id, lud16, connectionString];
}

/// The `lud16` query parameter of a NWC URI, empty when absent or unparsable.
/// It is what the wallet itself advertises, so it wins over any address the
/// creation response returned separately.
String lud16FromNwc(String nwc) {
  try {
    return Uri.parse(nwc).queryParameters['lud16'] ?? '';
  } catch (_) {
    return '';
  }
}

/// [pubkey]'s wallets out of the stored `{pubkey: [wallet]}` payload, oldest
/// first. Unreadable storage reads as no wallets — the caller cannot repair it,
/// and an exception here would take the whole sheet down.
List<NwcWalletModel> parseNwcWallets(String raw, String pubkey) {
  if (raw.isEmpty) return [];

  try {
    final all = jsonDecode(raw) as Map;

    return [
      for (final w in (all[pubkey] as List? ?? []))
        if (w is Map && w['kind'] == kNwcWalletKind)
          NwcWalletModel.fromMap(Map<String, dynamic>.from(w)),
    ];
  } catch (e) {
    lg.i('Error parsing wallets: $e');
    return [];
  }
}

/// [raw] with [wallet] appended under [pubkey]. Any entry carrying the same
/// connection string is dropped first, so re-adding a wallet does not duplicate
/// it. Other pubkeys' lists are carried through untouched.
String upsertNwcWallet(String raw, String pubkey, NwcWalletModel wallet) {
  if (pubkey.isEmpty) throw ArgumentError('Wallet owner is required');
  final Map<String, dynamic> all;
  try {
    all = raw.isEmpty ? {} : Map<String, dynamic>.from(jsonDecode(raw) as Map);
    if (all[pubkey] != null && all[pubkey] is! List) {
      throw const FormatException('Invalid wallet list');
    }
  } catch (_) {
    throw const FormatException(
      'Cannot safely update unreadable wallet storage',
    );
  }

  all[pubkey] = [
    ...?(all[pubkey] as List?)?.where(
      (w) => !(w is Map && w['connectionString'] == wallet.connectionString),
    ),
    wallet.toMap(),
  ];

  return jsonEncode(all);
}

/// [raw] with the entry carrying [connectionString] dropped from [pubkey]'s
/// list. Matching on the connection string rather than the id is what lets the
/// legacy wallet be removed too — its id is synthesised at read time, so it
/// matches nothing stored.
String removeNwcWallet(String raw, String pubkey, String connectionString) {
  final all = <String, dynamic>{};

  try {
    if (raw.isNotEmpty) {
      all.addAll(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    }
  } catch (e) {
    lg.i('Error parsing wallets: $e');
    return raw;
  }

  all[pubkey] = [
    ...?(all[pubkey] as List?)?.where(
      (w) => !(w is Map && w['connectionString'] == connectionString),
    ),
  ];

  return jsonEncode(all);
}

/// Every wallet stored for the active signer. The legacy single wallet carries
/// no address of its own, so the account's claimed wallet name stands in.
Future<List<NwcWalletModel>> loadNwcWallets() {
  final claimed = yakiProAuthCubit.state.user?.wallets ?? const <String>[];

  return localDatabaseRepository.getNwcWallets(
    currentSigner?.getPublicKey() ?? '',
    legacyLud16: claimed.isEmpty ? '' : '${claimed.first}@$kWalletDomain',
  );
}

/// Stores a freshly created wallet under the active pubkey. [fallbackLud16] is
/// the address the creation call returned, used only when the URI carries none.
Future<void> saveCreatedWallet({
  required String nwc,
  required String fallbackLud16,
  String? pubkey,
}) async {
  final lud16 = lud16FromNwc(nwc).isNotEmpty
      ? lud16FromNwc(nwc)
      : fallbackLud16;

  await localDatabaseRepository.addNwcWallet(
    pubkey ?? currentSigner?.getPublicKey() ?? '',
    NwcWalletModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      lud16: lud16,
      connectionString: nwc,
    ),
  );
}
