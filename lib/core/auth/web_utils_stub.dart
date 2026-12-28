// Non-web platforms (Android, iOS, desktop, tests). Navigation is a web concept: native sign-in goes
// through auth_browser.dart, so the location helpers are inert here.
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';

String getLocationHref() => 'http://localhost/';
void setLocationHref(String url) {}
void historyReplaceState(String url) {}

/// Native: system "Save to…" dialog, so the user decides where the file lands. False = cancelled.
Future<bool> downloadBytes(String filename, Uint8List bytes) async =>
    await FilePicker.saveFile(fileName: filename, bytes: bytes) != null;
