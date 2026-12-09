import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/token_store.dart';
import '../state/app_state.dart';

class AuthUser {
  AuthUser({
    required this.id,
    required this.email,
    this.fullName,
    this.avatar,
    this.tier = 'free',
  });

  final String id;
  final String email;
  final String? fullName;
  final String? avatar; // photo (data URL), na ho to null
  final String tier;

  factory AuthUser.fromJson(Map<String, dynamic> j) => AuthUser(
        id: j['id'].toString(),
        email: (j['email'] ?? '').toString(),
        fullName: j['full_name']?.toString(),
        avatar: j['avatar'] as String?,
        tier: (j['membership_tier'] ?? 'free').toString(),
      );
}

/// App khulne par login ki halat.
enum SessionState { signedOut, signedIn, offline }

class AuthService extends ChangeNotifier {
  AuthService(this.api, this.tokens);

  final ApiClient api;
  final TokenStore tokens;

  AuthUser? user;
  bool get signedIn => user != null;

  /// App start par: tokens hon to /auth/me se check karo (access token expire ho
  /// to ApiClient khud refresh kar leta hai).
  Future<SessionState> restore() async {
    await tokens.load();
    if (!tokens.hasSession) return SessionState.signedOut;
    try {
      user = AuthUser.fromJson(await api.get('/auth/me') as Map<String, dynamic>);
      notifyListeners();
      return SessionState.signedIn;
    } on ApiException catch (e) {
      if (e.isNetwork || e.status >= 500) return SessionState.offline;
      await tokens.clear();
      return SessionState.signedOut;
    }
  }

  Future<AuthUser> login(String email, String password) async {
    final j = await api.post(
      '/auth/login',
      body: {'email': email.trim().toLowerCase(), 'password': password},
      auth: false,
    ) as Map<String, dynamic>;
    await tokens.save(
      access: j['access_token'] as String,
      refresh: j['refresh_token'] as String,
    );
    final me = AuthUser.fromJson(await api.get('/auth/me') as Map<String, dynamic>);
    user = me;
    notifyListeners();
    return me;
  }

  Future<AuthUser> register({required String name, required String email, required String password}) async {
    await api.post(
      '/auth/register',
      body: {'email': email.trim().toLowerCase(), 'password': password, 'full_name': name.trim()},
      auth: false,
    );
    try {
      return await login(email, password);
    } on ApiException catch (e) {
      // Account ban chuka hai, sirf login nahi ho saka
      throw ApiException(e.status, 'Your account was created, but we could not log you in. Please log in.',
          code: e.code, retryAfter: e.retryAfter);
    }
  }

  /// Backend hamesha same jawab deta hai, chahe email registered ho ya na ho.
  Future<void> forgotPassword(String email) async {
    await api.post('/auth/forgot-password', body: {'email': email.trim().toLowerCase()}, auth: false);
  }

  /// Dhyan: backend logout par us user ke saare devices ke tokens invalid kar deta hai.
  Future<void> logout() async {
    try {
      if (tokens.access != null) await api.post('/auth/logout');
    } catch (_) {
      // server tak na pahunche to bhi is phone se logout ho jana chahiye
    }
    await tokens.clear();
    user = null;
    notifyListeners();
  }

  /// Account backend se hamesha ke liye delete (204).
  Future<void> deleteAccount() async {
    await api.delete('/users/me');
    await tokens.clear();
    user = null;
    notifyListeners();
  }

  /// Naam badlo (PATCH /users/me).
  Future<void> updateName(String name) async {
    final j = await api.patch('/users/me', body: {'full_name': name.trim()}) as Map<String, dynamic>;
    user = AuthUser.fromJson(j);
    notifyListeners();
  }

  /// Refresh fail hone par (ApiClient.onSessionExpired se) bulaya jata hai.
  void handleSessionLost() {
    user = null;
    notifyListeners();
  }

  /// Backend par profile ho to AppState me daal do (true). Na ho to false
  /// (naya user, onboarding karni hogi) aur naam/email set kar do.
  Future<bool> loadProfileInto(AppState state) async {
    try {
      final j = await api.get('/users/profile') as Map<String, dynamic>;
      state.applyBackendProfile(j, name: user?.fullName, email: user?.email);
      return true;
    } on ApiException catch (e) {
      if (e.status == 404) {
        state.updateProfile((p) {
          final n = user?.fullName;
          if (n != null && n.trim().isNotEmpty) p.name = n.trim();
          final em = user?.email;
          if (em != null && em.isNotEmpty) p.email = em;
        });
        return false;
      }
      rethrow;
    }
  }
}
