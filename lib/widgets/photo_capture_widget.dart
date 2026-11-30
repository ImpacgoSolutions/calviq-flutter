import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/photo_service.dart';
import '../utils/app_theme.dart';

class PhotoCaptureWidget extends StatefulWidget {
  final String recordType;
  final String recordId;

  const PhotoCaptureWidget({
    super.key,
    required this.recordType,
    required this.recordId,
  });

  @override
  State<PhotoCaptureWidget> createState() => _PhotoCaptureWidgetState();
}

class _PhotoCaptureWidgetState extends State<PhotoCaptureWidget> {
  static const double _thumbSize = 90;
  List<Map<String, dynamic>> _photos = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  Future<void> _loadPhotos() async {
    if (kIsWeb) { setState(() => _loading = false); return; }
    final photos = await PhotoService.getPhotos(widget.recordType, widget.recordId);
    if (mounted) setState(() { _photos = photos; _loading = false; });
  }

  Future<void> _addPhoto(ImageSource source) async {
    final path = source == ImageSource.camera
        ? await PhotoService.pickFromCamera()
        : await PhotoService.pickFromGallery();
    if (path == null) return;
    final id = await PhotoService.savePhoto(
      recordType: widget.recordType,
      recordId: widget.recordId,
      localPath: path,
    );
    if (id > 0) {
      PhotoService.uploadPhoto(
        photoId: id,
        recordType: widget.recordType,
        recordId: widget.recordId,
        localPath: path,
      );
      await _loadPhotos();
    }
  }

  void _showSourceDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            ListTile(
              leading: CircleAvatar(backgroundColor: context.successBorderColor, child: const Icon(Icons.camera_alt, color: Color(0xFF16A34A))),
              title: const Text('Take Photo', style: TextStyle(fontWeight: FontWeight.w600)),
              onTap: () { Navigator.pop(context); _addPhoto(ImageSource.camera); },
            ),
            ListTile(
              leading: CircleAvatar(backgroundColor: context.infoBgColor, child: const Icon(Icons.photo_library, color: Color(0xFF2563EB))),
              title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
              onTap: () { Navigator.pop(context); _addPhoto(ImageSource.gallery); },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(Map<String, dynamic> photo) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Photo?'),
        content: const Text('This will remove the photo from this record.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await PhotoService.deletePhoto(photo['id'] as int, photo['local_path'] as String);
              await _loadPhotos();
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Photos & Documents',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary)),
            TextButton.icon(
              onPressed: _showSourceDialog,
              icon: const Icon(Icons.add_a_photo, size: 16),
              label: const Text('Add'),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFF16A34A)),
            ),
          ],
        ),
        if (_loading)
          const SizedBox(height: 72, child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (_photos.isEmpty)
          Container(
            height: 72,
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: context.borderColor, style: BorderStyle.solid),
            ),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.photo_camera_outlined, color: Colors.grey.shade400, size: 22),
                const SizedBox(height: 4),
                Text('No photos yet — tap Add to attach one',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
              ]),
            ),
          )
        else
          SizedBox(
            height: 90,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _photos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final photo = _photos[i];
                // Decode thumbnails near their on-screen size instead of the
                // full camera resolution (aspect ratio kept; the 2x headroom
                // keeps BoxFit.cover sharp for 16:9 / 4:3 photos). The full-
                // size viewer below still decodes the original.
                final decodeSize =
                    (_thumbSize * 2 * MediaQuery.devicePixelRatioOf(context)).round();
                final path = photo['local_path'] as String;
                return GestureDetector(
                  onLongPress: () => _confirmDelete(photo),
                  onTap: () => _viewPhoto(path),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(children: [
                      Image(
                          image: ResizeImage(
                            FileImage(File(path)),
                            width: decodeSize,
                            height: decodeSize,
                            policy: ResizeImagePolicy.fit,
                          ),
                          width: _thumbSize, height: _thumbSize, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: _thumbSize, height: _thumbSize, color: Colors.grey.shade200,
                            child: const Icon(Icons.broken_image, color: Colors.grey),
                          )),
                      if ((photo['uploaded'] as int?) == 0)
                        Positioned(top: 4, right: 4,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(color: Colors.orange, shape: BoxShape.circle),
                            child: const Icon(Icons.cloud_upload, color: Colors.white, size: 10),
                          )),
                    ]),
                  ),
                );
              },
            ),
          ),
        if (_photos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Long-press to delete', style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
          ),
      ],
    );
  }

  void _viewPhoto(String path) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => _FullPhotoView(path: path)));
  }
}

class _FullPhotoView extends StatelessWidget {
  final String path;
  const _FullPhotoView({required this.path});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0),
      body: Center(
        child: InteractiveViewer(
          child: Image.file(File(path), fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white, size: 64)),
        ),
      ),
    );
  }
}

