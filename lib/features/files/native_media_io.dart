import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';

// Nie-web (Android/iOS/desktop): odpowiednik blob URL = plik w katalogu tymczasowym aplikacji.
// Obraz dekoduje platforma (na Androidzie także HEIC i AVIF, jeśli wspiera je dana wersja systemu),
// wideo odtwarza video_player z tego samego adresu file://.

int _seq = 0;

String makeObjectUrl(Uint8List bytes, String mime) {
  final ext = mime.split('/').last.replaceAll(RegExp('[^A-Za-z0-9]'), ''); // iOS rozpoznaje wideo po rozszerzeniu
  final file = File('${Directory.systemTemp.path}/dudenest-media-$pid-${_seq++}.$ext')..writeAsBytesSync(bytes);
  return file.uri.toString();
}

void revokeObjectUrl(String url) {
  try {
    File.fromUri(Uri.parse(url)).deleteSync();
  } on FileSystemException {
    // już usunięty przez system
  }
}

class NativeImageView extends StatelessWidget {
  final String objectUrl;
  const NativeImageView({super.key, required this.objectUrl});
  @override
  Widget build(BuildContext context) => InteractiveViewer(
        maxScale: 8,
        child: SizedBox.expand(
          child: Image.file(File.fromUri(Uri.parse(objectUrl)),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  const Center(child: Icon(Icons.broken_image, size: 64, color: Colors.white38))),
        ),
      );
}
