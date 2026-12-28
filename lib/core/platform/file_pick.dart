import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';

/// Plik wybrany przez usera, z bajtami w pamięci. Własny typ, żeby ekrany i testy nie zależały od API pluginu.
class PickedFile {
  final String name;
  final Uint8List bytes;
  const PickedFile(this.name, this.bytes);
  int get size => bytes.length;
}

typedef FilePick = Future<List<PickedFile>> Function();

/// Systemowy wybór wielu plików (web, Android, iOS, desktop). Pusta lista = anulowano.
Future<List<PickedFile>> pickFilesFromDevice() async => [
      for (final f in await FilePicker.pickFiles()) PickedFile(f.name, await f.readAsBytes()),
    ];
