import 'package:dudenest/core/auth/session_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('zapis trafia tylko do bezpiecznego magazynu, clear czyści', () async {
    SharedPreferences.setMockInitialValues({});
    await SessionStore.write('JWT');
    expect(await SessionStore.read(), 'JWT');
    expect((await SharedPreferences.getInstance()).getString('auth_token'), isNull);
    await SessionStore.clear();
    expect(await SessionStore.read(), isNull);
  });

  test('token ze starszej wersji jest przenoszony i znika z SharedPreferences', () async {
    SharedPreferences.setMockInitialValues({'auth_token': 'OLD'});
    expect(await SessionStore.read(), 'OLD');
    expect((await SharedPreferences.getInstance()).getString('auth_token'), isNull);
    expect(await const FlutterSecureStorage().read(key: 'auth_token'), 'OLD');
  });

  test('po ponownej instalacji sesja z Keychain jest kasowana', () async {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'STALE'});
    SharedPreferences.setMockInitialValues({});
    expect(await SessionStore.read(), isNull);
  });
}
