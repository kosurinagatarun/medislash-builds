import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/api_response.dart';
import 'package:medislashapk/core/auth/session_user.dart';
import 'package:medislashapk/core/storage/secure_storage.dart';

final authStateProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(ref),
);

final class AuthState {
  const AuthState({
    this.user,
    this.loading = false,
    this.sessionExpired = false,
  });

  final SessionUser? user;
  final bool loading;
  final bool sessionExpired;

  bool get isLoggedIn => user != null && user!.token.isNotEmpty;

  AuthState copyWith({
    SessionUser? user,
    bool? loading,
    bool? sessionExpired,
    bool clearUser = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      loading: loading ?? this.loading,
      sessionExpired: sessionExpired ?? this.sessionExpired,
    );
  }
}

final class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._ref) : super(const AuthState());

  final Ref _ref;

  Future<void> bootstrap() async {
    state = state.copyWith(loading: true);
    final user = await SessionUser.loadPersisted();
    if (user != null && user.token.isNotEmpty) {
      state = AuthState(user: user);
      await _refreshUser();
    } else {
      state = const AuthState();
    }
  }

  Future<void> _refreshUser() async {
    final current = state.user;
    if (current == null) return;
    try {
      final api = _ref.read(apiClientProvider);
      final res = await api.post(
        ApiEndpoints.reLoginPhone,
        auth: true,
        data: {
          if (current.phone != null && current.phone!.isNotEmpty) 'phone': current.phone,
        },
      );
      if (res.isSuccessful && res.data is Map) {
        final merged = {
          ...current.raw,
          ...Map<String, dynamic>.from(res.data as Map),
          'token': res.token ?? current.token,
        };
        final updated = SessionUser.fromJson(merged);
        await updated.persist();
        state = AuthState(user: updated);
      }
    } catch (_) {
      // Keep cached session if refresh fails offline.
    }
  }

  Future<ApiResponse> sendOtp(String phone, String isdCode) {
    return _ref.read(apiClientProvider).post(
          ApiEndpoints.sendLoginOtp,
          data: {'phone': phone, 'isd_code': isdCode},
          auth: false,
        );
  }

  Future<SessionUser> loginWithOtp(
    String phone,
    String isdCode,
    String otp,
  ) async {
    final res = await _ref.read(apiClientProvider).post(
          ApiEndpoints.loginPhone,
          data: {'phone': phone, 'isd_code': isdCode, 'otp': otp},
          auth: false,
        );
    if (!res.isSuccessful || res.data is! Map<String, dynamic>) {
      throw ApiException(res.message ?? 'Could not sign in');
    }
    final user = SessionUser.fromJson({
      ...(res.data as Map<String, dynamic>),
      'token': res.token,
    });
    await user.persist();
    state = AuthState(user: user);
    return user;
  }

  Future<void> updateProfile(Map<String, dynamic> payload) async {
    final user = state.user;
    if (user == null) throw ApiException('Not logged in');
    final res = await _ref.read(apiClientProvider).post(
          ApiEndpoints.updateUser,
          data: {...payload, 'id': user.id, 'user_id': user.id},
          auth: true,
        );
    if (!res.isSuccessful) {
      throw ApiException(res.message ?? 'Could not update profile');
    }
    final remote = res.mapData ?? (res.data is Map ? Map<String, dynamic>.from(res.data as Map) : null);
    final updated = SessionUser.fromJson({
      ...user.raw,
      ...payload,
      if (remote != null) ...remote,
      'token': user.token,
      'id': user.id,
    });
    await updated.persist();
    state = AuthState(user: updated);
    await _refreshUser();
  }

  Future<void> deleteAccount() async {
    final user = state.user;
    if (user == null) throw ApiException('Not logged in');
    final res = await _ref.read(apiClientProvider).post(
          ApiEndpoints.deleteMyAccount,
          data: const {},
          auth: true,
        );
    if (!res.isSuccessful) {
      throw ApiException(res.message ?? 'Could not delete account');
    }
    await SecureStorage.clearSession();
    state = const AuthState();
  }

  /// The server rejected the saved sign-in. Sign out once and ask the user to sign in again.
  /// Clearing the user stops every signed-in screen from asking again with the rejected token,
  /// which otherwise loops (each state change reloads them, they fail, and mark expiry again).
  void markSessionExpired() {
    if (state.sessionExpired || !state.isLoggedIn) return;
    SecureStorage.clearSession();
    state = const AuthState(sessionExpired: true);
  }

  Future<void> logout() async {
    final token = state.user?.token;
    await SecureStorage.clearSession();
    state = const AuthState();
    // Tell the server too, so the old sign-in and its notifications stop. Never holds up logging out.
    if (token != null && token.isNotEmpty) unawaited(_ref.read(apiClientProvider).revokeToken(token));
  }

  void clearSessionExpiredFlag() {
    if (!state.sessionExpired) return;
    state = state.copyWith(sessionExpired: false);
  }
}
