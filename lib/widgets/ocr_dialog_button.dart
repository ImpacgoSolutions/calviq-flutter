// lib/widgets/ocr_dialog_button.dart
//
// Compact OCR button for use inside dialogs/bottom-sheets.
// Unlike OcrScanButton (which shows a preview sheet), this directly applies
// extracted fields via [onExtracted] and shows a snackbar summary.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../services/ocr_service.dart';

class OcrDialogButton extends StatefulWidget {
  final String type;
  final void Function(Map<String, String>) onExtracted;
  final Color color;

  const OcrDialogButton({
    super.key,
    required this.type,
    required this.onExtracted,
    this.color = const Color(0xFF0EA5E9),
  });

  @override
  State<OcrDialogButton> createState() => _OcrDialogButtonState();
}

class _OcrDialogButtonState extends State<OcrDialogButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      final file = await OcrService.pickFile();
      if (file == null || !mounted) return;

      final OcrResult result;
      try {
        result = await OcrService.extract(file, type: widget.type);
      } on OcrException catch (e) {
        if (!mounted) return;
        _snack(e.message, error: true);
        return;
      } on DioException catch (e) {
        if (!mounted) return;
        final s = e.response?.statusCode;
        _snack(s == 404
            ? 'OCR endpoint not found (404)'
            : s == 503
                ? 'OCR packages not ready on server (503)'
                : 'OCR request failed (${s ?? e.type.name})',
            error: true);
        return;
      } catch (e) {
        if (!mounted) return;
        _snack('OCR error: $e', error: true);
        return;
      }

      if (!mounted) return;
      if (result.foundCount == 0) {
        _snack('No fields found in document', error: true);
        return;
      }

      widget.onExtracted(result.fields);
      _snack('${result.foundCount} field${result.foundCount > 1 ? 's' : ''} filled from document');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    final ctx = context;
    if (!ctx.mounted) return;
    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
      duration: Duration(seconds: error ? 5 : 3),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _busy ? null : _run,
        icon: _busy
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(Icons.document_scanner_rounded, size: 16, color: widget.color),
        label: Text(
          _busy ? 'Scanning…' : 'Scan Document to Auto-Fill',
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600, color: widget.color),
        ),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 10),
          side: BorderSide(color: widget.color.withValues(alpha: 0.5)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }
}
