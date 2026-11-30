import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/auth/api_client.dart';
import '../utils/constants.dart';

/// A camera-based QR/barcode scanner that looks up the scanned animal
/// and pops with its data as a Map, or null if cancelled.
class AnimalPickerScanner extends StatefulWidget {
  const AnimalPickerScanner({super.key});

  @override
  State<AnimalPickerScanner> createState() => _AnimalPickerScannerState();
}

class _AnimalPickerScannerState extends State<AnimalPickerScanner>
    with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  bool _torchOn = false;
  bool _searching = false;
  bool _scanned = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _controller.stop();
    } else if (state == AppLifecycleState.resumed) {
      _controller.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_scanned || _searching) return;
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null || code.isEmpty) return;
    setState(() {
      _scanned = true;
      _searching = true;
    });
    await _controller.stop();
    await _lookupAnimal(code);
  }

  Future<void> _lookupAnimal(String tag) async {
    try {
      Map<String, dynamic>? animalData;

      // 1. Try unified search endpoint
      try {
        final result = await ApiClient.get('/animals/search?tag=$tag');
        if (result != null) {
          final data = result is Map ? (result['data'] ?? result) : result;
          if (data is Map && data['id'] != null) {
            animalData = _mapAnimal(data, tag);
          }
        }
      } catch (_) {}

      // 2. Try cows endpoint
      if (animalData == null) {
        try {
          final cows = await ApiClient.get('${ApiConstants.cows}?tag=$tag');
          final list = cows is List
              ? cows
              : (cows is Map ? (cows['data'] as List? ?? []) : <dynamic>[]);
          if (list.isNotEmpty) {
            animalData = _mapAnimal(list.first as Map, tag, isCalf: false);
          }
        } catch (_) {}
      }

      // 3. Try calves endpoint
      if (animalData == null) {
        try {
          final calves =
              await ApiClient.get('${ApiConstants.calves}?tag=$tag');
          final list = calves is List
              ? calves
              : (calves is Map
                  ? (calves['data'] as List? ?? [])
                  : <dynamic>[]);
          if (list.isNotEmpty) {
            animalData = _mapAnimal(list.first as Map, tag, isCalf: true);
          }
        } catch (_) {}
      }

      if (!mounted) return;

      if (animalData != null) {
        Navigator.pop(context, animalData);
      } else {
        _showNotFoundDialog(tag);
      }
    } catch (_) {
      if (mounted) _showNotFoundDialog(tag);
    }
  }

  Map<String, dynamic> _mapAnimal(Map data, String fallbackTag,
      {bool? isCalf}) {
    final typeStr = data['type']?.toString() ?? '';
    final resolvedIsCalf = isCalf ?? (typeStr == 'calf');
    return {
      'id': data['id']?.toString() ?? '',
      'tag_number': data['tag_number']?.toString() ?? fallbackTag,
      'breed': data['breed']?.toString() ?? (resolvedIsCalf ? 'Calf' : ''),
      'age': data['age']?.toString() ?? '0',
      'status': data['status']?.toString() ?? (resolvedIsCalf ? 'Calf' : ''),
      'block_name': data['block_name']?.toString() ?? '',
      'block_id': data['block_id']?.toString() ?? '',
      'is_calf': resolvedIsCalf,
      'type': resolvedIsCalf ? 'calf' : 'cow',
    };
  }

  void _showNotFoundDialog(String tag) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Animal Not Found'),
        content: Text('No animal is registered with tag "$tag". Check the tag number and try again.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _scanned = false;
                _searching = false;
              });
              _controller.start();
            },
            child: const Text('Try Again'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context, null);
            },
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1E293B)
            : Colors.black87,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Scan Animal Tag'),
        actions: [
          IconButton(
            icon: Icon(
              _torchOn ? Icons.flash_off : Icons.flash_on,
              color: Colors.white,
            ),
            onPressed: () {
              setState(() => _torchOn = !_torchOn);
              _controller.toggleTorch();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          CustomPaint(size: Size.infinite, painter: _ScanFramePainter()),
          if (_searching)
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          Positioned(
            bottom: 48,
            left: 0,
            right: 0,
            child: const Text(
              'Point camera at the animal\'s EID tag or QR code',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black54;
    final double cx = size.width / 2;
    final double cy = size.height / 2;
    const double half = 120.0;
    final rect = Rect.fromLTRB(cx - half, cy - half, cx + half, cy + half);

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, rect.top), paint);
    canvas.drawRect(
        Rect.fromLTWH(0, rect.bottom, size.width, size.height - rect.bottom),
        paint);
    canvas.drawRect(
        Rect.fromLTWH(0, rect.top, rect.left, rect.height), paint);
    canvas.drawRect(
        Rect.fromLTWH(rect.right, rect.top, size.width - rect.right, rect.height),
        paint);

    final cornerPaint = Paint()
      ..color = const Color(0xFF16A34A)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    const double cl = 24.0;
    canvas.drawLine(rect.topLeft, rect.topLeft + const Offset(cl, 0), cornerPaint);
    canvas.drawLine(rect.topLeft, rect.topLeft + const Offset(0, cl), cornerPaint);
    canvas.drawLine(rect.topRight, rect.topRight + const Offset(-cl, 0), cornerPaint);
    canvas.drawLine(rect.topRight, rect.topRight + const Offset(0, cl), cornerPaint);
    canvas.drawLine(
        rect.bottomLeft, rect.bottomLeft + const Offset(cl, 0), cornerPaint);
    canvas.drawLine(
        rect.bottomLeft, rect.bottomLeft + const Offset(0, -cl), cornerPaint);
    canvas.drawLine(
        rect.bottomRight, rect.bottomRight + const Offset(-cl, 0), cornerPaint);
    canvas.drawLine(
        rect.bottomRight, rect.bottomRight + const Offset(0, -cl), cornerPaint);
  }

  @override
  bool shouldRepaint(_ScanFramePainter old) => false;
}
