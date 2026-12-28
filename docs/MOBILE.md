# Aplikacja mobilna (Android, iOS)

**Autor**: Dariusz Porczyński · **Data**: 2026-12-28 · **Status**: podstawy gotowe, przed pierwszą publikacją

Aplikacja mobilna to ten sam kod Flutter co dudenest.com. Nie ma osobnego repozytorium: `android/` i `ios/`
leżą obok `web/` i `macos/`, a różnice platform są w kilku plikach z importem warunkowym.

## Identyfikatory

| | Wartość |
|---|---|
| Android `applicationId` / iOS bundle id | `com.dudenest.app` (po publikacji niezmienne) |
| Schemat powrotu z OAuth | `com.dudenest.app://auth`, `com.dudenest.app://drive` |
| Android | minSdk 24, targetSdk 36 (domyślne Fluttera 3.50; Google Play wymaga 36 od 31.08.2026) |
| iOS | 15.0+ |

## Różnice względem web

| Obszar | Web | Android / iOS | Plik |
|---|---|---|---|
| Logowanie | redirect, JWT w URL | przeglądarka systemowa + PKCE | `lib/core/auth/auth_browser.dart`, `pkce.dart` |
| Podłączenie Drive | redirect | przeglądarka systemowa, powrót bez restartu | `lib/core/oauth/google_drive_auth.dart` |
| Podgląd obrazu | `<img>` + blob URL | plik tymczasowy, dekoder systemowy | `lib/features/files/native_media_io.dart` |
| Wideo | `<video>` | `video_player` (ExoPlayer / AVPlayer) | `lib/features/files/video_player_native.dart` |
| Pobieranie | „Zapisz jako” przeglądarki | systemowe okno zapisu | `lib/core/auth/web_utils_stub.dart` |

### Logowanie

1. Aplikacja losuje `verifier` i otwiera `api.dudenest.com/auth/{provider}?return_url=com.dudenest.app://auth&code_challenge=…`.
2. Po zgodzie backend wraca na `com.dudenest.app://auth?code=…` (kod ważny 60 s).
3. Aplikacja wymienia kod i `verifier` na JWT: `POST /auth/native/exchange`.

JWT nie przechodzi przez schemat URL, bo ten może przejąć inna aplikacja na telefonie. Wymaga backendu z obsługą
`/auth/native/exchange`; tryb DEMO działa bez niej.

### Token sesji

`lib/core/auth/session_store.dart`: na Androidzie token jest szyfrowany kluczem z Keystore, na iOS leży w Keychain
(bez kopii na inne urządzenia), na web w localStorage. Po ponownej instalacji stara sesja jest kasowana.

Podłączanie Drive używa biletu ważnego 60 s (`POST /api/v1/direct/connect-ticket`) zamiast tokenu w adresie.

## Praca lokalna

```bash
flutter pub get
flutter emulators --launch <nazwa>   # albo telefon z włączonym debugowaniem USB
flutter run
flutter test
flutter test integration_test/app_smoke_test.dart -d <urządzenie>   # start, DEMO, zakładki
flutter build apk --release          # bez android/key.properties podpis kluczem debug, tylko do testów
```

iOS wymaga macOS z Xcode 26 lub nowszym (`open ios/Runner.xcworkspace`).

Android rozwijamy na maszynie lab4 (VM 100 na pve1, pulpit przez NoMachine). Android Studio, SDK, emulator, Flutter
i projekty leżą na osobnym dysku w `/data/android`, repozytorium w `/data/android/projects`.

## CI

`.github/workflows/mobile.yml`: testy i APK do pobrania z zakładki Actions (artefakt `dudenest-android-apk`) oraz
kompilacja iOS bez podpisu na `macos-26-intel`, do tego krótki test na emulatorze Androida (start, logowanie DEMO,
zakładki; łączy się z produkcyjnym API). Nic nie jest publikowane ani wdrażane.

## Podpisywanie wydań Android

`android/key.properties` (poza gitem) wskazuje klucz uploadu:

```
storeFile=/ścieżka/upload-keystore.jks
storePassword=…
keyAlias=upload
keyPassword=…
```

W sklepie używamy Play App Signing: klucz aplikacji trzyma Google, my tylko klucz uploadu, który można zresetować.

## Przed publikacją w sklepach

- [ ] Usuwanie konta z poziomu aplikacji (wymagane przez Google Play i App Store, gdy aplikacja zakłada konta).
- [ ] Polityka prywatności pod publicznym adresem, formularze Data safety (Play) i App Privacy (Apple).
- [ ] Sign in with Apple: backend ma tylko początek przepływu, brak `/auth/callback/apple`. App Store wymaga
      równorzędnej prywatnej metody logowania, gdy jest logowanie Google.
- [ ] Metoda „Auto-fill in app” (hasło Google w WebView): Google blokuje OAuth w WebView, a recenzja sklepu może ją
      potraktować jako wyłudzanie haseł. Do ukrycia w wydaniach sklepowych.
- [ ] Duże wideo w trybie direct: dziś cały plik trafia najpierw do pamięci, tak jak na web.
