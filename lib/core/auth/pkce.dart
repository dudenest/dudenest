import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

/// Para PKCE (RFC 7636, S256). Verifier nie opuszcza aplikacji do czasu wymiany kodu na JWT, więc
/// inna aplikacja, która przechwyci schemat com.dudenest.app, nie zrobi nic z samym kodem.
class Pkce {
  final String verifier;
  Pkce._(this.verifier);
  factory Pkce.generate() {
    final rnd = Random.secure();
    return Pkce.fromVerifier(_b64(List<int>.generate(32, (_) => rnd.nextInt(256))));
  }
  factory Pkce.fromVerifier(String verifier) => Pkce._(verifier);
  String get challenge => _b64(sha256.convert(ascii.encode(verifier)).bytes);
  static String _b64(List<int> b) => base64Url.encode(b).replaceAll('=', '');
}
