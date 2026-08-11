import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/finance_service.dart';

class MilkIncomeScreen extends StatefulWidget {
  const MilkIncomeScreen({super.key});
  @override
  State<MilkIncomeScreen> createState() => _MilkIncomeScreenState();
}

class _MilkIncomeScreenState extends State<MilkIncomeScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;
  int _days = 90;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await FinanceService.getMilkIncome(days: _days);
    if (!mounted) return;
    setState(() { _data = r; _loading = false; });
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) { if (v == null) return 0; if (v is num) return v.toDouble(); return double.tryParse(v.toString()) ?? 0; }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final records = (_data['records'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final stats = (_data['stats'] as Map?) ?? {};

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)), onPressed: () => Navigator.pop(context)),
        title: Text('Milk Income Analyser', style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        centerTitle: true,
        actions: [
          DropdownButton<int>(
            value: _days,
            underline: const SizedBox(),
            style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), fontWeight: FontWeight.w600),
            items: [30, 60, 90, 180].map((d) => DropdownMenuItem(value: d, child: Text('${d}d'))).toList(),
            onChanged: (v) { setState(() => _days = v!); _load(); },
          ),
          const SizedBox(width: 4),
          IconButton(icon: const Icon(Icons.refresh, color: Color(0xFFD97706)), onPressed: _load),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFFD97706),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text('Log Milk Payment', style: TextStyle(fontSize: _rfs(13), color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFD97706)))
          : SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(hp, hp, hp, 100),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _infoBanner(),
                const SizedBox(height: 16),
                _statsRow(stats),
                const SizedBox(height: 20),
                if (records.isEmpty)
                  _emptyState()
                else ...[
                  Text('MILK PAYMENT RECORDS',
                      style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B), letterSpacing: 0.5)),
                  const SizedBox(height: 12),
                  ...records.map((r) => _recordCard(r)),
                ],
              ]),
            ),
    );
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED), borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.info_outline, color: Color(0xFFD97706), size: 16),
          const SizedBox(width: 8),
          Text('How to use this screen',
              style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF92400E))),
        ]),
        const SizedBox(height: 8),
        Text(
          'Each time you receive a milk payment from your dairy, log it here with:\n'
          '• Base price (what the dairy pays per litre)\n'
          '• Quality bonus (fat/protein premium if any)\n'
          '• Levies (transport, co-op fees deducted)\n\n'
          'This screen reconciles your actual production (from milk records) against payments received.',
          style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF92400E), height: 1.5),
        ),
      ]),
    );
  }

  Widget _statsRow(Map stats) {
    final totalLitres = _n(stats['total_litres']);
    final totalIncome = _n(stats['total_income']);
    final avgPrice = _n(stats['avg_price_per_litre']);
    return Row(children: [
      Expanded(child: _statCard('Total Litres', totalLitres == 0 ? '—' : '${totalLitres.toStringAsFixed(0)}L', Icons.local_drink, const Color(0xFF0891B2))),
      const SizedBox(width: 8),
      Expanded(child: _statCard('Total Income', totalIncome == 0 ? '—' : '₹${totalIncome.toInt()}', Icons.monetization_on, const Color(0xFF166534))),
      const SizedBox(width: 8),
      Expanded(child: _statCard('Avg Price/L', avgPrice == 0 ? '—' : '₹${avgPrice.toStringAsFixed(2)}', Icons.trending_up, const Color(0xFFD97706))),
    ]);
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(fontSize: _rfs(16), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(10), color: const Color(0xFF64748B))),
      ]),
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.all(28), alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(children: [
        Container(width: 72, height: 72, decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(36)),
            child: const Icon(Icons.local_atm_outlined, size: 36, color: Color(0xFFD97706))),
        const SizedBox(height: 16),
        Text('No milk payments logged yet', style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        const SizedBox(height: 8),
        Text('Tap "Log Milk Payment" each time you receive a cheque or bank transfer from the dairy. '
            'This lets you track your actual milk price vs your production volume.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: _rfs(13), color: const Color(0xFF64748B), height: 1.5)),
      ]),
    );
  }

  Widget _recordCard(Map<String, dynamic> r) {
    final litres = _n(r['litres']);
    final base = _n(r['base_price_per_litre']);
    final bonus = _n(r['quality_bonus']);
    final levies = _n(r['levies']);
    final netPrice = _n(r['net_price_per_litre']);
    final total = _n(r['total_amount']);
    final fat = _n(r['fat_pct']);
    final protein = _n(r['protein_pct']);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 36, height: 36, decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.local_drink, color: Color(0xFFD97706), size: 18)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_fmtDate(r['record_date']), style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w600, color: const Color(0xFF1E293B))),
              Text('${litres.toStringAsFixed(0)}L @ ₹${netPrice.toStringAsFixed(2)}/L',
                  style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF64748B))),
            ])),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('₹${total.toInt()}', style: TextStyle(fontSize: _rfs(17), fontWeight: FontWeight.w700, color: const Color(0xFF166534))),
              Text('Total payment', style: TextStyle(fontSize: _rfs(10), color: const Color(0xFF94A3B8))),
            ]),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 6, children: [
            _priceTag('Base', '₹${base.toStringAsFixed(2)}/L', const Color(0xFF0891B2)),
            if (bonus > 0) _priceTag('Bonus', '+₹${bonus.toStringAsFixed(2)}/L', const Color(0xFF166534)),
            if (levies > 0) _priceTag('Levies', '-₹${levies.toStringAsFixed(2)}/L', const Color(0xFFDC2626)),
            if (fat > 0) _priceTag('Fat', '${fat.toStringAsFixed(1)}%', const Color(0xFFD97706)),
            if (protein > 0) _priceTag('Protein', '${protein.toStringAsFixed(1)}%', const Color(0xFF7C3AED)),
          ]),
          if (r['notes'] != null && r['notes'].toString().isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 6),
                child: Text(r['notes'], style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF94A3B8)))),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 18),
              onPressed: () => _deleteConfirm(r['id'].toString()),
              padding: EdgeInsets.zero, constraints: const BoxConstraints(),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _priceTag(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
      child: RichText(text: TextSpan(children: [
        TextSpan(text: '$label: ', style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.7))),
        TextSpan(text: value, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w700)),
      ])),
    );
  }

  Future<void> _deleteConfirm(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Record'),
        content: const Text('Remove this milk payment record?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Color(0xFFDC2626)))),
        ],
      ),
    ) ?? false;
    if (ok) { await FinanceService.deleteMilkIncome(id); _load(); }
  }

  void _showAddDialog() {
    final litresCtrl = TextEditingController();
    final baseCtrl = TextEditingController();
    final bonusCtrl = TextEditingController();
    final leviesCtrl = TextEditingController();
    final fatCtrl = TextEditingController();
    final proteinCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(DateTime.now()));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) => AlertDialog(
        title: const Text('Log Milk Payment'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: const Color(0xFFFFF7ED), borderRadius: BorderRadius.circular(8)),
            child: const Text(
              'Enter the details from your dairy payment slip or bank transfer receipt.',
              style: TextStyle(fontSize: 12, color: Color(0xFF92400E), height: 1.4),
            ),
          ),
          InkWell(
            onTap: () async {
              final p = await showDatePicker(context: ctx, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
              if (p != null) setSt(() { date = DateFormat('yyyy-MM-dd').format(p); dateCtrl.text = DateFormat('dd/MM/yyyy').format(p); });
            },
            child: IgnorePointer(child: _tf(dateCtrl, 'Payment Date')),
          ),
          const SizedBox(height: 10),
          _tf(litresCtrl, 'Total Litres*', hint: 'Total litres in this payment', num: true),
          const SizedBox(height: 10),
          _tf(baseCtrl, 'Base Price per Litre (₹)*', hint: 'e.g. 32.50 — the basic rate paid', num: true),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _tf(bonusCtrl, 'Quality Bonus (₹/L)', hint: 'Fat/protein bonus, if any', num: true)),
            const SizedBox(width: 8),
            Expanded(child: _tf(leviesCtrl, 'Levies Deducted (₹/L)', hint: 'Transport, co-op fees', num: true)),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 4, bottom: 10),
            child: Text('Net Price = Base + Bonus − Levies', style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
          ),
          Row(children: [
            Expanded(child: _tf(fatCtrl, 'Fat % (optional)', num: true)),
            const SizedBox(width: 8),
            Expanded(child: _tf(proteinCtrl, 'Protein % (optional)', num: true)),
          ]),
          const SizedBox(height: 10),
          _tf(notesCtrl, 'Notes (optional)', hint: 'e.g. Cheque number, dairy name'),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706), foregroundColor: Colors.white),
            onPressed: () async {
              if (litresCtrl.text.trim().isEmpty || baseCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              await FinanceService.addMilkIncome({
                'record_date': date,
                'litres': double.tryParse(litresCtrl.text) ?? 0,
                'base_price_per_litre': double.tryParse(baseCtrl.text) ?? 0,
                'quality_bonus': double.tryParse(bonusCtrl.text) ?? 0,
                'levies': double.tryParse(leviesCtrl.text) ?? 0,
                'fat_pct': double.tryParse(fatCtrl.text),
                'protein_pct': double.tryParse(proteinCtrl.text),
                'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
              });
              _load();
            },
            child: const Text('Save'),
          ),
        ],
      )),
    );
  }

  Widget _tf(TextEditingController c, String label, {bool num = false, String? hint}) {
    return TextField(
      controller: c, keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      decoration: InputDecoration(labelText: label, hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          border: const OutlineInputBorder(), isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
    );
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); } catch (_) { return d.toString(); }
  }
}
