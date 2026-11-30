import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'ocr_models.dart';

Future<OcrFile?> pickOcrFile() async {
  print('[OCR] pickFile() called');
  final completer = Completer<OcrFile?>();

  final input = html.FileUploadInputElement()
    ..accept = 'image/jpeg,image/png,image/jpg,image/webp,application/pdf'
    ..multiple = false;

  input.onChange.listen((e) {
    print('[OCR] File input onChange triggered');
    final file = input.files?.first;
    if (file == null) {
      print('[OCR] No file selected — user cancelled');
      completer.complete(null);
      return;
    }

    print('[OCR] File selected: name=${file.name}, size=${file.size}, type=${file.type}');

    final reader = html.FileReader();
    reader.readAsArrayBuffer(file);

    reader.onLoadEnd.listen((_) {
      print('[OCR] FileReader onLoadEnd — result type: ${reader.result?.runtimeType}');
      final result = reader.result;
      if (result == null) {
        print('[OCR] FileReader result is null!');
        completer.complete(null);
        return;
      }
      Uint8List bytes;
      try {
        if (result is Uint8List) {
          bytes = result;
          print('[OCR] Read as Uint8List — ${bytes.length} bytes');
        } else if (result is ByteBuffer) {
          bytes = result.asUint8List();
          print('[OCR] Read as ByteBuffer — ${bytes.length} bytes');
        } else if (result is JSArrayBuffer) {
          bytes = (result as dynamic).toDart.asUint8List() as Uint8List;
          print('[OCR] Read as JSArrayBuffer — ${bytes.length} bytes');
        } else {
          bytes = Uint8List.view(result as ByteBuffer);
          print('[OCR] Read via fallback cast — ${bytes.length} bytes');
        }
      } catch (e) {
        print('[OCR] ERROR reading file bytes: $e');
        completer.complete(null);
        return;
      }

      final mime = file.type.isNotEmpty ? file.type : _mimeFromName(file.name);
      print('[OCR] File ready — mime=$mime, bytes=${bytes.length}');

      completer.complete(OcrFile(
        bytes:  bytes,
        name:   file.name,
        mime:   mime,
        sizeKb: (file.size / 1024).round(),
      ));
    });

    reader.onError.listen((e) {
      print('[OCR] FileReader error: $e');
      completer.complete(null);
    });
  });

  input.click();
  print('[OCR] File input clicked — waiting for user selection...');

  return completer.future.timeout(
    const Duration(minutes: 2),
    onTimeout: () {
      print('[OCR] pickFile timed out after 2 min');
      return null;
    },
  );
}

String _mimeFromName(String name) {
  final ext = name.toLowerCase().split('.').last;
  switch (ext) {
    case 'pdf':  return 'application/pdf';
    case 'png':  return 'image/png';
    case 'webp': return 'image/webp';
    default:     return 'image/jpeg';
  }
}
