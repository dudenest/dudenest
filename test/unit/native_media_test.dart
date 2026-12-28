import 'dart:io';
import 'dart:typed_data';
import 'package:dudenest/features/files/native_media.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('makeObjectUrl zapisuje plik tymczasowy, revokeObjectUrl go usuwa (także dwa razy)', () {
    final url = makeObjectUrl(Uint8List.fromList([1, 2, 3]), 'video/mp4');
    final file = File.fromUri(Uri.parse(url));
    expect(url, allOf(startsWith('file://'), endsWith('.mp4')));
    expect(file.readAsBytesSync(), [1, 2, 3]);
    revokeObjectUrl(url);
    expect(file.existsSync(), isFalse);
    revokeObjectUrl(url);
  });
}
