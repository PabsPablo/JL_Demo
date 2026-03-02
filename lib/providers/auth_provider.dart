import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/auth_state.dart';
import '../globals.dart';
import '../services/http_service.dart';

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(AuthState()) {
    _restoreSession();
  }

  final HttpService _httpService = HttpService();

  Future<void> _restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");

      state = state.copyWith(
        isInitialized: true,
        token: (token != null && token.isNotEmpty) ? token : null,
      );
    } catch (_) {
      state = state.copyWith(isInitialized: true);
    }
  }

  Future<void> login(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _httpService.request(
        method: RequestMethod.post,
        url: '$appDomain/api/auth/login',
        body: {"email": email, "password": password},
      );

      Map<String, dynamic> data = {};
      if (response.body.isNotEmpty) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            data = decoded;
          }
        } catch (_) {}
      }

      if (response.statusCode == 200) {
        final token = data["token"]?.toString();

        if (token == null || token.isEmpty) {
          state = state.copyWith(
            isLoading: false,
            error: "Invalid login response",
          );
          return;
        }

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString("token", token);

        state = state.copyWith(isLoading: false, token: token);
      } else {
        state = state.copyWith(
          isLoading: false,
          clearToken: true,
          error:
              data["message"]?.toString() ??
              "Login failed (${response.statusCode})",
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        clearToken: true,
        error: "Unable to connect. Please try again.",
      );
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove("token");

    state = AuthState(isInitialized: true);
  }

  @override
  void dispose() {
    _httpService.dispose();
    super.dispose();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
