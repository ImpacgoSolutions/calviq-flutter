// lib/screens/herd/herd_action_sheets.dart
//
// DAIRYPRO V2 — BCS Scoring, Movement Log, Calf Milestones
//
// Uses: CowOperationService.recordBcs, recordMovement, recordColostrum,
//       recordWeaning, recordWeight
//       CowApiService.getPaddocks

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/cow_operation_service.dart';
import '../../services/cow_api_service.dart';
import 'package:calviq/utils/app_theme.dart';

// ================================================================
// 1. BCS SCORING
// ================================================================
Future<bool?> showBcsScoring(BuildContext context, {
  required String cowId, required String cowTag,
}) => showModalBottomSheet<bool>(context: context, isScrollControlled: true, backgroundColor: context.surfaceColor,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
  builder: (_) => _BcsSheet(cowId: cowId, cowTag: cowTag));

class _BcsSheet extends StatefulWidget {
  final String cowId, cowTag;
  const _BcsSheet({required this.cowId, required this.cowTag});
  @override
  State<_BcsSheet> createState() => _BcsSheetState();
}

class _BcsSheetState extends State<_BcsSheet> {
  double _bcs = 3.0;
  int? _lameness;
  int? _hygiene;
  final _scorerCtrl = TextEditingController();
  final _dateCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() { _scorerCtrl.dispose(); _dateCtrl.dispose(); _notesCtrl.dispose(); super.dispose(); }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
    if (d != null && mounted) setState(() => _dateCtrl.text = DateFormat('yyyy-MM-dd').format(d));
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await CowOperationService.recordBcs(
        cowId: widget.cowId, bcsScore: _bcs,
        lamenessScore: _lameness, hygieneScore: _hygiene,
        date: _dateCtrl.text.isNotEmpty ? _dateCtrl.text : null,
        scorerName: _scorerCtrl.text.isNotEmpty ? _scorerCtrl.text : null,
        notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null,
      );
      if (mounted) { Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('BCS ${_bcs.toStringAsFixed(2)} saved'), backgroundColor: const Color(0xFF10B981))); }
    } catch (e) { if (mounted) { setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: const Color(0xFFDC2626))); } }
  }

  @override
  Widget build(BuildContext context) {
    final c = _bcs < 2.5 ? const Color(0xFFDC2626) : _bcs > 4.0 ? const Color(0xFFF59E0B) : const Color(0xFF059669);
    return Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _handle(), const Text('Body Condition Score', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
          Text(widget.cowTag, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 24),
          Center(child: Text(_bcs.toStringAsFixed(2), style: TextStyle(fontSize: 48, fontWeight: FontWeight.w700, color: c))),
          Center(child: Text(_bcs < 2.5 ? 'Under-conditioned' : _bcs > 4.0 ? 'Over-conditioned' : 'Optimal',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c))),
          const SizedBox(height: 8),
          Slider(value: _bcs, min: 1.0, max: 5.0, divisions: 16, activeColor: c, label: _bcs.toStringAsFixed(2),
            onChanged: (v) => setState(() => _bcs = (v * 4).round() / 4)),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('1.0 Thin', style: TextStyle(fontSize: 11, color: context.textSecondary)),
            Text('5.0 Fat', style: TextStyle(fontSize: 11, color: context.textSecondary))]),
          const SizedBox(height: 20),
          Text('Lameness (Sprecher 1-5)', style: TextStyle(fontSize: 13, color: context.textSecondary)),
          const SizedBox(height: 4),
          _scoreRow(5, _lameness, const Color(0xFFDC2626), (v) => setState(() => _lameness = _lameness == v ? null : v)),
          const SizedBox(height: 16),
          Text('Hygiene (Cook 1-4)', style: TextStyle(fontSize: 13, color: context.textSecondary)),
          const SizedBox(height: 4),
          _scoreRow(4, _hygiene, const Color(0xFF3B82F6), (v) => setState(() => _hygiene = _hygiene == v ? null : v)),
          const SizedBox(height: 16),
          TextField(controller: _dateCtrl, readOnly: true, onTap: _pickDate,
            decoration: _deco('Score Date').copyWith(suffixIcon: const Icon(Icons.calendar_today, size: 18))),
          const SizedBox(height: 12),
          TextField(controller: _scorerCtrl, decoration: _deco('Scorer Name')),
          const SizedBox(height: 12),
          TextField(controller: _notesCtrl, maxLines: 2, decoration: _deco('Notes (optional)')),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: _submitting ? null : _submit,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            child: _submitting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Save BCS Score', style: TextStyle(fontWeight: FontWeight.w600))),
          const SizedBox(height: 20),
        ])));
  }

  Widget _scoreRow(int cnt, int? sel, Color c, void Function(int) onTap) =>
    Row(children: List.generate(cnt, (i) => Expanded(child: GestureDetector(
      onTap: () => onTap(i + 1),
      child: Container(margin: EdgeInsets.only(right: i < cnt - 1 ? 6 : 0), padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: sel == i + 1 ? c : context.bgColor, borderRadius: BorderRadius.circular(8),
          border: Border.all(color: sel == i + 1 ? c : context.borderColor)),
        child: Center(child: Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.w600,
          color: sel == i + 1 ? Colors.white : context.textPrimary))))))));

  Widget _handle() => Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
    decoration: BoxDecoration(color: context.borderColor, borderRadius: BorderRadius.circular(2))));
  InputDecoration _deco(String l) => InputDecoration(labelText: l,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12));
}

