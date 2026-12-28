// auth_browser.dart — otwiera stronę OAuth backendu w sposób właściwy dla platformy.
// Web: pełnostronicowy redirect (strona odchodzi, wynik wraca w URL po ponownym starcie aplikacji).
// Android/iOS/desktop: przeglądarka systemowa (Custom Tabs / ASWebAuthenticationSession, RFC 8252),
// powrót przez schemat com.dudenest.app — wynik dostajemy tu, bez restartu aplikacji.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'web_utils.dart';

/// Schemat URL aplikacji = applicationId (Android) = bundle id (iOS). Backend ma go na allowliście.
const nativeCallbackScheme = 'com.dudenest.app';

typedef AuthPageOpener = Future<Uri?> Function(String url);

/// Szew testowy: podmienia przeglądarkę systemową.
@visibleForTesting
AuthPageOpener? debugAuthPageOpener;

/// Adres powrotu dla backendu (`return_url`). [path] rozróżnia przepływy natywne (auth | drive).
String authReturnUrl(String path) =>
    kIsWeb ? getLocationHref().split('?').first.split('#').first : '$nativeCallbackScheme://$path';

/// Otwiera [url]. Natywnie zwraca adres powrotu z parametrami albo `null`, gdy user zamknął
/// przeglądarkę. Na web zawsze `null` — strona właśnie odchodzi.
Future<Uri?> openAuthPage(String url) async {
  if (debugAuthPageOpener != null) return debugAuthPageOpener!(url);
  if (kIsWeb) {
    setLocationHref(url);
    return null;
  }
  try {
    return Uri.parse(await FlutterWebAuth2.authenticate(url: url, callbackUrlScheme: nativeCallbackScheme));
  } on PlatformException catch (e) {
    if (e.code == 'CANCELED') return null;
    rethrow;
  }
}
