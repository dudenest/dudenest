import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Token sesji (JWT, 30 dni). Android: szyfrowany kluczem z Keystore, iOS: Keychain bez kopii na inne
/// urządzenia. Web: localStorage jak dotąd (przeglądarka nie ma odpowiednika).
class SessionStore {
  static const _kToken = 'auth_token';
  static const _kInstalled = 'secure_session_ready';
  static const _secure = FlutterSecureStorage(
      iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device));

  static Future<String?> read() async {
    final prefs = await SharedPreferences.getInstance();
    if (kIsWeb) return prefs.getString(_kToken);
    await _prepare(prefs);
    try {
      return await _secure.read(key: _kToken);
    } on PlatformException {
      return null; // klucz nie do odczytania (np. po przywróceniu telefonu) → ponowne logowanie
    }
  }

  static Future<void> write(String token) async {
    final prefs = await SharedPreferences.getInstance();
    if (kIsWeb) { await prefs.setString(_kToken, token); return; }
    await _prepare(prefs);
    await _secure.write(key: _kToken, value: token);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kToken);
    if (!kIsWeb) await _secure.delete(key: _kToken);
  }

  // Pierwsze użycie po instalacji: Keychain na iOS przeżywa odinstalowanie, więc stara sesja jest kasowana.
  // Token z wersji, które trzymały go w SharedPreferences, jest przenoszony.
  static Future<void> _prepare(SharedPreferences prefs) async {
    if (prefs.getBool(_kInstalled) == true) return;
    final old = prefs.getString(_kToken);
    old == null ? await _secure.delete(key: _kToken) : await _secure.write(key: _kToken, value: old);
    await prefs.remove(_kToken);
    await prefs.setBool(_kInstalled, true);
  }
}
