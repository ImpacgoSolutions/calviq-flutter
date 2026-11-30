// lib/widgets/ocr_scan_button.dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../services/ocr_service.dart';
import '../utils/app_theme.dart';

/// Compact banner button shown at the top of Add Cow / Add Calf forms.
/// [type]        — 'cow' or 'calf'
/// [onExtracted] — called with the raw fields map after the user confirms
class OcrScanButton extends StatefulWidget {
  final String type;
  final void Function(Map<String, String> fields) onExtracted;

  const OcrScanButton({
    super.key,
    required this.type,
    required this.onExtracted,
  });

  @override
  State<OcrScanButton> createState() => _OcrScanButtonState();
}

class _OcrScanButtonState extends State<OcrScanButton> {
  bool _busy = false;

  Future<void> _run() async {
    print('[OCR BTN] Scan button tapped — type=${widget.type}');
    setState(() => _busy = true);
    try {
      // 1. Pick file
      print('[OCR BTN] Step 1: picking file...');
      final file = await OcrService.pickFile();
      if (!mounted) return;

      if (file == null) {
        print('[OCR BTN] No file picked (user cancelled or error)');
        return;
      }

      print('[OCR BTN] File picked: ${file.name}, ${file.sizeKb} KB, ${file.mime}');

      // 2. Show size warning for large files
      if (file.sizeKb > 8000) {
        print('[OCR BTN] File too large: ${file.sizeKb} KB');
        _snack('File is too large (${file.sizeKb ~/ 1024} MB). Please use a file under 8 MB.', error: true);
        return;
      }

      // 3. Run OCR
      print('[OCR BTN] Step 3: calling OcrService.extract()...');
      final OcrResult result;
      try {
        result = await OcrService.extract(file, type: widget.type);
        print('[OCR BTN] Extract complete — ${result.foundCount} fields, method=${result.method}');
      } on OcrException catch (e) {
        print('[OCR BTN] OcrException: ${e.message}, hint=${e.hint}');
        if (!mounted) return;
        if (e.hint == 'use_image') {
          _snack(e.message, error: true, duration: 6);
        } else {
          _snack(e.message, error: true);
        }
        return;
      } on DioException catch (e) {
        print('[OCR BTN] DioException: type=${e.type}, status=${e.response?.statusCode}, body=${e.response?.data}');
        if (!mounted) return;
        final status = e.response?.statusCode;
        if (status == 404) {
          _snack('OCR endpoint not found on server (404). Check server deployment.', error: true, duration: 6);
        } else if (status == 503) {
          _snack('OCR packages not ready on server (503). Run: npm install pdf-parse tesseract.js@4', error: true, duration: 8);
        } else {
          _snack('OCR request failed (${status ?? e.type.name}): ${e.message}', error: true);
        }
        return;
      } catch (e) {
        print('[OCR BTN] Unexpected error: $e');
        if (!mounted) return;
        _snack('OCR failed: $e', error: true);
        return;
      }

      if (!mounted) return;

      // 4. No fields found
      if (result.foundCount == 0) {
        print('[OCR BTN] Zero fields extracted');
        _snack(result.message, error: true);
        return;
      }

      // 5. Show result sheet — user reviews then confirms
      print('[OCR BTN] Step 5: showing result sheet with ${result.foundCount} fields');
      final confirmed = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _OcrResultSheet(result: result, type: widget.type),
      );

      print('[OCR BTN] User ${confirmed == true ? "CONFIRMED" : "CANCELLED"} the result sheet');

      if (confirmed == true && mounted) {
        widget.onExtracted(result.fields);
        _snack('${result.foundCount} field${result.foundCount > 1 ? 's' : ''} auto-filled successfully!');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String msg, {bool error = false, int duration = 3}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
      duration: Duration(seconds: duration),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _busy ? null : _run,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0EA5E9), Color(0xFF0284C7)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(color: const Color(0xFF0EA5E9).withValues(alpha: 0.3),
                blurRadius: 8, offset: const Offset(0, 3)),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: _busy
                  ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.document_scanner_rounded, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  _busy ? 'Scanning document…' : 'Scan Document to Auto-Fill',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                ),
                Text(
                  'PDF, JPG, PNG — fields filled automatically',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11),
                ),
              ]),
            ),
            const Icon(Icons.upload_file_rounded, color: Colors.white, size: 20),
          ],
        ),
      ),
    );
  }
}