// ================================================================
// 2. MOVEMENT LOG
// ================================================================
Future<bool?> showMovementLog(BuildContext context, {
  required String cowId, required String cowTag, String? calfId,
}) => showModalBottomSheet<bool>(context: context, isScrollControlled: true, backgroundColor: context.surfaceColor,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
  builder: (_) => _MovementSheet(cowId: cowId, cowTag: cowTag, calfId: calfId));

class _MovementSheet extends StatefulWidget {
  final String cowId, cowTag;
  final String? calfId;
  const _MovementSheet({required this.cowId, required this.cowTag, this.calfId});
  @override
  State<_MovementSheet> createState() => _MovementSheetState();
}

class _MovementSheetState extends State<_MovementSheet> {
  List<Map<String, dynamic>> _paddocks = [];
  String? _selectedPaddock;
  final _shedCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  bool _loading = true, _submitting = false;

  @override
  void initState() { super.initState(); _loadPaddocks(); }
  @override
  void dispose() { _shedCtrl.dispose(); _reasonCtrl.dispose(); super.dispose(); }

  Future<void> _loadPaddocks() async {
    try { _paddocks = await CowApiService.getPaddocks(); } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _submit() async {
    if (_selectedPaddock == null && _shedCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select paddock or enter shed'), backgroundColor: Color(0xFFDC2626)));
      return;
    }
    setState(() => _submitting = true);
    try {
      await CowOperationService.recordMovement(
        cowId: widget.calfId == null ? widget.cowId : null,
        calfId: widget.calfId,
        toPaddock: _selectedPaddock,
        toShed: _shedCtrl.text.isNotEmpty ? _shedCtrl.text : null,
        dataSource: 'manual',
        reason: _reasonCtrl.text.isNotEmpty ? _reasonCtrl.text : null,
      );
      if (mounted) { Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${widget.cowTag} moved'), backgroundColor: const Color(0xFF10B981))); }
    } catch (e) { if (mounted) { setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: const Color(0xFFDC2626))); } }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(color: context.borderColor, borderRadius: BorderRadius.circular(2)))),
          const Text('Log Movement', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
          Text('Move ${widget.cowTag}', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 24),
          if (_loading) const Center(child: CircularProgressIndicator())
          else ...[
            Text('Select Paddock', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textSecondary)),
            const SizedBox(height: 8),
            if (_paddocks.isEmpty)
              Text('No paddocks found', style: TextStyle(fontSize: 13, color: context.textSecondary))
            else Wrap(spacing: 8, runSpacing: 8, children: _paddocks.map((p) {
              final name = p['name']?.toString() ?? '';
              final sel = _selectedPaddock == name;
              return GestureDetector(onTap: () => setState(() => _selectedPaddock = sel ? null : name),
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: sel ? const Color(0xFF166534) : context.cardColor, borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: sel ? const Color(0xFF166534) : context.borderColor)),
                  child: Text(name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                    color: sel ? Colors.white : context.textPrimary))));
            }).toList()),
            const SizedBox(height: 16),
            TextField(controller: _shedCtrl, decoration: InputDecoration(labelText: 'Shed / Pen (optional)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12))),
            const SizedBox(height: 12),
            TextField(controller: _reasonCtrl, decoration: InputDecoration(labelText: 'Reason (optional)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12))),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: _submitting ? null : _submit,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
              child: _submitting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Confirm Move', style: TextStyle(fontWeight: FontWeight.w600))),
          ],
          const SizedBox(height: 20),
        ])));
  }
}

// ================================================================
// 3. CALF MILESTONES (colostrum + weaning + weight)
// ================================================================
Future<bool?> showCalfMilestones(BuildContext context, {
  required String calfId, required String calfTag,
}) => showModalBottomSheet<bool>(context: context, isScrollControlled: true, backgroundColor: context.surfaceColor,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
  builder: (_) => _CalfSheet(calfId: calfId, calfTag: calfTag));

