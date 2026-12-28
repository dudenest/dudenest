import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../auth/auth_service.dart';
import '../auth/auth_browser.dart';
import '../auth/connect_ticket.dart';
import '../auth/session_store.dart';

// Direct-mode Google Drive auth — BACKEND-ASSISTED (nie GIS). Zgoda robiona przez REDIRECT do
// api.dudenest.com (jak login Dudenest), backend trzyma refresh token i mintuje access tokeny.
// Zysk vs GIS: ZERO popupu (redirect zamiast popupu, którego przeglądarka nie blokuje) i /photos
// ładuje się od razu na KAŻDYM loginie (backend odnawia token po stronie serwera — parytet z relay).
// Bajty plików nadal Flutter→Drive wprost; backendowe jest tylko pozyskanie tokenu.

const _apiBase = 'https://api.dudenest.com';

// Cache access tokenu per uid (Dudenest). Backend zwraca ~1h token; cache'ujemy z marginesem.
String? _cachedToken;
DateTime? _cachedExpiry;
String? _cachedUid;

String? _uid() => AuthService().user?.id;
bool _valid() =>
    _cachedToken != null && _cachedExpiry != null &&
    DateTime.now().isBefore(_cachedExpiry!.subtract(const Duration(seconds: 60)));

Future<String> _dudenestJwt() async => await SessionStore.read() ?? '';

/// Ważny token dla BIEŻĄCEGO usera w cache? (bez sieci). Pełną prawdę daje [getDriveAccessToken].
Future<bool> hasValidDriveToken() async {
  final uid = _uid();
  return uid != null && _cachedUid == uid && _valid();
}

/// Access token drive.file dla bieżącego usera. Cache → backend GET (ciche, bez popupu).
/// [silent]/[hint] zachowane dla zgodności sygnatury (backend jest z natury cichy). Rzuca
/// `not_connected` gdy backend nie ma refresh tokena (→ ekran pokazuje „Connect" = redirect).
Future<String> getDriveAccessToken({bool silent = false, String? hint}) async {
  final uid = _uid();
  if (uid != null && _cachedUid == uid && _valid()) return _cachedToken!;
  final jwt = await _dudenestJwt();
  final resp = await http.get(
    Uri.parse('$_apiBase/api/v1/direct/google/token'),
    headers: {'Authorization': 'Bearer $jwt'},
  );
  if (resp.statusCode == 404) {
    throw StateError('not_connected'); // brak refresh tokena → brama Connect (redirect)
  }
  if (resp.statusCode != 200) {
    throw StateError('drive token fetch failed: HTTP ${resp.statusCode}');
  }
  final data = jsonDecode(resp.body) as Map<String, dynamic>;
  final tok = data['access_token'] as String?;
  if (tok == null || tok.isEmpty) throw StateError('no access_token in response');
  _cachedToken = tok;
  _cachedUid = uid;
  _cachedExpiry = DateTime.now().add(Duration(seconds: (data['expires_in'] as num?)?.toInt() ?? 3000));
  return tok;
}

/// Wyczyść cache (token żyje w backendzie; przy Sign out czyścimy tylko lokalny cache — nie kasujemy
/// refresh tokena, żeby ponowny login tego samego usera łączył od razu; to jest źródło parytetu z relay).
Future<void> clearDriveToken() async {
  _cachedToken = null;
  _cachedExpiry = null;
  _cachedUid = null;
}

/// Pierwsze podłączenie przez zgodę Google na stronie backendu (NIE popup).
/// Web: pełnostronicowy redirect; po powrocie (`?drive=connected`) apka startuje od nowa → zwraca false.
/// Natywnie: przeglądarka systemowa; true = konto podłączone, false = user zamknął przeglądarkę.
Future<bool> connectDrive() async {
  final ticket = await fetchConnectTicket(_apiBase, await _dudenestJwt());
  final back = await openAuthPage('$_apiBase/auth/google/drive'
      '?ticket=${Uri.encodeComponent(ticket)}&return_url=${Uri.encodeComponent(authReturnUrl('drive'))}');
  return back?.queryParameters['drive'] == 'connected';
}