// ── Result preview bottom sheet ───────────────────────────────────────────────

class _OcrResultSheet extends StatelessWidget {
  final OcrResult result;
  final String    type;

  const _OcrResultSheet({required this.result, required this.type});

  static const _labels = <String, String>{
    'tag_number':               'Tag Number',
    'serial_number':            'Serial Number',
    'breed':                    'Breed',
    'age':                      'Age',
    'birth_date':               'Birth Date',
    'status':                   'Status',
    'lactation_count':          'Lactation Count',
    'pregnancy_month':          'Pregnancy Month',
    'purchase_date':            'Purchase Date',
    'purchase_area':            'Purchase Area',
    'seller_name':              'Seller Name',
    'seller_contact':           'Seller Contact',
    'insurance_purchase_date':  'Insurance From',
    'insurance_expiry_date':    'Insurance Expiry',
    'claim_value':              'Claim Value (₹)',
    'premium_value':            'Premium (₹)',
    'gender':                   'Gender',
    'dam_tag':                  'Mother Tag',
  };

  static const _icons = <String, IconData>{
    'tag_number':               Icons.tag_rounded,
    'serial_number':            Icons.numbers_rounded,
    'breed':                    Icons.pets_rounded,
    'age':                      Icons.cake_rounded,
    'birth_date':               Icons.calendar_today_rounded,
    'status':                   Icons.info_outline_rounded,
    'lactation_count':          Icons.loop_rounded,
    'pregnancy_month':          Icons.pregnant_woman_rounded,
    'purchase_date':            Icons.shopping_cart_rounded,
    'purchase_area':            Icons.location_on_rounded,
    'seller_name':              Icons.person_rounded,
    'seller_contact':           Icons.phone_rounded,
    'insurance_purchase_date':  Icons.shield_rounded,
    'insurance_expiry_date':    Icons.shield_outlined,
    'claim_value':              Icons.currency_rupee_rounded,
    'premium_value':            Icons.currency_rupee_rounded,
    'gender':                   Icons.wc_rounded,
    'dam_tag':                  Icons.link_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final entries = result.fields.entries
        .where((e) => e.value.isNotEmpty)
        .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize:     0.4,
      maxChildSize:     0.92,
      expand: false,
      builder: (ctx, ctrl) => Container(
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 4),
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: context.borderColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${result.foundCount} Fields Extracted',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimary)),
                Text(result.message,
                    style: TextStyle(fontSize: 12, color: context.textSecondary)),
              ])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(result.method.contains('pdf') ? 'PDF' : 'Image',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF0284C7), fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
          const Divider(height: 1),
          // Instruction
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(children: [
              const Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFF0EA5E9)),
              const SizedBox(width: 6),
              Expanded(child: Text(
                'Review the extracted data. Click "Apply to Form" to fill all fields — you can still edit before saving.',
                style: TextStyle(fontSize: 12, color: context.textSecondary),
              )),
            ]),
          ),
          // Fields list
          Expanded(
            child: ListView.separated(
              controller: ctrl,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: entries.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (_, i) {
                final key   = entries[i].key;
                final value = entries[i].value;
                final label = _labels[key] ?? key.replaceAll('_', ' ').toUpperCase();
                final icon  = _icons[key] ?? Icons.data_object_rounded;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: context.bgColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.borderColor),
                  ),
                  child: Row(children: [
                    Icon(icon, size: 16, color: const Color(0xFF0EA5E9)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label, style: TextStyle(fontSize: 11, color: context.textSecondary, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary)),
                    ])),
                    const Icon(Icons.check_rounded, size: 14, color: Color(0xFF16A34A)),
                  ]),
                );
              },
            ),
          ),
          // Action buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: context.borderColor),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text('Cancel', style: TextStyle(color: context.textSecondary)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                  label: const Text('Apply to Form'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
