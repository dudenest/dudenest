// Conditional export: web implementation on dart.library.js_interop, video_player (Android, iOS, macOS) otherwise.
export 'video_player_native.dart'
    if (dart.library.js_interop) 'video_player_web.dart';
