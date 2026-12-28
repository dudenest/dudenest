import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_browser.dart';
import 'pkce.dart';
import 'session_store.dart';
import 'web_utils.dart';
import 'user_model.dart';
import '../analytics/analytics.dart';

// OAuth flow: Flutter → api.dudenest.com/auth/{provider} → Google/GitHub/Apple
//             → api.dudenest.com/auth/callback → dudenest.com?token=JWT&user=base64(JSON)
// Backend required endpoints (Go, api.dudenest.com):
//   GET /auth/google   — redirect to Google OAuth
//   GET /auth/github   — redirect to GitHub OAuth
//   GET /auth/apple    — redirect to Apple OAuth
//   GET /auth/callback — exchanges code for JWT, redirects to app with ?token=JWT&user=base64(JSON)
//   POST /auth/native/exchange — mobile/desktop: {code, code_verifier} → {token, user}

const _apiBase = 'https://api.dudenest.com';
const _kUser = 'auth_user';
const _kPendingProvider = 'pending_oauth_provider';
bool shouldTrackGoogleLogin(String? provider) => provider == 'google';

class AuthService {
  static final AuthService _i = AuthService._();
  factory AuthService() => _i;
  AuthService._();

  String? _token;
  AuthUser? _user;

  String? get token => _token;
  AuthUser? get user => _user;
  bool get isLoggedIn => _token != null;
  bool get isDemo => _user?.demo == true;
  String? signInError; // message for the login screen after a refused web sign-in (?error=…)

  static String signInErrorText(String reason) => switch (reason) {
    'access_denied' => 'Sign-in was cancelled.',
    'session_expired' => 'This sign-in expired or was started in another browser. Please try again.',
    _ => 'Sign-in failed. Please try again.',
  };

  // Called at app startup — loads token from SessionStore + handles OAuth callback in URL
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = await SessionStore.read();
    final userJson = prefs.getString(_kUser);
    if (userJson != null) {
      try { _user = AuthUser.fromJson(jsonDecode(userJson) as Map<String, dynamic>); } catch (_) {}
    }
    // OAuth callback: ?token=JWT&user=base64url(JSON)
    final uri = Uri.parse(getLocationHref());
    final callbackToken = uri.queryParameters['token'];
    final callbackUser = uri.queryParameters['user'];
    if (callbackToken != null) {
      await _saveSession(callbackToken, callbackUser);
      if (shouldTrackGoogleLogin(prefs.getString(_kPendingProvider))) Analytics.event('login', {'method': 'google'});
      await prefs.remove(_kPendingProvider);
      historyReplaceState(uri.replace(queryParameters: {}).toString()); // clean URL
    } else if (uri.queryParameters['error'] != null) {
      signInError = signInErrorText(uri.queryParameters['error']!);
      await prefs.remove(_kPendingProvider);
      historyReplaceState(uri.replace(queryParameters: {}).toString());
    } else if (uri.queryParameters['demo'] == '1' && !isLoggedIn) {
      // Deep link ?demo=1 (landing CTA): start a demo session automatically.
      try { await signInDemo(); } catch (_) {}
      historyReplaceState(uri.replace(queryParameters: {}).toString());
    }
  }

  // Demo login: POST /auth/demo returns {token, user} for a shared throwaway session.
  Future<void> signInDemo() async {
    final resp = await http.post(Uri.parse('$_apiBase/auth/demo'));
    if (resp.statusCode != 200) {
      throw Exception('Demo unavailable (${resp.statusCode})');
    }
    await _storeSession(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  Future<void> _saveSession(String token, String? userBase64) async {
    _token = token;
    if (userBase64 != null) {
      try {
        final json = utf8.decode(base64Url.decode(base64Url.normalize(userBase64)));
        _user = AuthUser.fromJson(jsonDecode(json) as Map<String, dynamic>);
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await SessionStore.write(token);
    if (_user != null) await prefs.setString(_kUser, jsonEncode(_user!.toJson()));
  }

  // Web: redirects the browser to backend OAuth — page navigates away and returns with ?token=JWT (→ false).
  // Native: system browser + PKCE; true = signed in, false = user closed the browser. Throws on failure.
  Future<bool> signInWith(String provider) async {
    final prefs = await SharedPreferences.getInstance();
    final start = '$_apiBase/auth/$provider?return_url=${Uri.encodeComponent(authReturnUrl('auth'))}';
    if (kIsWeb) {
      await prefs.setString(_kPendingProvider, provider);
      await openAuthPage(start);
      return false;
    }
    final pkce = Pkce.generate();
    final back = await openAuthPage('$start&code_challenge=${pkce.challenge}');
    if (back == null || back.queryParameters['error'] == 'access_denied') return false;
    final code = back.queryParameters['code'];
    if (code == null || code.isEmpty) throw StateError('no code in OAuth callback');
    await _exchangeNativeCode(code, pkce.verifier);
    return true;
  }

  Future<void> _exchangeNativeCode(String code, String verifier) async {
    final resp = await http.post(Uri.parse('$_apiBase/auth/native/exchange'),
        headers: {'Content-Type': 'application/json'}, body: jsonEncode({'code': code, 'code_verifier': verifier}));
    if (resp.statusCode != 200) throw StateError('sign-in exchange failed: HTTP ${resp.statusCode}');
    await _storeSession(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  // Saves a {token, user} response (demo login, native exchange).
  Future<void> _storeSession(Map<String, dynamic> j) async {
    _token = j['token'] as String?;
    final u = j['user'] as Map<String, dynamic>?;
    if (u != null) _user = AuthUser.fromJson(u);
    final prefs = await SharedPreferences.getInstance();
    if (_token != null) await SessionStore.write(_token!);
    if (_user != null) await prefs.setString(_kUser, jsonEncode(_user!.toJson()));
  }

  Future<void> signOut() async {
    _token = null;
    _user = null;
    final prefs = await SharedPreferences.getInstance();
    await SessionStore.clear();
    await prefs.remove(_kUser);
    await prefs.remove(_kPendingProvider);
  }
}
