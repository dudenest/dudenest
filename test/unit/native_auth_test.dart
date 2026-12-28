import 'dart:convert';
import 'package:dudenest/core/auth/auth_browser.dart';
import 'package:dudenest/core/auth/auth_service.dart';
import 'package:dudenest/core/auth/pkce.dart';
import 'package:dudenest/core/auth/session_store.dart';
import 'package:dudenest/core/oauth/google_drive_auth.dart';
import 'package:dudenest/core/storage/direct_account.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Logowanie i podłączanie Drive w aplikacji natywnej (Android/iOS): przeglądarka systemowa + PKCE.
// Przeglądarka podmieniona przez debugAuthPageOpener, backend przez MockClient.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AuthService().signOut();
  });
  tearDown(() => debugAuthPageOpener = null);

  test('PKCE S256 zgodne z wektorem z RFC 7636, verifier losowy i 43-znakowy', () {
    expect(Pkce.fromVerifier('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk').challenge,
        'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
    final a = Pkce.generate(), b = Pkce.generate();
    expect(a.verifier, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
    expect(a.verifier, isNot(b.verifier));
  });

  test('login: kod z przeglądarki wymieniony z verifierem na sesję', () async {
    late Uri opened;
    debugAuthPageOpener = (url) async {
      opened = Uri.parse(url);
      return Uri.parse('com.dudenest.app://auth?code=ONE.TIME');
    };
    final client = MockClient((req) async {
      expect(req.url.toString(), 'https://api.dudenest.com/auth/native/exchange');
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body['code'], 'ONE.TIME');
      expect(Pkce.fromVerifier(body['code_verifier'] as String).challenge, opened.queryParameters['code_challenge']);
      return http.Response(jsonEncode({
        'token': 'JWT',
        'user': {'id': 'google:1', 'email': 'a@b.c', 'name': 'A', 'avatar_url': '', 'provider': 'google'},
      }), 200);
    });
    final ok = await http.runWithClient(() => AuthService().signInWith('google'), () => client);
    expect(ok, isTrue);
    expect(opened.path, '/auth/google');
    expect(opened.queryParameters['return_url'], 'com.dudenest.app://auth');
    expect(AuthService().token, 'JWT');
    expect(await SessionStore.read(), 'JWT');
    expect((await SharedPreferences.getInstance()).getString('auth_token'), isNull);
  });

  test('login: zamknięta przeglądarka → false, bez sesji i bez żądania', () async {
    debugAuthPageOpener = (_) async => null;
    final client = MockClient((_) async => fail('nie powinno być żądania'));
    expect(await http.runWithClient(() => AuthService().signInWith('google'), () => client), isFalse);
    expect(AuthService().isLoggedIn, isFalse);
  });

  test('login: odrzucony kod → wyjątek, bez sesji', () async {
    debugAuthPageOpener = (_) async => Uri.parse('com.dudenest.app://auth?code=X');
    final client = MockClient((_) async => http.Response('invalid', 401));
    await expectLater(http.runWithClient(() => AuthService().signInWith('google'), () => client), throwsStateError);
    expect(AuthService().isLoggedIn, isFalse);
  });

  test('Drive: connectDrive i AccountsService.connect wracają przez com.dudenest.app://drive', () async {
    final urls = <Uri>[];
    debugAuthPageOpener = (url) async {
      urls.add(Uri.parse(url));
      return Uri.parse('com.dudenest.app://drive?drive=connected');
    };
    final client = MockClient((req) async => http.Response('{"ticket":"T.1"}', 200));
    Future<bool> drive() => http.runWithClient(connectDrive, () => client);
    expect(await drive(), isTrue);
    expect(await AccountsService(client: client).connect(), isTrue);
    expect(urls.every((u) => u.queryParameters['ticket'] == 'T.1' && !u.queryParameters.containsKey('token')), isTrue);
    expect(urls.map((u) => u.path), ['/auth/google/drive', '/auth/google/connect']);
    expect(urls.every((u) => u.queryParameters['return_url'] == 'com.dudenest.app://drive'), isTrue);
    debugAuthPageOpener = (_) async => null;
    expect(await drive(), isFalse);
  });
}
