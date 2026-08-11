// lib/screens/herd/reproduction_action_sheet.dart
//
// DAIRYPRO V2 — Reproduction Management (Slide 4)
// Call: showReproductionActions(context, cowId:, cowTag:)
//
// Uses: CowOperationService.recordHeatDetection, recordService, recordPregnancyCheck

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/cow_operation_service.dart';
import '../../utils/constants.dart';

Future<bool?> showReproductionActions(BuildContext context, {
  required String cowId, required String cowTag,
}) {
  return showModalBottomSheet<bool>(
    context: context, isScrollControlled: true, backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _ReproSheet(cowId: cowId, cowTag: cowTag),
  );
}

class _ReproSheet extends StatefulWidget {
  final String cowId, cowTag;
  const _ReproSheet({required this.cowId, required this.cowTag});
  @override
  State<_ReproSheet> createState() => _ReproSheetState();
}

class _ReproSheetState extends State<_ReproSheet> {
  String? _action;
  bool _submitting = false;

  // Heat
  final _heatDateCtrl = TextEditingController();
  int _heatIntensity = 2;
  final List<String> _selectedSigns = [];
  static const _heatSigns = ['Mounting', 'Mucus discharge', 'Restless', 'Swollen vulva', 'Bellowing', 'Reduced milk'];

  // Service
  final _svcDateCtrl = TextEditingController();
  String _serviceType = 'ai';
  final _bullCtrl = TextEditingController();
  final _semenCtrl = TextEditingController();
  final _techCtrl = TextEditingController();
  final _svcNumCtrl = TextEditingController();
  final _strawCostCtrl = TextEditingController();

  // Preg check
  final _checkDateCtrl = TextEditingController();
  String? _pregResult;
  String? _pregMethod;
  final _pregDaysCtrl = TextEditingController();
  final _expectedCtrl = TextEditingController();

  final _notesCtrl = TextEditingController();

