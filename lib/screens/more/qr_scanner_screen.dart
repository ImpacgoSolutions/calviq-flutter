import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../services/auth/api_client.dart';
import '../../utils/constants.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:easy_localization/easy_localization.dart';

class QRScannerScreen extends StatefulWidget {
  const QRScannerScreen({super.key});

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen>
    with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  bool _torchOn = false;
  bool _searching = false;
  bool _scanned = false;
  String? _lastCode;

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
    if (code == null || code.isEmpty || code == _lastCode) return;

    setState(() { _scanned = true; _searching = true; _lastCode = code; });
    await _controller.stop();
    await _lookupAnimal(code);
  }

  Future<void> _lookupAnimal(String tagCode) async {
    try {
      // Search cow first, then calf
      final result = await ApiClient.get('/animals/search?tag=$tagCode');
      if (!mounted) return;

      if (result != null) {
        final data = result is Map ? (result['data'] ?? result) : result;
        final type = data['type']?.toString() ?? 'cow';
        final id = data['id']?.toString() ?? data['cow_id']?.toString() ?? '';

        if (id.isNotEmpty) {
          _showFoundDialog(tagCode, data, type, id);
          return;
        }
      }

      // Try cows endpoint directly
      final cows = await ApiClient.get('${ApiConstants.cows}?tag=$tagCode');
      if (!mounted) return;

      final cowList = cows is List ? cows : (cows is Map ? (cows['data'] as List? ?? []) : []);
      if (cowList.isNotEmpty) {
        final cow = cowList.first as Map;
        final id = cow['cow_id']?.toString() ?? cow['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          _showFoundDialog(tagCode, cow, 'cow', id);
          return;
        }
      }

      _showNotFoundDialog(tagCode);
    } catch (_) {
      if (mounted) _showNotFoundDialog(tagCode);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _showFoundDialog(String tag, Map data, String type, String id) {
    final name = data['tag_number']?.toString() ?? data['name']?.toString() ?? tag;
    final breed = data['breed']?.toString() ?? '';
    final status = data['status']?.toString() ?? '';
    final block = data['block_name']?.toString() ?? '';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(color: context.successBorderColor, shape: BoxShape.circle),
              child: const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 32),
            ),
            const SizedBox(height: 12),
            Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            if (breed.isNotEmpty)
              Text(breed, style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
            if (status.isNotEmpty) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: status == 'healthy' ? context.successBorderColor : context.errorBgColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(status.toUpperCase(),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                        color: status == 'healthy' ? const Color(0xFF16A34A) : const Color(0xFFDC2626))),
              ),
            ],
            if (block.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.grid_view, size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text(block, style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
              ]),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () { Navigator.pop(context); _resetScan(); },
            child: Text('common_retry'.tr()),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF14532D)),
            onPressed: () {
              Navigator.pop(context);
              final route = type == 'calf' ? '/calf/$id' : '/cow/$id';
              context.push(route);
            },
            child: Text('cow_profile_title'.tr(), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showNotFoundDialog(String tag) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(color: context.errorBgColor, shape: BoxShape.circle),
              child: const Icon(Icons.search_off, color: Color(0xFFDC2626), size: 32),
            ),
            const SizedBox(height: 12),
            Text('cow_list_no_results'.tr(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('No animal is registered with tag "$tag". Scan again or add this animal to your herd.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
          ],
        ),
        actions: [
          TextButton(onPressed: () { Navigator.pop(context); _resetScan(); }, child: Text('common_retry'.tr())),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF14532D)),
            onPressed: () {
              Navigator.pop(context);
              context.push('/add-cow');
            },
            child: Text('dashboard_add_new_animal'.tr(), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _resetScan() {
    setState(() { _scanned = false; _lastCode = null; });
    _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: Text('qr_scanner'.tr(),
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off, color: Colors.white),
            onPressed: () {
              _controller.toggleTorch();
              setState(() => _torchOn = !_torchOn);
            },
          ),
          IconButton(
            icon: const Icon(Icons.cameraswitch, color: Colors.white),
            onPressed: () => _controller.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Camera feed
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),

          // Overlay with scanning frame
          _ScannerOverlay(searching: _searching),

          // Instructions
          Positioned(
            bottom: 60,
            left: 0, right: 0,
            child: Column(children: [
              if (_searching)
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const SizedBox(width: 16, height: 16,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
                  const SizedBox(width: 10),
                  Text('common_loading'.tr(), style: const TextStyle(color: Colors.white, fontSize: 14)),
                ])
              else
                const Text('Point at ear tag barcode or QR code',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              const Text('Also works with Bluetooth EID readers',
                  style: TextStyle(color: Colors.white54, fontSize: 12)),
            ]),
          ),
        ],
      ),
    );
  }
}

class _ScannerOverlay extends StatelessWidget {
  final bool searching;
  const _ScannerOverlay({required this.searching});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    const frameSize = 240.0;
    final frameLeft = (size.width - frameSize) / 2;
    final frameTop = (size.height - frameSize) / 2 - 40;

    return Stack(children: [
      // Dark overlay
      ColorFiltered(
        colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.55), BlendMode.srcOut),
        child: Stack(children: [
          Container(decoration: const BoxDecoration(color: Colors.transparent, backgroundBlendMode: BlendMode.dstOut)),
          Positioned(
            left: frameLeft, top: frameTop,
            child: Container(width: frameSize, height: frameSize,
                decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(12))),
          ),
        ]),
      ),
      // Frame corners
      Positioned(
        left: frameLeft, top: frameTop,
        child: SizedBox(width: frameSize, height: frameSize,
          child: Stack(children: [
            _corner(Alignment.topLeft),
            _corner(Alignment.topRight),
            _corner(Alignment.bottomLeft),
            _corner(Alignment.bottomRight),
          ]),
        ),
      ),
      // Scanning line animation
      if (!searching)
        Positioned(
          left: frameLeft + 8, right: (size.width - frameLeft - frameSize) + 8,
          top: frameTop + frameSize / 2,
          child: Container(height: 2,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [
                Colors.transparent, Color(0xFF22C55E), Colors.transparent,
              ]),
            ),
          ),
        ),
    ]);
  }

  Widget _corner(Alignment alignment) {
    const len = 28.0;
    const thick = 3.5;
    const color = Color(0xFF22C55E);

    return Align(alignment: alignment, child: SizedBox(width: len, height: len,
      child: CustomPaint(painter: _CornerPainter(alignment, color, thick))));
  }
}

class _CornerPainter extends CustomPainter {
  final Alignment alignment;
  final Color color;
  final double thick;
  const _CornerPainter(this.alignment, this.color, this.thick);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color..strokeWidth = thick..style = PaintingStyle.stroke..strokeCap = StrokeCap.square;
    final isLeft = alignment == Alignment.topLeft || alignment == Alignment.bottomLeft;
    final isTop = alignment == Alignment.topLeft || alignment == Alignment.topRight;
    final startX = isLeft ? 0.0 : size.width;
    final startY = isTop ? 0.0 : size.height;
    final endX = isLeft ? size.width : 0.0;
    final endY = isTop ? size.height : 0.0;
    canvas.drawLine(Offset(startX, startY), Offset(endX, startY), paint);
    canvas.drawLine(Offset(startX, startY), Offset(startX, endY), paint);
  }

  @override
  bool shouldRepaint(_) => false;
}
