enum RestoredSignerKind { amber, remote, local, none }

/// Amber is only the signer for accounts that were logged in through Amber;
/// Google/Bunker accounts are external too, but must keep their remote signer
/// even when Amber happens to be installed.
RestoredSignerKind selectRestoredSigner({
  required bool isExternal,
  required bool isAmberAccount,
  required bool amberInstalled,
  required bool hasRemoteSigner,
}) {
  if (!isExternal) return RestoredSignerKind.local;
  if (isAmberAccount && amberInstalled) return RestoredSignerKind.amber;
  if (hasRemoteSigner) return RestoredSignerKind.remote;
  return RestoredSignerKind.none;
}
