// lib/screens/herd/lifecycle_action_sheet.dart
//
// DAIRYPRO V2 — Lifecycle Event Actions (Slide 4)
// Call: showLifecycleActions(context, cowId:, cowTag:, currentStatus:)
//
// Uses: CowOperationService.recordCalving, recordDryOff, recordCulling, recordSale

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/cow_operation_service.dart';
import '../../utils/constants.dart';

Future<bool?> showLifecycleActions(BuildContext context, {
  required String cowId, required String cowTag, required String currentStatus,
}) {
  return showModalBottomSheet<bool>(
    context: context, isScrollControlled: true, backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _LifecycleSheet(cowId: cowId, cowTag: cowTag, currentStatus: currentStatus),
  );
}

class _LifecycleSheet extends StatefulWidget {
  final String cowId, cowTag, currentStatus;
  const _LifecycleSheet({required this.cowId, required this.cowTag, required this.currentStatus});
  @override
  State<_LifecycleSheet> createState() => _LifecycleSheetState();
}

class _LifecycleSheetState extends State<_LifecycleSheet> {
  String? _action;
  bool _submitting = false;

  // Calving
  final _calvingDateCtrl = TextEditingController();
  int _calvingEase = 3;
  bool _registerCalf = false;
  final _calfTagCtrl = TextEditingController();
  final _calfBreedCtrl = TextEditingController();
  String? _calfGender;
  final _calfWeightCtrl = TextEditingController();

  // Dry-off
  final _dryDateCtrl = TextEditingController();

  // Cull
  final _cullReasonCtrl = TextEditingController();
  final _cullDateCtrl = TextEditingController();

  // Sell
  final _buyerCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _saleDateCtrl = TextEditingController();

  // Shared
  final _notesCtrl = TextEditingController();

