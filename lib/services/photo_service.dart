import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'local_db_service.dart';
import 'auth/api_client.dart';

class PhotoService {
  static final _picker = ImagePicker();

  // ── Capture ─────────────────────────────────────────────────────────────────

  static Future<String?> pickFromCamera() async {
    if (kIsWeb) return null;
    try {
      final file = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 75,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (file == null) return null;
      return await _copyToAppDir(file.path);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> pickFromGallery() async {
    if (kIsWeb) return null;
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (file == null) return null;
      return await _copyToAppDir(file.path);
    } catch (_) {
      return null;
    }
  }

  // ── Persistence ──────────────────────────────────────────────────────────────

  static Future<int> savePhoto({
    required String recordType,
    required String recordId,
    required String localPath,
  }) async {
    return LocalDbService.savePhoto(
      recordType: recordType,
      recordId: recordId,
      localPath: localPath,
    );
  }

  static Future<List<Map<String, dynamic>>> getPhotos(
      String recordType, String recordId) async {
    return LocalDbService.getPhotos(recordType, recordId);
  }

  static Future<void> deletePhoto(int id, String localPath) async {
    await LocalDbService.deletePhoto(id);
    try {
      final f = File(localPath);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('PhotoService error: $e');
    }
  }

  // ── Upload ───────────────────────────────────────────────────────────────────

  static Future<bool> uploadPhoto({
    required int photoId,
    required String recordType,
    required String recordId,
    required String localPath,
  }) async {
    try {
      final bytes = await File(localPath).readAsBytes();
      final base64 = _toBase64(bytes);
      final ext = p.extension(localPath).replaceFirst('.', '').toLowerCase();

      final result = await ApiClient.post(
        '/$recordType/$recordId/photos',
        {'image_data': base64, 'mime_type': 'image/$ext'},
      );

      if (result is Map && result['queued'] != true) {
        final url = result['url']?.toString() ?? result['data']?['url']?.toString() ?? '';
        if (url.isNotEmpty) {
          await LocalDbService.markPhotoUploaded(photoId, url);
          return true;
        }
      }
    } catch (e) {
      debugPrint('PhotoService error: $e');
    }
    return false;
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────

  static Future<String> _copyToAppDir(String sourcePath) async {
    final dir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(dir.path, 'dfms_photos'));
    if (!await photosDir.exists()) await photosDir.create(recursive: true);
    final filename = '${DateTime.now().millisecondsSinceEpoch}${p.extension(sourcePath)}';
    final dest = File(p.join(photosDir.path, filename));
    await File(sourcePath).copy(dest.path);
    return dest.path;
  }

  static String _toBase64(List<int> bytes) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
    final result = StringBuffer();
    for (var i = 0; i < bytes.length; i += 3) {
      final b0 = bytes[i];
      final b1 = i + 1 < bytes.length ? bytes[i + 1] : 0;
      final b2 = i + 2 < bytes.length ? bytes[i + 2] : 0;
      result.write(chars[(b0 >> 2) & 0x3F]);
      result.write(chars[((b0 & 0x03) << 4) | ((b1 >> 4) & 0x0F)]);
      result.write(i + 1 < bytes.length ? chars[((b1 & 0x0F) << 2) | ((b2 >> 6) & 0x03)] : '=');
      result.write(i + 2 < bytes.length ? chars[b2 & 0x3F] : '=');
    }
    return result.toString();
  }
}
