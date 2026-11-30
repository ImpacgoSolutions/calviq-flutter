import 'dart:typed_data';

class OcrFile {
  final Uint8List bytes;
  final String    name;
  final String    mime;
  final int       sizeKb;
  bool get isPdf => mime == 'application/pdf';

  const OcrFile({
    required this.bytes,
    required this.name,
    required this.mime,
    required this.sizeKb,
  });
}

class OcrResult {
  final Map<String, String> fields;
  final int    foundCount;
  final String message;
  final String method;

  const OcrResult({
    required this.fields,
    required this.foundCount,
    required this.message,
    required this.method,
  });

  factory OcrResult.fromJson(Map<String, dynamic> j) {
    final raw = (j['fields'] as Map<String, dynamic>?) ?? {};
    return OcrResult(
      fields:     raw.map((k, v) => MapEntry(k, v?.toString() ?? '')),
      foundCount: (j['found_count'] as num?)?.toInt() ?? 0,
      message:    j['message']?.toString() ?? '',
      method:     j['method']?.toString()  ?? '',
    );
  }

  String? operator [](String key) => fields[key]?.isNotEmpty == true ? fields[key] : null;
}

class OcrException implements Exception {
  final String  message;
  final String? hint;
  const OcrException(this.message, {this.hint});
  @override
  String toString() => message;
}
