import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/finance_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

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
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor, elevation: 0,
        leading: IconButton(icon: Icon(Icons.arrow_back, color: context.textPrimary), onPressed: () => Navigator.pop(context)),
        title: Text('finance_milk_income'.tr(), style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: [
          DropdownButton<int>(
            value: _days,
            underline: const SizedBox(),
            style: TextStyle(fontSize: 13, color: context.textPrimary, fontWeight: FontWeight.w600),
            items: [30, 60, 90, 180].map((d) => DropdownMenuItem(value: d, child: Text('${d}d'))).toList(),
            onChanged: (v) { setState(() => _days = v!); _load(); },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFFD97706),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text('finance_track_btn'.tr(), style: TextStyle(fontSize: _rfs(13), color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFD97706)))
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFF166634),
              child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(hp, hp, hp, 100),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _infoBanner(),
                const SizedBox(height: 16),
                _statsRow(stats),
                const SizedBox(height: 20),
                if (records.isEmpty)
                  _emptyState()
                else ...[
                  Text('finance_milk_income'.tr().toUpperCase(),
                      style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                          color: context.textSecondary, letterSpacing: 0.5)),
                  const SizedBox(height: 12),
                  ...records.map((r) => _recordCard(r)),
                ],
              ]),
            ),
          ),
    );
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.amberBgColor, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.info_outline, color: Color(0xFFD97706), size: 16),
          const SizedBox(width: 8),
          Text('finance_how_to_use_title'.tr(),
              style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF92400E))),
        ]),
        const SizedBox(height: 8),
        Text(
          'finance_how_to_use_body'.tr(),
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
      Expanded(child: _statCard('milk_unit_l'.tr(), totalLitres == 0 ? '—' : '${totalLitres.toStringAsFixed(0)}L', Icons.local_drink, const Color(0xFF0891B2))),
      const SizedBox(width: 8),
      Expanded(child: _statCard('finance_income_month'.tr(), totalIncome == 0 ? '—' : '₹${totalIncome.toInt()}', Icons.monetization_on, const Color(0xFF166534))),
      const SizedBox(width: 8),
      Expanded(child: _statCard('milk_l_cow_avg'.tr(), avgPrice == 0 ? '—' : '₹${avgPrice.toStringAsFixed(2)}', Icons.trending_up, const Color(0xFFD97706))),
    ]);
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.borderColor)),
      child: Column(children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(fontSize: _rfs(16), fontWeight: FontWeight.w700, color: context.textPrimary)),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(10), color: context.textSecondary)),
      ]),
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.all(28), alignment: Alignment.center,
      decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.borderColor)),
      child: Column(children: [
        Container(width: 72, height: 72, decoration: BoxDecoration(color: context.warningBgColor, borderRadius: BorderRadius.circular(36)),
            child: const Icon(Icons.local_atm_outlined, size: 36, color: Color(0xFFD97706))),
        const SizedBox(height: 16),
        Text('finance_milk_income_desc'.tr(), style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w700, color: context.textPrimary)),
        const SizedBox(height: 8),
        Text('finance_how_to_use_body'.tr(),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: _rfs(13), color: context.textSecondary, height: 1.5)),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: context.borderColor)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 36, height: 36, decoration: BoxDecoration(color: context.warningBgColor, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.local_drink, color: Color(0xFFD97706), size: 18)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_fmtDate(r['record_date']), style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w600, color: context.textPrimary)),
              Text('${litres.toStringAsFixed(0)}L @ ₹${netPrice.toStringAsFixed(2)}/L',
                  style: TextStyle(fontSize: _rfs(12), color: context.textSecondary)),
            ])),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('₹${total.toInt()}', style: TextStyle(fontSize: _rfs(17), fontWeight: FontWeight.w700, color: const Color(0xFF166534))),
              Text('finance_income_month'.tr(), style: TextStyle(fontSize: _rfs(10), color: const Color(0xFF94A3B8))),
            ]),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 6, children: [
            _priceTag('Base', '₹${base.toStringAsFixed(2)}/L', const Color(0xFF0891B2)),
            if (bonus > 0) _priceTag('Bonus', '+₹${bonus.toStringAsFixed(2)}/L', const Color(0xFF166534)),
            if (levies > 0) _priceTag('Levies', '-₹${levies.toStringAsFixed(2)}/L', const Color(0xFFDC2626)),
            if (fat > 0) _priceTag('fat_pct'.tr(), '${fat.toStringAsFixed(1)}%', const Color(0xFFD97706)),
            if (protein > 0) _priceTag('entry_protein'.tr(), '${protein.toStringAsFixed(1)}%', const Color(0xFF7C3AED)),
          ]),
          if (r['notes'] != null && r['notes'].toString().isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 6),
                child: Text(r['notes'], style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF94A3B8)))),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 18),
              onPressed: r['id'] != null ? () => _deleteConfirm(r['id'].toString()) : null,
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
        title: Text('common_delete'.tr()),
        content: Text('common_confirm'.tr()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('common_cancel'.tr())),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('common_delete'.tr(), style: const TextStyle(color: Color(0xFFDC2626)))),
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
        title: Text('finance_track_btn'.tr()),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: context.amberBgColor, borderRadius: BorderRadius.circular(8)),
            child: Text(
              'finance_how_to_use_body'.tr(),
              style: const TextStyle(fontSize: 12, color: Color(0xFF92400E), height: 1.4),
            ),
          ),
          InkWell(
            onTap: () async {
              final p = await showDatePicker(context: ctx, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
              if (p != null) setSt(() { date = DateFormat('yyyy-MM-dd').format(p); dateCtrl.text = DateFormat('dd/MM/yyyy').format(p); });
            },
            child: IgnorePointer(child: _tf(dateCtrl, 'health_date'.tr())),
          ),
          const SizedBox(height: 10),
          _tf(litresCtrl, 'milk_unit_l'.tr(), hint: 'milk_todays_total'.tr(), num: true),
          const SizedBox(height: 10),
          _tf(baseCtrl, 'finance_milk_income'.tr(), hint: 'finance_milk_income_desc'.tr(), num: true),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _tf(bonusCtrl, 'milk_quality_alerts'.tr(), hint: 'milk_quality_alerts_label'.tr(), num: true)),
            const SizedBox(width: 8),
            Expanded(child: _tf(leviesCtrl, 'finance_expenses_month'.tr(), hint: 'finance_subtitle'.tr(), num: true)),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: Text('finance_net_profit'.tr(), style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
          ),
          Row(children: [
            Expanded(child: _tf(fatCtrl, 'entry_fat'.tr(), num: true)),
            const SizedBox(width: 8),
            Expanded(child: _tf(proteinCtrl, 'entry_protein'.tr(), num: true)),
          ]),
          const SizedBox(height: 10),
          _tf(notesCtrl, 'health_notes'.tr(), hint: 'health_notes_hint'.tr()),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('common_cancel'.tr())),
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
            child: Text('common_save'.tr()),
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
