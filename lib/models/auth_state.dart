class AuthState {
  final bool isInitialized;
  final bool isLoading;
  final String? error;
  final String? token;

  AuthState({
    this.isInitialized = false,
    this.isLoading = false,
    this.error,
    this.token,
  });

  AuthState copyWith({
    bool? isInitialized,
    bool? isLoading,
    String? error,
    String? token,
    bool clearToken = false,
  }) {
    return AuthState(
      isInitialized: isInitialized ?? this.isInitialized,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      token: clearToken ? null : (token ?? this.token),
    );
  }
}
