import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/compliance_service.dart';
import '../../services/finance_service.dart';
import '../../services/paginated_list_controller.dart';
import '../../widgets/cow_tag_autocomplete.dart';
import '../../widgets/ocr_dialog_button.dart';
import '../../widgets/animal_picker_scanner.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class MovementRegisterScreen extends StatefulWidget {
  const MovementRegisterScreen({super.key});
  @override
  State<MovementRegisterScreen> createState() => _MovementRegisterScreenState();
}

class _MovementRegisterScreenState extends State<MovementRegisterScreen> {
  // Server-side pagination: records are loaded 50 at a time as the user
  // scrolls; the type chips and the tag search are applied by the server.
  final _list = PaginatedListController(endpoint: '/compliance/movements');
  Timer? _searchDebounce;
  String _filter = 'all';
  final _searchCtrl = TextEditingController();

  static const _types = ['all', 'purchase', 'sale', 'transfer', 'death', 'birth', 'loan_in', 'loan_out'];

  @override
  void initState() {
    super.initState();
    _list.addListener(_onListChanged);
    _list.setFilters(_serverFilters());
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _list.removeListener(_onListChanged);
    _list.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  // Same params the service sent: animal_tag (partial match) + movement_type.
  Map<String, String?> _serverFilters() => {
        'movement_type': _filter == 'all' ? null : _filter,
        'animal_tag': _searchCtrl.text.trim(),
      };

  /// Applies the current search / type chip (resets to page 1 on the server).
  void _applyFilters() {
    _searchDebounce?.cancel();
    _list.setFilters(_serverFilters());
  }

  void _onSearchChanged(String _) {
    setState(() {}); // updates the clear button
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), _applyFilters);
  }

  /// Reloads page 1 keeping the current filters (pull-to-refresh, add, delete).
  Future<void> _load() => _list.refresh();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor, elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('compliance_movement'.tr(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: const [],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFF2563EB),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text('common_record'.tr(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: Column(children: [
        // Search bar
        Container(
          color: context.cardColor,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'health_search_hint'.tr(),
              hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF94A3B8), size: 20),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(icon: const Icon(Icons.clear, size: 18), onPressed: () { _searchCtrl.clear(); setState(() {}); _applyFilters(); })
                  : null,
              filled: true, fillColor: context.bgColor,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
            onChanged: _onSearchChanged,
            onSubmitted: (_) => _applyFilters(),
          ),
        ),
        // Filter chips
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: _types.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final t = _types[i];
              final selected = t == _filter;
              return GestureDetector(
                onTap: () { setState(() => _filter = t); _applyFilters(); },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: selected ? const Color(0xFF2563EB) : context.cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: selected ? const Color(0xFF2563EB) : context.borderColor),
                  ),
                  child: Text(
                    t == 'all' ? 'cow_list_filter_all'.tr() : ComplianceService.movementTypeLabel(t),
                    style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : context.textSecondary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        // List
        Expanded(
          child: !_list.hasStarted || (_list.isLoading && _list.items.isEmpty)
              ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
              : _list.items.isEmpty
                  ? (_list.hasError ? _buildError() : _emptyState())
                  : RefreshIndicator(
                      color: const Color(0xFF2563EB),
                      onRefresh: _load,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _list.onScroll,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: _list.items.length + (_list.hasNext || _list.hasError ? 1 : 0),
                          itemBuilder: (_, i) => i < _list.items.length
                              ? _card(_list.items[i])
                              : _buildListFooter(),
                        ),
                      ),
                    ),
        ),
      ]),
    );
  }

  Widget _card(Map<String, dynamic> item) {
    final type = item['movement_type']?.toString() ?? '';
    final isIn = ['purchase', 'birth', 'loan_in'].contains(type);
    final color = isIn ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
    final bg = isIn ? context.successBorderColor : context.errorBgColor;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: context.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(isIn ? Icons.arrow_downward : Icons.arrow_upward, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Tag: ${item['animal_tag'] ?? '?'}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
                child: Text(ComplianceService.movementTypeLabel(type),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
              ),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              Icon(Icons.calendar_today_outlined, size: 13, color: context.textSecondary),
              const SizedBox(width: 4),
              Flexible(child: Text(_fmtDate(item['movement_date']),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: context.textSecondary))),
              if (item['counterparty_name'] != null && item['counterparty_name'].toString().isNotEmpty) ...[
                const SizedBox(width: 8),
                Icon(Icons.person_outline, size: 13, color: context.textSecondary),
                const SizedBox(width: 3),
                Expanded(child: Text(item['counterparty_name'].toString(),
                    style: TextStyle(fontSize: 12, color: context.textSecondary),
                    overflow: TextOverflow.ellipsis)),
              ],
            ]),
            if (item['from_location'] != null || item['to_location'] != null) ...[
              const SizedBox(height: 4),
              Text(
                [
                  if (item['from_location'] != null) 'From: ${item['from_location']}',
                  if (item['to_location'] != null) 'To: ${item['to_location']}',
                ].join('  →  '),
                style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
            ],
          ])),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 18),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => _deleteConfirm(item['id'].toString()),
          ),
        ]),
      ),
    );
  }

  void _showAddDialog() {
    String type = 'purchase';
    String animalType = 'cow';
    String animalTag = '';
    String? ocrAnimalTag;
    final fromCtrl = TextEditingController();
    final toCtrl = TextEditingController();
    final partyCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(DateTime.now()));

    final typeOptions = ['purchase', 'sale', 'transfer', 'death', 'birth', 'loan_in', 'loan_out'];
    final animalTypes = ['cow', 'calf', 'bull', 'heifer'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text('common_record'.tr()),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            OcrDialogButton(
              type: 'movement',
              color: const Color(0xFF2563EB),
              onExtracted: (f) => setSt(() {
                if (f['animal_tag'] != null) {
                  ocrAnimalTag = f['animal_tag'];
                  animalTag    = f['animal_tag']!;
                }
                if (f['from_location']    != null) fromCtrl.text   = f['from_location']!;
                if (f['to_location']      != null) toCtrl.text     = f['to_location']!;
                if (f['counterparty_name']!= null) partyCtrl.text  = f['counterparty_name']!;
                if (f['reference_number'] != null) refCtrl.text    = f['reference_number']!;
                if (f['movement_date']    != null) {
                  try {
                    final d = DateFormat('dd/MM/yyyy').parseStrict(f['movement_date']!);
                    date = DateFormat('yyyy-MM-dd').format(d);
                    dateCtrl.text = f['movement_date']!;
                  } catch (_) {}
                }
              }),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: type,
              decoration: InputDecoration(labelText: 'compliance_movement'.tr(), border: const OutlineInputBorder(), isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
              items: typeOptions.map((t) => DropdownMenuItem(value: t, child: Text(ComplianceService.movementTypeLabel(t)))).toList(),
              onChanged: (v) => setSt(() => type = v!),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: CowTagAutocomplete(
                key: ValueKey(ocrAnimalTag ?? ''),
                label: 'add_cow_tag_number'.tr(),
                initialValue: ocrAnimalTag,
                onSelected: (tag) => setSt(() { animalTag = tag; ocrAnimalTag = tag; }),
                onQrScan: () async {
                  final result = await Navigator.of(context).push<Map<String, dynamic>>(
                    MaterialPageRoute(builder: (_) => const AnimalPickerScanner()),
                  );
                  if (result != null) {
                    final tag = result['tag_number']?.toString() ?? '';
                    setSt(() { animalTag = tag; ocrAnimalTag = tag; });
                    return tag;
                  }
                  return null;
                },
              )),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String>(
                value: animalType,
                decoration: InputDecoration(labelText: 'dashboard_select_type'.tr(), border: const OutlineInputBorder(), isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                items: animalTypes.map((t) => DropdownMenuItem(value: t, child: Text(t[0].toUpperCase() + t.substring(1)))).toList(),
                onChanged: (v) => setSt(() => animalType = v!),
              )),
            ]),
            const SizedBox(height: 10),
            InkWell(
              onTap: () async {
                final p = await showDatePicker(context: ctx, initialDate: DateTime.now(),
                    firstDate: DateTime(2020), lastDate: DateTime.now().add(const Duration(days: 1)));
                if (p != null) {
                  setSt(() {
                    date = DateFormat('yyyy-MM-dd').format(p);
                    dateCtrl.text = DateFormat('dd/MM/yyyy').format(p);
                  });
                }
              },
              child: IgnorePointer(child: _tf(dateCtrl, 'health_date'.tr())),
            ),
            const SizedBox(height: 10),
            _tf(partyCtrl, 'Buyer / Seller / Source'),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _tf(fromCtrl, 'From Location')),
              const SizedBox(width: 8),
              Expanded(child: _tf(toCtrl, 'To Location')),
            ]),
            const SizedBox(height: 10),
            _tf(refCtrl, 'Reference No.'),
            const SizedBox(height: 10),
            _tf(notesCtrl, 'health_notes'.tr()),
            if (['purchase', 'sale'].contains(type)) ...[
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: type == 'purchase' ? 'Purchase Amount (₹)' : 'Sale Amount (₹)',
                  hintText: 'Auto-creates finance entry',
                  border: const OutlineInputBorder(), isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  prefixIcon: const Icon(Icons.currency_rupee, size: 16),
                ),
              ),
            ],
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('common_cancel'.tr())),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
              onPressed: () async {
                if (animalTag.isEmpty) return;
                Navigator.pop(ctx);
                await ComplianceService.addMovement({
                  'animal_tag': animalTag,
                  'animal_type': animalType,
                  'movement_type': type,
                  'movement_date': date,
                  'from_location': fromCtrl.text.trim().isEmpty ? null : fromCtrl.text.trim(),
                  'to_location': toCtrl.text.trim().isEmpty ? null : toCtrl.text.trim(),
                  'counterparty_name': partyCtrl.text.trim().isEmpty ? null : partyCtrl.text.trim(),
                  'reference_number': refCtrl.text.trim().isEmpty ? null : refCtrl.text.trim(),
                  'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                });
                // Auto-create finance entry if amount provided
                final amount = double.tryParse(amountCtrl.text.trim());
                if (amount != null && amount > 0 && ['purchase', 'sale'].contains(type)) {
                  final isIncome = type == 'sale';
                  await FinanceService.addTransaction({
                    'type': isIncome ? 'income' : 'expense',
                    'category': isIncome ? 'cull_cow' : 'other_expense',
                    'amount': amount,
                    'date': date,
                    'description': '${type[0].toUpperCase()}${type.substring(1)} – $animalTag'
                        '${partyCtrl.text.trim().isNotEmpty ? ' (${partyCtrl.text.trim()})' : ''}',
                    'reference': refCtrl.text.trim().isEmpty ? null : refCtrl.text.trim(),
                  });
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Movement saved  •  Finance entry created (${isIncome ? 'Income' : 'Expense'}: ₹${amount.toStringAsFixed(0)})'),
                      backgroundColor: const Color(0xFF16A34A),
                      duration: const Duration(seconds: 5),
                    ));
                  }
                }
                _load();
              },
              child: Text('common_save'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteConfirm(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('common_delete'.tr()),
        content: Text('Remove this movement record? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('common_cancel'.tr())),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('common_delete'.tr(), style: const TextStyle(color: Color(0xFFDC2626)))),
        ],
      ),
    ) ?? false;
    if (ok) { await ComplianceService.deleteMovement(id); _load(); }
  }

  Widget _tf(TextEditingController c, String label) {
    return TextField(
      controller: c,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(), isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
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
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFF2563EB)),
            label: Text('common_failed'.tr(), style: const TextStyle(color: Color(0xFF2563EB))),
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
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF2563EB))),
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

  Widget _emptyState() {
    return const EmptyStateWidget(
      icon: Icons.swap_horiz_rounded,
      title: 'No Movement Records',
      subtitle: 'Animal movements between blocks, paddocks, and locations will appear here.',
    );
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString(); }
  }
}
