import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/finance_service.dart';
import '../../services/ocr_service.dart';
import '../../services/paginated_list_controller.dart';
import '../../services/auth/api_client.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';
import 'package:dio/dio.dart';

class IncomeExpenseScreen extends StatefulWidget {
  const IncomeExpenseScreen({super.key});
  @override
  State<IncomeExpenseScreen> createState() => _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends State<IncomeExpenseScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  // Server-side pagination: transactions are loaded 50 at a time as the user
  // scrolls; the period (days) and the tab (type) are applied by the server.
  late final PaginatedListController _list =
      PaginatedListController(endpoint: '/finance/transactions', filters: _serverFilters());
  // Period totals come from the server's `summary` (whole period, not paged).
  Map<String, dynamic> _summary = {};
  int _days = 30;

  static const _incomeCats = ['milk_sales', 'cull_cow', 'calf_sale', 'government_subsidy', 'other_income'];
  static const _expenseCats = ['feed', 'vet_medicine', 'labour', 'fuel', 'contractors', 'maintenance', 'insurance', 'utilities', 'other_expense'];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(() { if (!_tabs.indexIsChanging) setState(() {}); });
    _list.addListener(_onListChanged);
    _load();
  }

  @override
  void dispose() {
    _list.removeListener(_onListChanged);
    _list.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  String? get _type => _tabs.index == 1 ? 'income' : _tabs.index == 2 ? 'expense' : null;

  Map<String, String> _serverFilters() => {
        'days': '$_days',
        if (_type != null) 'type': _type!,
      };

  /// Reloads page 1 (keeping period + tab) and the period summary.
  /// Used on open, pull-to-refresh and after add / delete.
  Future<void> _load() => Future.wait([_list.refresh(), _loadSummary()]);

  /// Period / tab changed → page 1 with the new filters + new summary.
  void _applyFilters() {
    _list.setFilters(_serverFilters());
    _loadSummary();
  }

  /// The paginated response carries the period `summary` at the top level;
  /// a 1-row page is enough to read it.
  Future<void> _loadSummary() async {
    try {
      final q = _serverFilters().entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&');
      final r = await ApiClient.getRaw('/finance/transactions?limit=1&$q');
      final s = r is Map ? r['summary'] : null;
      // Drop a stale answer if the period / tab changed meanwhile.
      final now = _serverFilters().entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&');
      if (mounted && s is Map && now == q) setState(() => _summary = Map<String, dynamic>.from(s));
    } catch (_) {}
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) { if (v == null) return 0; if (v is num) return v.toDouble(); return double.tryParse(v.toString()) ?? 0; }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final summary = _summary;
    final txList = _list.items;
    final loading = !_list.hasStarted || (_list.isLoading && txList.isEmpty);

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor, elevation: 0,
        leading: IconButton(icon: Icon(Icons.arrow_back, color: context.textPrimary), onPressed: () => Navigator.pop(context)),
        title: Text('finance_income_expense'.tr(), style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: [
          DropdownButton<int>(
            value: _days,
            underline: const SizedBox(),
            style: TextStyle(fontSize: 13, color: context.textPrimary, fontWeight: FontWeight.w600),
            items: [7, 14, 30, 60, 90].map((d) => DropdownMenuItem(value: d, child: Text('${d}d'))).toList(),
            onChanged: (v) { setState(() => _days = v!); _applyFilters(); },
          ),
          const SizedBox(width: 4),
        ],
        bottom: TabBar(
          controller: _tabs,
          onTap: (_) => _applyFilters(),
          labelColor: const Color(0xFFB45309),
          unselectedLabelColor: const Color(0xFF64748B),
          indicatorColor: const Color(0xFFB45309),
          tabs: [Tab(text: 'cow_list_filter_all'.tr()), Tab(text: 'finance_milk_income'.tr()), Tab(text: 'finance_expenses_month'.tr())],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFFB45309),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text('common_add'.tr(), style: TextStyle(fontSize: _rfs(13), color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: Column(children: [
        // Summary strip
        if (!loading)
          Container(
            color: context.surfaceColor,
            padding: EdgeInsets.symmetric(horizontal: hp, vertical: 12),
            child: Row(children: [
              _summaryChip('finance_income_month'.tr(), '₹${_n(summary['total_income']).toInt()}', const Color(0xFF166534), context.successBorderColor),
              const SizedBox(width: 8),
              _summaryChip('finance_expenses_month'.tr(), '₹${_n(summary['total_expense']).toInt()}', const Color(0xFFDC2626), context.errorBgColor),
              const SizedBox(width: 8),
              _summaryChip('finance_net_profit'.tr(), '₹${_n(summary['net_profit']).toInt()}',
                  _n(summary['net_profit']) >= 0 ? const Color(0xFF166534) : const Color(0xFFDC2626),
                  _n(summary['net_profit']) >= 0 ? context.successBorderColor : context.errorBgColor),
            ]),
          ),

        // List
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator(color: Color(0xFFB45309)))
              : txList.isEmpty
                  ? (_list.hasError
                      ? _buildError()
                      : const EmptyStateWidget(
                          icon: Icons.account_balance_wallet_outlined,
                          title: 'No Transactions Yet',
                          subtitle: 'Your income and expense records will appear here. Start by logging a transaction.',
                        ))
                  : RefreshIndicator(
                      onRefresh: _load,
                      color: const Color(0xFF166634),
                      child: NotificationListener<ScrollNotification>(
                      onNotification: _list.onScroll,
                      child: ListView.builder(
                      padding: EdgeInsets.fromLTRB(hp, 8, hp, 100),
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: txList.length + (_list.hasNext || _list.hasError ? 1 : 0),
                      itemBuilder: (_, i) => i < txList.length
                          ? _txCard(txList[i])
                          : _buildListFooter(),
                    ),
                    ),
                    ),
        ),
      ]),
    );
  }

  // ─── Pagination footer / error ──────────────────────────────────────────────

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildListFooter() {
    if (_list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: _list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFFB45309)),
            label: Text('common_failed'.tr(), style: const TextStyle(color: Color(0xFFB45309))),
          ),
        ),
      );
    }
    // Trigger the next page if the list is shorter than the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _list.loadMore());
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(width: 22, height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFFB45309))),
      ),
    );
  }

  Widget _buildError() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 8),
          Text('common_failed'.tr(), style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: _list.retry, child: const Text('Retry')),
        ]),
      );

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

  Widget _txCard(Map<String, dynamic> tx) {
    final isIncome = tx['type'] == 'income';
    final isAuto = tx['is_auto'] == true;
    final color = isIncome ? const Color(0xFF166534) : const Color(0xFFDC2626);
    final bg = isIncome ? context.successBorderColor : context.errorBgColor;
    final amount = _n(tx['amount']);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: context.borderColor)),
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
                    style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w600, color: context.textPrimary))),
                if (isAuto) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(color: context.purpleBgColor, borderRadius: BorderRadius.circular(6)),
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
                child: Text(isIncome ? 'finance_milk_income'.tr() : 'finance_expenses_month'.tr(),
                    style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 6),
              Text(_fmtDate(tx['transaction_date']),
                  style: TextStyle(fontSize: _rfs(11), color: context.textSecondary)),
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
              onPressed: tx['id'] != null ? () => _deleteConfirm(tx['id'].toString()) : null,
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
        title: Text('common_delete'.tr()),
        content: Text('tasks_delete_body'.tr()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('common_cancel'.tr())),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('common_delete'.tr(), style: const TextStyle(color: Color(0xFFDC2626)))),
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
    final unitCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    String date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(DateTime.now()));
    bool ocrBusy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) {
        Future<void> runOcr() async {
          setSt(() => ocrBusy = true);
          try {
            final file = await OcrService.pickFile();
            if (file == null) { setSt(() => ocrBusy = false); return; }
            final result = await OcrService.extract(file, type: 'receipt');
            final f = result.fields;
            setSt(() {
              ocrBusy = false;
              if (f['amount'] != null) amtCtrl.text = f['amount']!;
              if (f['description'] != null) descCtrl.text = f['description']!;
              if (f['category'] != null) {
                final cat = f['category']!;
                if (type == 'income' && _incomeCats.contains(cat)) category = cat;
                if (type == 'expense' && _expenseCats.contains(cat)) category = cat;
              }
              if (f['date'] != null) {
                try {
                  final parts = f['date']!.split('/');
                  if (parts.length == 3) {
                    final yr = parts[2].length == 2 ? '20${parts[2]}' : parts[2];
                    final d = DateTime(int.parse(yr), int.parse(parts[1]), int.parse(parts[0]));
                    date = DateFormat('yyyy-MM-dd').format(d);
                    dateCtrl.text = DateFormat('dd/MM/yyyy').format(d);
                  }
                } catch (_) {}
              }
            });
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Scanned ${result.foundCount} field(s) from document'),
                    backgroundColor: const Color(0xFF16A34A)));
            }
          } on OcrException catch (e) {
            setSt(() => ocrBusy = false);
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(e.message), backgroundColor: const Color(0xFFDC2626)));
          } on DioException catch (e) {
            setSt(() => ocrBusy = false);
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Network error: ${e.message ?? 'Unknown'}'), backgroundColor: const Color(0xFFDC2626)));
          }
        }

        return AlertDialog(
          title: Text('finance_income_expense'.tr()),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            // OCR scan button
            GestureDetector(
              onTap: ocrBusy ? null : runOcr,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFB45309), Color(0xFFD97706)]),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ocrBusy
                    ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                        SizedBox(width: 8),
                        Text('Scanning...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                      ])
                    : const Row(children: [
                        Icon(Icons.document_scanner_outlined, color: Colors.white, size: 18),
                        SizedBox(width: 8),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Scan Receipt / Bill', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                          Text('Auto-fills: amount, date, category', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        ])),
                        Icon(Icons.chevron_right, color: Colors.white70, size: 16),
                      ]),
              ),
            ),
            const SizedBox(height: 12),
            // Type toggle
            Container(
              decoration: BoxDecoration(color: context.neutralBgColor, borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                Expanded(child: _typeBtn(ctx, setSt, 'income', type, () => setSt(() { type = 'income'; category = 'milk_sales'; }))),
                Expanded(child: _typeBtn(ctx, setSt, 'expense', type, () => setSt(() { type = 'expense'; category = 'feed'; }))),
              ]),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: category,
              decoration: InputDecoration(labelText: 'health_treatment_type'.tr(), border: const OutlineInputBorder(), isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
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
              child: IgnorePointer(child: _tf(dateCtrl, 'health_date'.tr())),
            ),
            const SizedBox(height: 10),
            _tf(amtCtrl, 'health_cost'.tr(), num: true),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(flex: 2, child: _tf(qtyCtrl, 'health_dosage'.tr(), num: true)),
              const SizedBox(width: 8),
              Expanded(child: _tf(unitCtrl, 'health_batch_hint'.tr())),
            ]),
            const SizedBox(height: 10),
            _tf(descCtrl, 'health_notes'.tr()),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('common_cancel'.tr())),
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
              child: Text('common_save'.tr()),
            ),
          ],
        );
      }),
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
          Text(isIncome ? 'finance_milk_income'.tr() : 'finance_expenses_month'.tr(),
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
