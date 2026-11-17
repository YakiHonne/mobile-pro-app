enum ExternalSignerSelection { amber, remote, unavailable }

ExternalSignerSelection selectExternalSigner({
  required bool isAmber,
  required bool amberAvailable,
  required bool remoteAvailable,
}) {
  if (isAmber) {
    return amberAvailable
        ? ExternalSignerSelection.amber
        : ExternalSignerSelection.unavailable;
  }
  return remoteAvailable
      ? ExternalSignerSelection.remote
      : ExternalSignerSelection.unavailable;
}
