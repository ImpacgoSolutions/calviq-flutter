import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/finance_service.dart';

class IncomeExpenseScreen extends StatefulWidget {
  const IncomeExpenseScreen({super.key});
  @override
  State<IncomeExpenseScreen> createState() => _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends State<IncomeExpenseScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  Map<String, dynamic> _data = {};
  bool _loading = true;
  int _days = 30;

  static const _incomeCats = ['milk_sales', 'cull_cow', 'calf_sale', 'government_subsidy', 'other_income'];
  static const _expenseCats = ['feed', 'vet_medicine', 'labour', 'fuel', 'contractors', 'maintenance', 'insurance', 'utilities', 'other_expense'];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(() { if (!_tabs.indexIsChanging) setState(() {}); });
    _load();
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final type = _tabs.index == 1 ? 'income' : _tabs.index == 2 ? 'expense' : null;
    final r = await FinanceService.getTransactions(days: _days, type: type);
    if (!mounted) return;
    setState(() { _data = r; _loading = false; });
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) { if (v == null) return 0; if (v is num) return v.toDouble(); return double.tryParse(v.toString()) ?? 0; }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final summary = (_data['summary'] as Map?) ?? {};
    final txList = (_data['transactions'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)), onPressed: () => Navigator.pop(context)),
        title: Text('Income & Expenses', style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        centerTitle: true,
        actions: [
          DropdownButton<int>(
            value: _days,
            underline: const SizedBox(),
            style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), fontWeight: FontWeight.w600),
            items: [7, 14, 30, 60, 90].map((d) => DropdownMenuItem(value: d, child: Text('${d}d'))).toList(),
            onChanged: (v) { setState(() => _days = v!); _load(); },
          ),
          const SizedBox(width: 4),
          IconButton(icon: const Icon(Icons.refresh, color: Color(0xFFB45309)), onPressed: _load),
        ],
        bottom: TabBar(
          controller: _tabs,
          onTap: (_) => _load(),
          labelColor: const Color(0xFFB45309),
          unselectedLabelColor: const Color(0xFF64748B),
          indicatorColor: const Color(0xFFB45309),
          tabs: const [Tab(text: 'All'), Tab(text: 'Income'), Tab(text: 'Expenses')],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFFB45309),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text('Add Entry', style: TextStyle(fontSize: _rfs(13), color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: Column(children: [
        // Summary strip
        if (!_loading)
          Container(
            color: Colors.white,
            padding: EdgeInsets.symmetric(horizontal: hp, vertical: 12),
            child: Row(children: [
              _summaryChip('Income', '₹${_n(summary['total_income']).toInt()}', const Color(0xFF166534), const Color(0xFFDCFCE7)),
              const SizedBox(width: 8),
              _summaryChip('Expense', '₹${_n(summary['total_expense']).toInt()}', const Color(0xFFDC2626), const Color(0xFFFEE2E2)),
              const SizedBox(width: 8),
              _summaryChip('Net', '₹${_n(summary['net_profit']).toInt()}',
                  _n(summary['net_profit']) >= 0 ? const Color(0xFF166534) : const Color(0xFFDC2626),
                  _n(summary['net_profit']) >= 0 ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2)),
            ]),
          ),

        // List
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: Color(0xFFB45309)))
              : txList.isEmpty
                  ? _emptyState()
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(hp, 8, hp, 100),
                      itemCount: txList.length,
                      itemBuilder: (_, i) => _txCard(txList[i]),
                    ),
        ),
      ]),
    );
  }

  Widget _summaryChip(String label, String value, Color color, Color bg) {
    return Expanded(child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: _rfs(16), fontWeight: FontWeight.w700, color: color)),
        Text(label, style: TextStyle(fontSize: _rfs(11), color: color.withValues(alpha: 0.8))),
      ]),
    ));
  }

  Widget _emptyState() {
    return Center(child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 72, height: 72,
          decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(36)),
          child: const Icon(Icons.receipt_long_outlined, size: 36, color: Color(0xFFB45309)),
        ),
        const SizedBox(height: 16),
        Text('No entries yet', style: TextStyle(fontSize: _rfs(16), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        const SizedBox(height: 8),
        Text(
          'Transactions auto-fill as you record milk payments, treatments, vet visits, '
          'cow sales, and inventory purchases. You can also tap "Add Entry" to record manually.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: _rfs(13), color: const Color(0xFF64748B), height: 1.5),
        ),
      ]),
    ));
  }

  Widget _txCard(Map<String, dynamic> tx) {
    final isIncome = tx['type'] == 'income';
    final isAuto = tx['is_auto'] == true;
    final color = isIncome ? const Color(0xFF166534) : const Color(0xFFDC2626);
    final bg = isIncome ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
    final amount = _n(tx['amount']);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 42, height: 42,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(isIncome ? Icons.arrow_upward : Icons.arrow_downward, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Row(children: [
                Flexible(child: Text(FinanceService.categoryLabel(tx['category'] ?? ''),
                    style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)))),
                if (isAuto) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0xFFEDE9FE), borderRadius: BorderRadius.circular(6)),
                    child: const Text('Auto', style: TextStyle(fontSize: 9, color: Color(0xFF7C3AED), fontWeight: FontWeight.w700)),
                  ),
                ],
              ])),
              Text('${isIncome ? '+' : '-'}₹${amount.toInt()}',
                  style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w700, color: color)),
            ]),
            const SizedBox(height: 3),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
                child: Text(isIncome ? 'Income' : 'Expense',
                    style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 6),
              Text(_fmtDate(tx['transaction_date']),
                  style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF64748B))),
              if (tx['description'] != null && tx['description'].toString().isNotEmpty) ...[
                const SizedBox(width: 6),
                Expanded(child: Text('• ${tx['description']}',
                    style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF94A3B8)),
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ]),
          ])),
          if (isAuto)
            Tooltip(
              message: 'Auto-generated. Edit at source to change.',
              child: Icon(Icons.lock_outline, color: const Color(0xFF94A3B8), size: 18),
            )
          else
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 18),
              onPressed: () => _deleteConfirm(tx['id'].toString()),
              padding: EdgeInsets.zero, constraints: const BoxConstraints(),
            ),
        ]),
      ),
    );
  }

  Future<void> _deleteConfirm(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Entry'),
        content: const Text('Remove this transaction? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Color(0xFFDC2626)))),
        ],
      ),
    ) ?? false;
    if (ok) { await FinanceService.deleteTransaction(id); _load(); }
  }

  void _showAddDialog() {
    String type = 'expense';
    String category = 'feed';
    final amtCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    String date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(DateTime.now()));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) => AlertDialog(
        title: const Text('Add Income / Expense'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Type toggle
          Container(
            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Expanded(child: _typeBtn(ctx, setSt, 'income', type, () => setSt(() { type = 'income'; category = 'milk_sales'; }))),
              Expanded(child: _typeBtn(ctx, setSt, 'expense', type, () => setSt(() { type = 'expense'; category = 'feed'; }))),
            ]),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: category,
            decoration: const InputDecoration(labelText: 'Category*', border: OutlineInputBorder(), isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
            items: (type == 'income' ? _incomeCats : _expenseCats)
                .map((c) => DropdownMenuItem(value: c, child: Text(FinanceService.categoryLabel(c))))
                .toList(),
            onChanged: (v) => setSt(() => category = v!),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () async {
              final p = await showDatePicker(context: ctx, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
              if (p != null) setSt(() { date = DateFormat('yyyy-MM-dd').format(p); dateCtrl.text = DateFormat('dd/MM/yyyy').format(p); });
            },
            child: IgnorePointer(child: _tf(dateCtrl, 'Date')),
          ),
          const SizedBox(height: 10),
          _tf(amtCtrl, 'Amount (₹)*', hint: 'Total amount in rupees', num: true),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(flex: 2, child: _tf(qtyCtrl, 'Quantity (optional)', num: true)),
            const SizedBox(width: 8),
            Expanded(child: _tf(descCtrl, 'Unit (optional)', hint: 'kg, L, hrs')),
          ]),
          const SizedBox(height: 10),
          _tf(descCtrl, 'Description (optional)', hint: 'e.g. Invoice #123, Supplier name'),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFB45309), foregroundColor: Colors.white),
            onPressed: () async {
              if (amtCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              await FinanceService.addTransaction({
                'type': type, 'category': category,
                'transaction_date': date,
                'amount': double.tryParse(amtCtrl.text) ?? 0,
                'quantity': double.tryParse(qtyCtrl.text),
                'description': descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
              });
              _load();
            },
            child: const Text('Save'),
          ),
        ],
      )),
    );
  }

  Widget _typeBtn(BuildContext ctx, StateSetter setSt, String val, String cur, VoidCallback onTap) {
    final selected = val == cur;
    final isIncome = val == 'income';
    final color = isIncome ? const Color(0xFF166534) : const Color(0xFFDC2626);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(isIncome ? Icons.arrow_upward : Icons.arrow_downward,
              color: selected ? Colors.white : color, size: 16),
          const SizedBox(width: 4),
          Text(isIncome ? 'Income' : 'Expense',
              style: TextStyle(color: selected ? Colors.white : color,
                  fontWeight: FontWeight.w600, fontSize: 13)),
        ]),
      ),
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
    try { return DateFormat('dd MMM').format(DateTime.parse(d.toString())); } catch (_) { return d.toString(); }
  }
}
