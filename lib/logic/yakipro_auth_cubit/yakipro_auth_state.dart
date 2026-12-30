part of 'yakipro_auth_cubit.dart';

enum YakiProAuthStatus {
  unknown,
  loggedOut,
  loggingIn,
  loggedIn,

  /// The account is on this device, but our server has not answered yet, so the
  /// session and the plan are not known.
  offline,
  error,
}

/// Why the user is on the login screen with an account on the device.
enum LoginFailure {
  noAnswer,
  refused,

  /// The key could not sign: a signer app or a remote signer did not answer.
  signer,

  /// The session is over and only the user can start a new one.
  sessionEnded,
}

class YakiProAuthState extends Equatable {
  final YakiProAuthStatus status;
  final String? pubkey;

  /// Set only while [status] is [YakiProAuthStatus.error].
  final LoginFailure? failure;
  final YakiProUser? user;
  // True once the first subscription-status fetch (with access_blocked) has
  // resolved, so the UI can hold on a splash instead of flashing HomeScreen
  // before the blocking check is known.
  final bool subscriptionChecked;

  const YakiProAuthState({
    this.status = YakiProAuthStatus.unknown,
    this.pubkey,
    this.failure,
    this.user,
    this.subscriptionChecked = false,
  });

  bool get isLoggedIn => status == YakiProAuthStatus.loggedIn;
  bool get isOffline => status == YakiProAuthStatus.offline;
  bool get isLoading => status == YakiProAuthStatus.loggingIn;

  /// A new [status] drops the old [failure].
  YakiProAuthState copyWith({
    YakiProAuthStatus? status,
    String? pubkey,
    LoginFailure? failure,
    YakiProUser? user,
    bool? subscriptionChecked,
  }) {
    return YakiProAuthState(
      status: status ?? this.status,
      pubkey: pubkey ?? this.pubkey,
      failure: failure ?? (status == null ? this.failure : null),
      user: user ?? this.user,
      subscriptionChecked: subscriptionChecked ?? this.subscriptionChecked,
    );
  }

  @override
  List<Object?> get props => [
    status,
    pubkey,
    failure,
    user,
    subscriptionChecked,
  ];
}
