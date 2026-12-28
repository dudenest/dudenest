// Natywny render mediów (blob URL + <img>/platform view). Web → native_media_web; nie-web → native_media_io (plik tymczasowy).
export 'native_media_io.dart' if (dart.library.js_interop) 'native_media_web.dart';
