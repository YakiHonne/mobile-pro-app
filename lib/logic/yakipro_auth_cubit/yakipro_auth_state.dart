part of 'yakipro_auth_cubit.dart';

enum YakiProAuthStatus { unknown, loggedOut, loggingIn, loggedIn, error }

class YakiProAuthState extends Equatable {
  final YakiProAuthStatus status;
  final String? pubkey;
  final String? errorMessage;
  final YakiProUser? user;
  // True once the first subscription-status fetch (with access_blocked) has
  // resolved, so the UI can hold on a splash instead of flashing HomeScreen
  // before the blocking check is known.
  final bool subscriptionChecked;

  const YakiProAuthState({
    this.status = YakiProAuthStatus.unknown,
    this.pubkey,
    this.errorMessage,
    this.user,
    this.subscriptionChecked = false,
  });

  bool get isLoggedIn => status == YakiProAuthStatus.loggedIn;
  bool get isLoading => status == YakiProAuthStatus.loggingIn;

  YakiProAuthState copyWith({
    YakiProAuthStatus? status,
    String? pubkey,
    String? errorMessage,
    YakiProUser? user,
    bool? subscriptionChecked,
  }) {
    return YakiProAuthState(
      status: status ?? this.status,
      pubkey: pubkey ?? this.pubkey,
      errorMessage: errorMessage ?? this.errorMessage,
      user: user ?? this.user,
      subscriptionChecked: subscriptionChecked ?? this.subscriptionChecked,
    );
  }

  @override
  List<Object?> get props => [
    status,
    pubkey,
    errorMessage,
    user,
    subscriptionChecked,
  ];
}
