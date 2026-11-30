import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http_parser/http_parser.dart';
import '../utils/constants.dart';

import 'ocr_models.dart';
export 'ocr_models.dart';

import 'ocr_file_picker_stub.dart'
    if (dart.library.html) 'ocr_file_picker_web.dart'
    if (dart.library.io) 'ocr_file_picker_mobile.dart';

class OcrService {
  static final _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 120),
    sendTimeout:    const Duration(seconds: 60),
  ));
  static const _storage = FlutterSecureStorage();

  static Future<OcrFile?> pickFile() => pickOcrFile();

  static Future<OcrResult> extract(OcrFile file, {required String type}) async {
    final token = await _storage.read(key: 'auth_token') ?? '';
    final url = '${ApiConstants.baseUrl}/ocr/extract?type=$type';

    print('[OCR] extract() called');
    print('[OCR]   URL    : $url');
    print('[OCR]   type   : $type');
    print('[OCR]   file   : ${file.name} (${file.sizeKb} KB, ${file.mime})');
    print('[OCR]   token  : ${token.isEmpty ? "MISSING!" : "${token.substring(0, 20)}..."}');

    final parts = file.mime.split('/');
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        file.bytes,
        filename: file.name,
        contentType: MediaType(
          parts[0],
          parts.length > 1 ? parts[1] : 'octet-stream',
        ),
      ),
    });

    print('[OCR] Sending multipart POST...');

    try {
      final resp = await _dio.post(
        url,
        data: formData,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      print('[OCR] Response status : ${resp.statusCode}');
      print('[OCR] Response body   : ${resp.data}');

      final body = resp.data as Map<String, dynamic>;

      if (resp.statusCode == 200 && body['success'] == true) {
        final result = OcrResult.fromJson(body);
        print('[OCR] SUCCESS — ${result.foundCount} fields extracted via ${result.method}');
        result.fields.forEach((k, v) => print('[OCR]   $k = $v'));
        return result;
      }

      print('[OCR] Server returned success=false: ${body['message']}');
      throw OcrException(
        body['message']?.toString() ?? 'OCR failed',
        hint: body['hint']?.toString(),
      );
    } on DioException catch (e) {
      print('[OCR] DioException: ${e.type} — ${e.message}');
      print('[OCR] Response status: ${e.response?.statusCode}');
      print('[OCR] Response body  : ${e.response?.data}');
      rethrow;
    } catch (e) {
      print('[OCR] Unexpected error: $e');
      rethrow;
    }
  }
}
