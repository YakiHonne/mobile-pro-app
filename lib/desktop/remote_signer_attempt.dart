/// Fences delayed remote-signer work across identity transitions.
class RemoteSignerAttempt<T extends Object> {
  RemoteSignerAttempt({
    required this.currentSigner,
    required this.revision,
    required this.isActive,
  }) : _initialSigner = currentSigner(),
       _initialRevision = revision();

  final T? Function() currentSigner;
  final int Function() revision;
  final bool Function() isActive;
  final T? _initialSigner;
  final int _initialRevision;
  T? _adopted;
  int? _adoptedRevision;

  bool get isCurrent =>
      isActive() &&
      ((_initialRevision == revision() &&
              identical(_initialSigner, currentSigner())) ||
          (_adopted != null &&
              _adoptedRevision == revision() &&
              identical(_adopted, currentSigner())));

  void adopt(T signer) {
    if (isActive() && identical(currentSigner(), signer)) {
      _adopted = signer;
      _adoptedRevision = revision();
    }
  }
}
