import 'package:dudenest/core/auth/auth_service.dart';
import 'package:dudenest/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

// Uruchamia prawdziwą aplikację na emulatorze lub telefonie: start → logowanie DEMO → wszystkie zakładki.
// Łączy się z api.dudenest.com (POST /auth/demo). Wyjątki i przepełnienia układu kończą test błędem.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // pumpAndSettle odpada: tło logowania i odznaka DEMO animują się bez końca.
  Future<void> waitFor(WidgetTester t, Finder f, {int seconds = 40}) async {
    for (var i = 0; i < seconds * 4 && f.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
    expect(f, findsWidgets);
    debugPrint('smoke: OK ${f.describeMatch(Plurality.many)}');
  }

  testWidgets('start, DEMO, zakładki', (t) async {
    await AuthService().signOut(); // sesja z poprzedniego uruchomienia pominęłaby ekran logowania
    app.main();
    await waitFor(t, find.text('Login with Google'));
    final demo = find.textContaining('Try DEMO');
    await t.ensureVisible(demo);
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(demo);
    await waitFor(t, find.byType(NavigationBar));
    expect(AuthService().isDemo, isTrue);
    for (final tab in ['Files', 'Settings', 'Photos']) {
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
      await t.pump(const Duration(seconds: 3));
      expect(find.byType(NavigationBar), findsOneWidget);
    }
  });
}