class _CalfSheet extends StatefulWidget {
  final String calfId, calfTag;
  const _CalfSheet({required this.calfId, required this.calfTag});
  @override
  State<_CalfSheet> createState() => _CalfSheetState();
}

class _CalfSheetState extends State<_CalfSheet> {
  String? _action;
  bool _submitting = false;
  final _volumeCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _dateCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  @override
  void dispose() { _volumeCtrl.dispose(); _weightCtrl.dispose(); _dateCtrl.dispose(); _notesCtrl.dispose(); super.dispose(); }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
    if (d != null && mounted) setState(() => _dateCtrl.text = DateFormat('yyyy-MM-dd').format(d));
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      switch (_action) {
        case 'colostrum':
          await CowOperationService.recordColostrum(calfId: widget.calfId,
            volumeL: _volumeCtrl.text.isNotEmpty ? double.tryParse(_volumeCtrl.text) : null,
            date: _dateCtrl.text.isNotEmpty ? _dateCtrl.text : null,
            notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null);
          break;
        case 'weaning':
          await CowOperationService.recordWeaning(calfId: widget.calfId,
            date: _dateCtrl.text.isNotEmpty ? _dateCtrl.text : null,
            weaningWeightKg: _weightCtrl.text.isNotEmpty ? double.tryParse(_weightCtrl.text) : null,
            notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null);
          break;
        case 'weight':
          if (_weightCtrl.text.isEmpty) { _err('Enter weight'); setState(() => _submitting = false); return; }
          await CowOperationService.recordWeight(calfId: widget.calfId,
            weightKg: double.parse(_weightCtrl.text),
            date: _dateCtrl.text.isNotEmpty ? _dateCtrl.text : null,
            notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null);
          break;
      }
      if (mounted) { Navigator.pop(context, true); _ok('Recorded for ${widget.calfTag}'); }
    } catch (e) { if (mounted) { setState(() => _submitting = false); _err('Failed: $e'); } }
  }

  void _ok(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: const Color(0xFF10B981)));
  void _err(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: const Color(0xFFDC2626)));

  @override
  Widget build(BuildContext context) {
    return Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(color: context.borderColor, borderRadius: BorderRadius.circular(2)))),
          Text(_action == null ? 'Calf Milestones' : {'colostrum': 'Log Colostrum', 'weaning': 'Record Weaning', 'weight': 'Record Weight'}[_action]!,
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
          Text(widget.calfTag, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 24),
          if (_action == null) ...[
            _mBtn('colostrum', 'Log Colostrum', Icons.local_drink, const Color(0xFFF59E0B), 'Mark colostrum administered'),
            _mBtn('weaning', 'Record Weaning', Icons.no_food, const Color(0xFF7C3AED), 'Mark calf as weaned'),
            _mBtn('weight', 'Record Weight', Icons.monitor_weight, const Color(0xFF3B82F6), 'Log current weight'),
          ] else ...[
            TextButton.icon(onPressed: () => setState(() {
              _action = null; _volumeCtrl.clear(); _weightCtrl.clear(); _dateCtrl.clear(); _notesCtrl.clear();
            }), icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Back')),
            const SizedBox(height: 8),
            if (_action == 'colostrum') TextField(controller: _volumeCtrl, keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Volume (litres)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12))),
            if (_action == 'weaning' || _action == 'weight')
              TextField(controller: _weightCtrl, keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: _action == 'weaning' ? 'Weaning Weight (kg)' : 'Weight (kg) *',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12))),
            const SizedBox(height: 12),
            TextField(controller: _dateCtrl, readOnly: true, onTap: _pickDate,
              decoration: InputDecoration(labelText: 'Date', suffixIcon: const Icon(Icons.calendar_today, size: 18),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12))),
            const SizedBox(height: 12),
            TextField(controller: _notesCtrl, maxLines: 2,
              decoration: InputDecoration(labelText: 'Notes (optional)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12))),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: _submitting ? null : _submit,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
              child: _submitting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Save', style: TextStyle(fontWeight: FontWeight.w600))),
          ],
          const SizedBox(height: 20),
        ])));
  }

  Widget _mBtn(String key, String lbl, IconData ic, Color c, String desc) => GestureDetector(
    onTap: () => setState(() => _action = key),
    child: Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: context.bgColor, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor)),
      child: Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Icon(ic, color: c, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lbl, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c)),
          Text(desc, style: TextStyle(fontSize: 12, color: context.textSecondary)),
        ])),
        Icon(Icons.arrow_forward_ios, size: 14, color: context.textSecondary),
      ])));
}
