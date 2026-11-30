import 'package:file_picker/file_picker.dart';

import 'ocr_models.dart';

Future<OcrFile?> pickOcrFile() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
    withData: true,
  );

  if (result == null || result.files.isEmpty) return null;

  final file = result.files.first;
  final bytes = file.bytes;
  if (bytes == null) return null;

  final name = file.name;
  final mime = _mimeFromName(name);

  return OcrFile(
    bytes:  bytes,
    name:   name,
    mime:   mime,
    sizeKb: (bytes.length / 1024).round(),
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