  @override
  void dispose() {
    for (final c in [_heatDateCtrl, _svcDateCtrl, _bullCtrl, _semenCtrl, _techCtrl, _svcNumCtrl,
        _strawCostCtrl, _checkDateCtrl, _pregDaysCtrl, _expectedCtrl, _notesCtrl]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController c) async {
    final d = await showDatePicker(context: context, initialDate: DateTime.now(),
      firstDate: DateTime(2020), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (d != null && mounted) setState(() => c.text = DateFormat('yyyy-MM-dd').format(d));
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      switch (_action) {
        case 'heat':
          await CowOperationService.recordHeatDetection(
            cowId: widget.cowId,
            date: _heatDateCtrl.text.isNotEmpty ? _heatDateCtrl.text : null,
            intensity: _heatIntensity,
            signs: _selectedSigns.isNotEmpty ? _selectedSigns : null,
            notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null,
          );
          break;
        case 'service':
          await CowOperationService.recordService(
            cowId: widget.cowId,
            serviceType: _serviceType,
            date: _svcDateCtrl.text.isNotEmpty ? _svcDateCtrl.text : null,
            bullCode: _bullCtrl.text.isNotEmpty ? _bullCtrl.text : null,
            semenBatch: _semenCtrl.text.isNotEmpty ? _semenCtrl.text : null,
            technician: _techCtrl.text.isNotEmpty ? _techCtrl.text : null,
            serviceNumber: _svcNumCtrl.text.isNotEmpty ? int.tryParse(_svcNumCtrl.text) : null,
            strawCost: _strawCostCtrl.text.isNotEmpty ? double.tryParse(_strawCostCtrl.text) : null,
            notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null,
          );
          break;
        case 'preg_check':
          if (_pregResult == null) { _err('Select result'); setState(() => _submitting = false); return; }
          await CowOperationService.recordPregnancyCheck(
            cowId: widget.cowId, result: _pregResult!,
            date: _checkDateCtrl.text.isNotEmpty ? _checkDateCtrl.text : null,
            method: _pregMethod,
            pregDays: _pregDaysCtrl.text.isNotEmpty ? int.tryParse(_pregDaysCtrl.text) : null,
            expectedCalvingDate: _expectedCtrl.text.isNotEmpty ? _expectedCtrl.text : null,
            notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null,
          );
          break;
      }
      if (mounted) { Navigator.pop(context, true); _ok('Recorded for ${widget.cowTag}'); }
    } catch (e) {
      if (mounted) { setState(() => _submitting = false); _err('Failed: $e'); }
    }
  }

  void _ok(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: const Color(0xFF10B981)));
  void _err(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: const Color(0xFFDC2626)));
  InputDecoration _d(String l) => InputDecoration(labelText: l,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12));

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(expand: false, initialChildSize: 0.7, maxChildSize: 0.95, minChildSize: 0.3,
      builder: (context, sc) => Column(children: [
        Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 12),
          decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)))),
        Text(_action == null ? 'Reproduction' : {'heat': 'Heat Detection', 'service': 'AI / Service', 'preg_check': 'Pregnancy Check'}[_action]!,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        const SizedBox(height: 4),
        Text(widget.cowTag, style: const TextStyle(fontSize: 14, color: Color(0xFF64748B))),
        const SizedBox(height: 16),
        Expanded(child: SingleChildScrollView(controller: sc, padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _action == null ? _picker() : _form())),
      ]));
  }

  Widget _picker() => Column(children: [
    _tile('heat', 'Log Heat', Icons.whatshot, const Color(0xFFEF4444), 'Standing heat, signs observed'),
    _tile('service', 'AI / Service', Icons.science, const Color(0xFF3B82F6), 'Artificial insemination or natural'),
    _tile('preg_check', 'Pregnancy Check', Icons.pregnant_woman, const Color(0xFF7C3AED), 'Confirm or deny pregnancy'),
  ]);

  Widget _tile(String key, String lbl, IconData ic, Color c, String desc) => GestureDetector(
    onTap: () => setState(() => _action = key),
    child: Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
          child: Icon(ic, color: c, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lbl, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c)),
          Text(desc, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        ])),
        const Icon(Icons.arrow_forward_ios, size: 14, color: Color(0xFF64748B)),
      ])),
  );

  Widget _form() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    TextButton.icon(onPressed: () => setState(() => _action = null), icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Back')),
    const SizedBox(height: 8),
    if (_action == 'heat') ..._heatForm(),
    if (_action == 'service') ..._serviceForm(),
    if (_action == 'preg_check') ..._pregForm(),
    const SizedBox(height: 12),
    TextField(controller: _notesCtrl, maxLines: 2, decoration: _d('Notes (optional)')),
    const SizedBox(height: 20),
    ElevatedButton(onPressed: _submitting ? null : _submit,
      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
      child: _submitting
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
        : const Text('Save Record', style: TextStyle(fontWeight: FontWeight.w600))),
    const SizedBox(height: 30),
  ]);

  List<Widget> _heatForm() => [
    TextField(controller: _heatDateCtrl, readOnly: true, onTap: () => _pickDate(_heatDateCtrl),
      decoration: _d('Heat Date').copyWith(suffixIcon: const Icon(Icons.calendar_today, size: 18))),
    const SizedBox(height: 12),
    const Text('Heat Intensity', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
    const SizedBox(height: 4),
    Row(children: List.generate(3, (i) => Expanded(child: GestureDetector(
      onTap: () => setState(() => _heatIntensity = i + 1),
      child: Container(margin: EdgeInsets.only(right: i < 2 ? 8 : 0), padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: _heatIntensity == i + 1 ? const Color(0xFFEF4444) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _heatIntensity == i + 1 ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0))),
        child: Center(child: Text(['Weak', 'Medium', 'Strong'][i], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
          color: _heatIntensity == i + 1 ? Colors.white : AppColors.textPrimary)))),
    )))),
    const SizedBox(height: 12),
    const Text('Signs Observed', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
    const SizedBox(height: 4),
    Wrap(spacing: 6, runSpacing: 6, children: _heatSigns.map((s) {
      final sel = _selectedSigns.contains(s);
      return GestureDetector(
        onTap: () => setState(() { sel ? _selectedSigns.remove(s) : _selectedSigns.add(s); }),
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: sel ? const Color(0xFFFEE2E2) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: sel ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0))),
          child: Text(s, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500,
            color: sel ? const Color(0xFFDC2626) : AppColors.textSecondary))),
      );
    }).toList()),
  ];

  List<Widget> _serviceForm() => [
    Row(children: [
      Expanded(child: _typeChip('AI', 'ai')), const SizedBox(width: 8),
      Expanded(child: _typeChip('Natural', 'natural')),
    ]),
    const SizedBox(height: 12),
    TextField(controller: _svcDateCtrl, readOnly: true, onTap: () => _pickDate(_svcDateCtrl),
      decoration: _d('Service Date').copyWith(suffixIcon: const Icon(Icons.calendar_today, size: 18))),
    const SizedBox(height: 12),
    TextField(controller: _bullCtrl, decoration: _d('Bull Code / Sire')),
    const SizedBox(height: 12),
    TextField(controller: _semenCtrl, decoration: _d('Semen Batch')),
    const SizedBox(height: 12),
    TextField(controller: _techCtrl, decoration: _d('Technician')),
    const SizedBox(height: 12),
    TextField(controller: _svcNumCtrl, keyboardType: TextInputType.number, decoration: _d('Service Number (1st, 2nd…)')),
    const SizedBox(height: 12),
    TextField(controller: _strawCostCtrl, keyboardType: TextInputType.number, decoration: _d('Straw Cost')),
  ];

  Widget _typeChip(String label, String val) => GestureDetector(
    onTap: () => setState(() => _serviceType = val),
    child: Container(padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: _serviceType == val ? const Color(0xFF166534) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _serviceType == val ? const Color(0xFF166534) : const Color(0xFFE2E8F0))),
      child: Center(child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
        color: _serviceType == val ? Colors.white : AppColors.textPrimary)))),
  );

  List<Widget> _pregForm() => [
    const Text('Result *', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
    const SizedBox(height: 4),
    Row(children: [
      Expanded(child: _resChip('Positive', 'positive', const Color(0xFF059669))),
      const SizedBox(width: 8),
      Expanded(child: _resChip('Negative', 'negative', const Color(0xFFDC2626))),
    ]),
    const SizedBox(height: 12),
    TextField(controller: _checkDateCtrl, readOnly: true, onTap: () => _pickDate(_checkDateCtrl),
      decoration: _d('Check Date').copyWith(suffixIcon: const Icon(Icons.calendar_today, size: 18))),
    const SizedBox(height: 12),
    DropdownButtonFormField<String>(value: _pregMethod, hint: const Text('Select method'), decoration: _d('Method'),
      items: ['Rectal palpation', 'Ultrasound', 'Blood test', 'Milk progesterone']
        .map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
      onChanged: (v) => setState(() => _pregMethod = v)),
    const SizedBox(height: 12),
    TextField(controller: _pregDaysCtrl, keyboardType: TextInputType.number, decoration: _d('Days Since Service')),
    if (_pregResult == 'positive') ...[const SizedBox(height: 12),
      TextField(controller: _expectedCtrl, readOnly: true, onTap: () => _pickDate(_expectedCtrl),
        decoration: _d('Expected Calving Date').copyWith(suffixIcon: const Icon(Icons.calendar_today, size: 18)))],
  ];

  Widget _resChip(String lbl, String val, Color c) => GestureDetector(
    onTap: () => setState(() => _pregResult = val),
    child: Container(padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: _pregResult == val ? c : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _pregResult == val ? c : const Color(0xFFE2E8F0))),
      child: Center(child: Text(lbl, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
        color: _pregResult == val ? Colors.white : AppColors.textPrimary)))),
  );
}