  @override
  void dispose() {
    for (final c in [_calvingDateCtrl, _calfTagCtrl, _calfBreedCtrl, _calfWeightCtrl,
        _dryDateCtrl, _cullReasonCtrl, _cullDateCtrl, _buyerCtrl, _priceCtrl, _saleDateCtrl, _notesCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController ctrl) async {
    final d = await showDatePicker(context: context, initialDate: DateTime.now(),
      firstDate: DateTime(2020), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (d != null && mounted) setState(() => ctrl.text = DateFormat('yyyy-MM-dd').format(d));
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      switch (_action) {
        case 'calving':
          Map<String, dynamic>? calfData;
          if (_registerCalf && _calfTagCtrl.text.trim().isNotEmpty) {
            calfData = {
              'tag_number': _calfTagCtrl.text.trim(),
              if (_calfBreedCtrl.text.trim().isNotEmpty) 'breed': _calfBreedCtrl.text.trim(),
              if (_calfGender != null) 'gender': _calfGender,
              'birth_date': _calvingDateCtrl.text.isNotEmpty
                  ? _calvingDateCtrl.text : DateFormat('yyyy-MM-dd').format(DateTime.now()),
              if (_calfWeightCtrl.text.isNotEmpty) 'birth_weight_kg': double.tryParse(_calfWeightCtrl.text),
            };
          }
          await CowOperationService.recordCalving(
            cowId: widget.cowId,
            calvingDate: _calvingDateCtrl.text.isNotEmpty ? _calvingDateCtrl.text : null,
            calvingEase: _calvingEase,
            calfData: calfData,
            notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null,
          );
          break;
        case 'dry_off':
          await CowOperationService.recordDryOff(
            cowId: widget.cowId,
            dryOffDate: _dryDateCtrl.text.isNotEmpty ? _dryDateCtrl.text : null,
            notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null,
          );
          break;
        case 'cull':
          if (_cullReasonCtrl.text.trim().isEmpty) { _err('Reason is required'); setState(() => _submitting = false); return; }
          await CowOperationService.recordCulling(
            cowId: widget.cowId, reason: _cullReasonCtrl.text.trim(),
            cullDate: _cullDateCtrl.text.isNotEmpty ? _cullDateCtrl.text : null,
            notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null,
          );
          break;
        case 'sell':
          await CowOperationService.recordSale(
            cowId: widget.cowId,
            buyer: _buyerCtrl.text.isNotEmpty ? _buyerCtrl.text : null,
            price: _priceCtrl.text.isNotEmpty ? double.tryParse(_priceCtrl.text) : null,
            saleDate: _saleDateCtrl.text.isNotEmpty ? _saleDateCtrl.text : null,
            notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null,
          );
          break;
      }
      if (mounted) { Navigator.pop(context, true); _ok('${_action!.replaceAll("_", " ")} recorded'); }
    } catch (e) {
      if (mounted) { setState(() => _submitting = false); _err('Failed: $e'); }
    }
  }

  void _ok(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: const Color(0xFF10B981)));
  void _err(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: const Color(0xFFDC2626)));

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false, initialChildSize: 0.7, maxChildSize: 0.95, minChildSize: 0.3,
      builder: (context, sc) => Column(children: [
        _handle(),
        Text(_action == null ? 'Lifecycle Actions' : _action!.replaceAll('_', ' ').toUpperCase(),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        const SizedBox(height: 4),
        Text(widget.cowTag, style: const TextStyle(fontSize: 14, color: Color(0xFF64748B))),
        const SizedBox(height: 16),
        Expanded(child: SingleChildScrollView(controller: sc,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _action == null ? _buildPicker() : _buildForm())),
      ]),
    );
  }

  Widget _handle() => Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 12),
    decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))));

  Widget _buildPicker() {
    final s = widget.currentStatus.toLowerCase();
    return Column(children: [
      if (s == 'pregnant' || s == 'dry')
        _tile('calving', 'Record Calving', Icons.child_friendly, const Color(0xFF059669), 'Cow calved — register calf, update parity'),
      if (s == 'lactating')
        _tile('dry_off', 'Dry Off', Icons.wb_sunny, const Color(0xFFF59E0B), 'End lactation, start dry period'),
      _tile('cull', 'Cull', Icons.remove_circle, const Color(0xFFDC2626), 'Remove from herd permanently'),
      _tile('sell', 'Sell', Icons.sell, const Color(0xFF3B82F6), 'Record sale with buyer and price'),
    ]);
  }

  Widget _tile(String key, String label, IconData ic, Color c, String desc) => GestureDetector(
    onTap: () => setState(() => _action = key),
    child: Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Row(children: [
        Container(width: 40, height: 40,
          decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Icon(ic, color: c, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c)),
          Text(desc, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        ])),
        const Icon(Icons.arrow_forward_ios, size: 14, color: Color(0xFF64748B)),
      ])),
  );

  Widget _buildForm() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    TextButton.icon(onPressed: () => setState(() => _action = null),
      icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Back to actions')),
    const SizedBox(height: 8),
    if (_action == 'calving') ..._calvingForm(),
    if (_action == 'dry_off') ...[_dateField('Dry-off Date', _dryDateCtrl)],
    if (_action == 'cull') ...[_field('Reason *', _cullReasonCtrl), const SizedBox(height: 12), _dateField('Cull Date', _cullDateCtrl)],
    if (_action == 'sell') ...[_field('Buyer', _buyerCtrl), const SizedBox(height: 12),
      _field('Price', _priceCtrl, kb: TextInputType.number), const SizedBox(height: 12), _dateField('Sale Date', _saleDateCtrl)],
    const SizedBox(height: 12),
    _field('Notes (optional)', _notesCtrl, lines: 3),
    const SizedBox(height: 20),
    ElevatedButton(
      onPressed: _submitting ? null : _submit,
      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
      child: _submitting
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
        : Text('Confirm ${_action!.replaceAll("_", " ").toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.w600)),
    ),
    const SizedBox(height: 30),
  ]);

  List<Widget> _calvingForm() => [
    _dateField('Calving Date', _calvingDateCtrl),
    const SizedBox(height: 12),
    const Text('Calving Ease (1=hard, 5=easy)', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
    const SizedBox(height: 4),
    Row(children: List.generate(5, (i) => Expanded(child: GestureDetector(
      onTap: () => setState(() => _calvingEase = i + 1),
      child: Container(margin: EdgeInsets.only(right: i < 4 ? 6 : 0), padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: _calvingEase == i + 1 ? const Color(0xFF166534) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _calvingEase == i + 1 ? const Color(0xFF166534) : const Color(0xFFE2E8F0))),
        child: Center(child: Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.w600,
          color: _calvingEase == i + 1 ? Colors.white : AppColors.textPrimary)))),
    )))),
    const SizedBox(height: 16),
    SwitchListTile(value: _registerCalf, onChanged: (v) => setState(() => _registerCalf = v),
      title: const Text('Register Calf', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: const Text('Create calf record now'), activeColor: const Color(0xFF166534), contentPadding: EdgeInsets.zero),
    if (_registerCalf) ...[
      _field('Calf Tag *', _calfTagCtrl), const SizedBox(height: 12),
      _field('Calf Breed', _calfBreedCtrl), const SizedBox(height: 12),
      DropdownButtonFormField<String>(value: _calfGender, hint: const Text('Gender'),
        decoration: _deco('Gender'),
        items: ['Male', 'Female'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
        onChanged: (v) => setState(() => _calfGender = v)),
      const SizedBox(height: 12),
      _field('Birth Weight (kg)', _calfWeightCtrl, kb: TextInputType.number),
    ],
  ];

  Widget _field(String label, TextEditingController ctrl, {int lines = 1, TextInputType? kb}) =>
    TextField(controller: ctrl, maxLines: lines, keyboardType: kb, decoration: _deco(label));
  Widget _dateField(String label, TextEditingController ctrl) =>
    TextField(controller: ctrl, readOnly: true, onTap: () => _pickDate(ctrl),
      decoration: _deco(label).copyWith(suffixIcon: const Icon(Icons.calendar_today, size: 18)));
  InputDecoration _deco(String label) => InputDecoration(labelText: label,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12));
}