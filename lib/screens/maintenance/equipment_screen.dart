import 'package:flutter/material.dart';
import 'package:calviq/services/equipment_service.dart';
import 'package:calviq/services/ocr_service.dart';
import 'package:calviq/services/paginated_list_controller.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class EquipmentScreen extends StatefulWidget {
  const EquipmentScreen({super.key});

  @override
  State<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends State<EquipmentScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  // Both lists load 50 at a time from the server (cursor paging) and are
  // built lazily; the next page loads near the bottom of each tab.
  final PaginatedListController _equipList = PaginatedListController(
      endpoint: EquipmentService.equipmentEndpoint, pageSize: 50);
  final PaginatedListController _logList = PaginatedListController(
      endpoint: EquipmentService.maintenanceLogsEndpoint(), pageSize: 50);

  List<Map<String, dynamic>> _equipment = [];
  List<Map<String, dynamic>> _allLogs = [];
  bool get _loadingEquipment => _equipList.isLoading || !_equipList.hasStarted;
  bool get _loadingLogs => _logList.isLoading || !_logList.hasStarted;

  static const _orange = Color(0xFFF97316);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) setState(() {});
    });
    _equipList.addListener(_onEquipChanged);
    _logList.addListener(_onLogsChanged);
    _loadEquipment();
    _loadAllLogs();
    _checkOverdue();
  }

  @override
  void dispose() {
    _equipList.removeListener(_onEquipChanged);
    _logList.removeListener(_onLogsChanged);
    _equipList.dispose();
    _logList.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _onEquipChanged() {
    if (mounted) setState(() => _equipment = _equipList.items);
  }

  void _onLogsChanged() {
    if (mounted) setState(() => _allLogs = _logList.items);
  }

  Future<void> _checkOverdue() async {
    final data = await EquipmentService.getOverdueEquipment();
    if (!mounted) return;
    if (data.isNotEmpty) {
      final names = data.map((e) => e['name']?.toString() ?? '').where((n) => n.isNotEmpty).take(3).join(', ');
      final extra = data.length > 3 ? ' +${data.length - 3} more' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFDC2626),
          duration: const Duration(seconds: 6),
          content: Row(children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(
              'Service Overdue: $names$extra',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
            )),
          ]),
          action: SnackBarAction(
            label: 'View',
            textColor: Colors.white,
            onPressed: () => _tabs.animateTo(0),
          ),
        ),
      );
    }
  }

  Future<void> _loadEquipment() => _equipList.refresh();

  Future<void> _loadAllLogs() => _logList.refresh();

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Equipment Maintenance',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: context.textPrimary),
        ),
        centerTitle: true,
        actions: const [],
        bottom: TabBar(
          controller: _tabs,
          labelColor: _orange,
          unselectedLabelColor: context.textSecondary,
          indicatorColor: _orange,
          tabs: const [
            Tab(text: 'Equipment List'),
            Tab(text: 'Maintenance Log'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _EquipmentTab(
            equipment: _equipment,
            loading: _loadingEquipment,
            pager: _equipList,
            onRefresh: _loadEquipment,
            onAdd: _showAddEquipmentDialog,
            onTap: _showEquipmentBottomSheet,
            onDelete: _deleteEquipment,
          ),
          _MaintenanceLogTab(
            logs: _allLogs,
            loading: _loadingLogs,
            pager: _logList,
            onRefresh: _loadAllLogs,
            onDelete: _deleteLog,
          ),
        ],
      ),
      floatingActionButton: _tabs.index == 0
          ? FloatingActionButton.extended(
              onPressed: _showAddEquipmentDialog,
              backgroundColor: _orange,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Add Equipment',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            )
          : null,
    );
  }

  // ── Equipment actions ──────────────────────────────────────────────────────

  Future<void> _deleteEquipment(String id) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Equipment'),
            content: const Text('Remove this equipment permanently?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Delete',
                      style: TextStyle(color: Color(0xFFEF4444)))),
            ],
          ),
        ) ??
        false;
    if (!mounted) return;
    if (ok) {
      await EquipmentService.deleteEquipment(id);
      if (!mounted) return;
      _loadEquipment();
    }
  }

  Future<void> _deleteLog(String id) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Log Entry'),
            content: const Text('Remove this maintenance log permanently?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Delete',
                      style: TextStyle(color: Color(0xFFEF4444)))),
            ],
          ),
        ) ??
        false;
    if (!mounted) return;
    if (ok) {
      await EquipmentService.deleteMaintenanceLog(id);
      if (!mounted) return;
      _loadAllLogs();
    }
  }

  // ── Add Equipment dialog ───────────────────────────────────────────────────

  void _showAddEquipmentDialog() {
    final nameCtrl = TextEditingController();
    final purchaseDateCtrl = TextEditingController();
    final lastServiceCtrl = TextEditingController();
    final nextServiceCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String type = 'milking_machine';
    String status = 'operational';
    String purchaseDate = '';
    String lastServiceDate = '';
    String nextServiceDate = '';
    bool ocrBusy = false;

    const types = [
      'milking_machine',
      'tractor',
      'pump',
      'generator',
      'other'
    ];
    const statuses = [
      'operational',
      'needs_service',
      'out_of_service',
      'scheduled'
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          Future<void> runOcr() async {
            setSt(() => ocrBusy = true);
            try {
              final file = await OcrService.pickFile();
              if (file == null) { setSt(() => ocrBusy = false); return; }
              final result = await OcrService.extract(file, type: 'equipment');
              final fields = result.fields;
              // Auto-fill name from OCR
              if (fields['name'] != null && fields['name']!.isNotEmpty && nameCtrl.text.trim().isEmpty) {
                nameCtrl.text = fields['name']!;
              }
              // Auto-detect type from equipment category field
              String detectedType = type;
              final cat = (fields['category'] ?? fields['type'] ?? '').toLowerCase();
              if (cat.contains('milking') || cat.contains('milk')) detectedType = 'milking_machine';
              else if (cat.contains('tractor')) detectedType = 'tractor';
              else if (cat.contains('pump')) detectedType = 'pump';
              else if (cat.contains('generator') || cat.contains('genset')) detectedType = 'generator';
              // Auto-fill notes from any additional info
              if (fields['notes'] != null && fields['notes']!.isNotEmpty && notesCtrl.text.trim().isEmpty) {
                notesCtrl.text = fields['notes']!;
              }
              setSt(() { ocrBusy = false; type = detectedType; });
            } catch (_) {
              setSt(() => ocrBusy = false);
            }
          }

          return AlertDialog(
          title: const Text('Add Equipment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // OCR Scan button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _orange,
                      side: const BorderSide(color: Color(0xFFF97316)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: ocrBusy ? null : runOcr,
                    icon: ocrBusy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFF97316)))
                        : const Icon(Icons.document_scanner_outlined, size: 18),
                    label: Text(ocrBusy ? 'Scanning…' : 'Scan Equipment Label / Manual',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ),
                const SizedBox(height: 10),
                _tf(nameCtrl, 'Name*'),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: _dropDecor('Type'),
                  items: types
                      .map((t) => DropdownMenuItem(
                          value: t,
                          child: Text(EquipmentService.typeLabel(t))))
                      .toList(),
                  onChanged: (v) => setSt(() => type = v!),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: status,
                  decoration: _dropDecor('Status'),
                  items: statuses
                      .map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(EquipmentService.statusLabel(s))))
                      .toList(),
                  onChanged: (v) => setSt(() => status = v!),
                ),
                const SizedBox(height: 10),
                _datePicker(ctx, purchaseDateCtrl, 'Purchase Date (optional)',
                    (d, raw) => setSt(() {
                          purchaseDateCtrl.text = d;
                          purchaseDate = raw;
                        })),
                const SizedBox(height: 10),
                _datePicker(
                    ctx, lastServiceCtrl, 'Last Service Date (optional)',
                    (d, raw) => setSt(() {
                          lastServiceCtrl.text = d;
                          lastServiceDate = raw;
                        })),
                const SizedBox(height: 10),
                _datePicker(
                    ctx, nextServiceCtrl, 'Next Service Date (optional)',
                    (d, raw) => setSt(() {
                          nextServiceCtrl.text = d;
                          nextServiceDate = raw;
                        })),
                const SizedBox(height: 10),
                _tf(notesCtrl, 'Notes (optional)', maxLines: 2),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _orange, foregroundColor: Colors.white),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await EquipmentService.addEquipment({
                  'name': nameCtrl.text.trim(),
                  'type': type,
                  'status': status,
                  if (purchaseDate.isNotEmpty) 'purchase_date': purchaseDate,
                  if (lastServiceDate.isNotEmpty)
                    'last_service_date': lastServiceDate,
                  if (nextServiceDate.isNotEmpty)
                    'next_service_date': nextServiceDate,
                  if (notesCtrl.text.trim().isNotEmpty)
                    'notes': notesCtrl.text.trim(),
                });
                if (!mounted) return;
                _loadEquipment();
                _checkOverdue();
              },
              child: const Text('Save'),
            ),
          ],
          );
        },
      ),
    );
  }

  // ── Equipment bottom sheet ─────────────────────────────────────────────────

  void _showEquipmentBottomSheet(Map<String, dynamic> equipment) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _EquipmentBottomSheet(
        equipment: equipment,
        onAddLog: (Map<String, dynamic> data) async {
          await EquipmentService.addMaintenanceLog(
              equipment['id'].toString(), data);
          if (!mounted) return;
          _loadAllLogs();
        },
        onDeleteLog: (String logId) async {
          await EquipmentService.deleteMaintenanceLog(logId);
          if (!mounted) return;
          _loadAllLogs();
        },
      ),
    );
  }

  // ── Shared helpers ─────────────────────────────────────────────────────────

  static TextField _tf(TextEditingController c, String label,
      {int maxLines = 1}) {
    return TextField(
      controller: c,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }

  static InputDecoration _dropDecor(String label) {
    return InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    );
  }

  static Widget _datePicker(
    BuildContext ctx,
    TextEditingController ctrl,
    String label,
    void Function(String display, String raw) onPicked,
  ) {
    return InkWell(
      onTap: () async {
        final p = await showDatePicker(
          context: ctx,
          initialDate: DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (p != null) {
          final raw =
              '${p.year}-${p.month.toString().padLeft(2, '0')}-${p.day.toString().padLeft(2, '0')}';
          final display =
              '${p.day.toString().padLeft(2, '0')}/${p.month.toString().padLeft(2, '0')}/${p.year}';
          ctrl.text = display;
          onPicked(display, raw);
        }
      },
      child: IgnorePointer(
        child: TextField(
          controller: ctrl,
          decoration: InputDecoration(
            labelText: label,
            suffixIcon:
                const Icon(Icons.calendar_today_outlined, size: 18),
            border: const OutlineInputBorder(),
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
        ),
      ),
    );
  }
}

// ── Pagination footer (shared by the paged lists below) ───────────────────────

/// Last row of a paged list: spinner while the next page loads (and asks for
/// it when the list is shorter than the screen), or a retry link on error.
class _PagerFooter extends StatelessWidget {
  final PaginatedListController pager;
  const _PagerFooter({required this.pager});

  static bool shows(PaginatedListController p) => p.hasNext || p.hasError;

  @override
  Widget build(BuildContext context) {
    if (pager.hasError) {
      return Center(
        child: TextButton.icon(
          onPressed: pager.retry,
          icon: const Icon(Icons.refresh, size: 18, color: Color(0xFFF97316)),
          label: const Text('Failed to load. Retry',
              style: TextStyle(color: Color(0xFFF97316))),
        ),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) pager.loadMore();
    });
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
                strokeWidth: 2.5, color: Color(0xFFF97316))),
      ),
    );
  }
}

// ── Tab 1: Equipment List ──────────────────────────────────────────────────────

class _EquipmentTab extends StatelessWidget {
  final List<Map<String, dynamic>> equipment;
  final bool loading;
  final PaginatedListController pager;
  final Future<void> Function() onRefresh;
  final VoidCallback onAdd;
  final void Function(Map<String, dynamic>) onTap;
  final void Function(String) onDelete;

  const _EquipmentTab({
    required this.equipment,
    required this.loading,
    required this.pager,
    required this.onRefresh,
    required this.onAdd,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFFF97316)));
    }
    if (equipment.isEmpty) {
      return RefreshIndicator(
        color: const Color(0xFFF97316),
        onRefresh: onRefresh,
        child: ListView(
          children: const [
            EmptyStateWidget(
              icon: Icons.build_outlined,
              title: 'No Equipment Listed',
              subtitle: 'Add farm equipment to track usage, maintenance, and service schedules.',
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      color: const Color(0xFFF97316),
      onRefresh: onRefresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: pager.onScroll,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: equipment.length + (_PagerFooter.shows(pager) ? 1 : 0),
          itemBuilder: (_, i) => i >= equipment.length
              ? _PagerFooter(pager: pager)
              : _EquipmentCard(
                  item: equipment[i],
                  onTap: () => onTap(equipment[i]),
                  onDelete: () => onDelete(equipment[i]['id'].toString()),
                ),
        ),
      ),
    );
  }
}

class _EquipmentCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _EquipmentCard({
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  bool _isPastDue(dynamic dateVal) {
    if (dateVal == null) return false;
    final d = DateTime.tryParse(dateVal.toString());
    if (d == null) return false;
    return d.isBefore(DateTime.now());
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '—';
    final dt = DateTime.tryParse(d.toString());
    if (dt == null) return d.toString();
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final status = item['status']?.toString() ?? 'operational';
    final statusColor = EquipmentService.statusColor(status);
    final nextService = item['next_service_date'];
    final pastDue = _isPastDue(nextService);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: pastDue
              ? const Color(0xFFEF4444).withValues(alpha: 0.5)
              : context.borderColor,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(_typeIcon(item['type']?.toString()),
                        color: statusColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['name']?.toString() ?? 'Unknown',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          EquipmentService.typeLabel(
                              item['type']?.toString() ?? ''),
                          style: TextStyle(
                              fontSize: 12, color: context.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      EquipmentService.statusLabel(status),
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColor),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: Color(0xFFEF4444), size: 18),
                    onPressed: onDelete,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: 'Delete',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _dateChip(
                    context,
                    'Last Service',
                    _fmtDate(item['last_service_date']),
                    false,
                  ),
                  const SizedBox(width: 8),
                  _dateChip(
                    context,
                    'Next Service',
                    _fmtDate(nextService),
                    pastDue,
                  ),
                ],
              ),
              if (item['notes'] != null &&
                  item['notes'].toString().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  item['notes'].toString(),
                  style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondary,
                      height: 1.4),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.touch_app_outlined,
                      size: 13, color: context.textSecondary),
                  const SizedBox(width: 4),
                  Text('Tap to view maintenance logs',
                      style: TextStyle(
                          fontSize: 11, color: context.textSecondary)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dateChip(BuildContext context, String label, String value, bool highlight) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: highlight
              ? context.errorBgColor
              : context.neutralBgColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 10,
                    color: highlight
                        ? const Color(0xFFEF4444)
                        : context.textSecondary,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 1),
            Text(value,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: highlight
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF475569))),
          ],
        ),
      ),
    );
  }

  IconData _typeIcon(String? type) {
    switch (type) {
      case 'milking_machine':
        return Icons.water_drop_outlined;
      case 'tractor':
        return Icons.agriculture_outlined;
      case 'pump':
        return Icons.settings_input_component_outlined;
      case 'generator':
        return Icons.electrical_services_outlined;
      default:
        return Icons.build_outlined;
    }
  }
}

// ── Tab 2: All Maintenance Logs ────────────────────────────────────────────────

class _MaintenanceLogTab extends StatelessWidget {
  final List<Map<String, dynamic>> logs;
  final bool loading;
  final PaginatedListController pager;
  final Future<void> Function() onRefresh;
  final void Function(String) onDelete;

  const _MaintenanceLogTab({
    required this.logs,
    required this.loading,
    required this.pager,
    required this.onRefresh,
    required this.onDelete,
  });

  String _fmtDate(dynamic d) {
    if (d == null) return '—';
    final dt = DateTime.tryParse(d.toString());
    if (dt == null) return d.toString();
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFFF97316)));
    }
    if (logs.isEmpty) {
      return RefreshIndicator(
        color: const Color(0xFFF97316),
        onRefresh: onRefresh,
        child: ListView(
          children: const [
            EmptyStateWidget(
              icon: Icons.build_outlined,
              title: 'No Equipment Listed',
              subtitle: 'Add farm equipment to track usage, maintenance, and service schedules.',
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      color: const Color(0xFFF97316),
      onRefresh: onRefresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: pager.onScroll,
        child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: logs.length + (_PagerFooter.shows(pager) ? 1 : 0),
        itemBuilder: (_, i) {
          if (i >= logs.length) return _PagerFooter(pager: pager);
          final log = logs[i];
          final mType = log['maintenance_type']?.toString() ?? '';
          final Color typeColor;
          switch (mType) {
            case 'emergency':
              typeColor = const Color(0xFFEF4444);
              break;
            case 'repair':
              typeColor = const Color(0xFFF59E0B);
              break;
            case 'inspection':
              typeColor = const Color(0xFF3B82F6);
              break;
            default:
              typeColor = const Color(0xFF22C55E);
          }
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: context.borderColor),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: typeColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        bottomLeft: Radius.circular(12),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  log['equipment_name']?.toString() ??
                                      log['equipment_id']?.toString() ??
                                      'Equipment',
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: context.textPrimary),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: typeColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  EquipmentService.maintenanceTypeLabel(mType),
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: typeColor),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              _chip(
                                  context,
                                  _fmtDate(log['maintenance_date']),
                                  Icons.calendar_today_outlined),
                              if (log['cost'] != null)
                                _chip(
                                    context,
                                    '₹${log['cost']}',
                                    Icons.currency_rupee),
                              if (log['technician'] != null &&
                                  log['technician'].toString().isNotEmpty)
                                _chip(context, log['technician'].toString(),
                                    Icons.person_outline),
                            ],
                          ),
                          if (log['description'] != null &&
                              log['description'].toString().isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              log['description'].toString(),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: context.textSecondary,
                                  height: 1.4),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          if (log['parts_replaced'] != null &&
                              log['parts_replaced'].toString().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.settings_outlined,
                                    size: 12, color: context.textSecondary),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Parts: ${log['parts_replaced']}',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: context.textSecondary),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Color(0xFFEF4444), size: 20),
                        onPressed: () => onDelete(log['id'].toString()),
                        tooltip: 'Delete',
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
      ),
    );
  }

  Widget _chip(BuildContext context, String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: context.neutralBgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: context.textSecondary),
          const SizedBox(width: 3),
          Text(label,
              style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

// ── Equipment Bottom Sheet ─────────────────────────────────────────────────────

class _EquipmentBottomSheet extends StatefulWidget {
  final Map<String, dynamic> equipment;
  final Future<void> Function(Map<String, dynamic> data) onAddLog;
  final Future<void> Function(String logId) onDeleteLog;

  const _EquipmentBottomSheet({
    required this.equipment,
    required this.onAddLog,
    required this.onDeleteLog,
  });

  @override
  State<_EquipmentBottomSheet> createState() => _EquipmentBottomSheetState();
}

class _EquipmentBottomSheetState extends State<_EquipmentBottomSheet> {
  // This equipment's logs, 50 per page; exact count for the header.
  late final PaginatedListController _pager = PaginatedListController(
    endpoint: EquipmentService.maintenanceLogsEndpoint(
        equipmentId: widget.equipment['id'].toString()),
    pageSize: 50,
    includeTotal: true,
  );
  List<Map<String, dynamic>> _logs = [];
  bool get _loading => _pager.isLoading || !_pager.hasStarted;

  @override
  void initState() {
    super.initState();
    _pager.addListener(_onPagerChanged);
    _loadLogs();
  }

  @override
  void dispose() {
    _pager.removeListener(_onPagerChanged);
    _pager.dispose();
    super.dispose();
  }

  void _onPagerChanged() {
    if (mounted) setState(() => _logs = _pager.items);
  }

  Future<void> _loadLogs() => _pager.refresh();

  String _fmtDate(dynamic d) {
    if (d == null) return '—';
    final dt = DateTime.tryParse(d.toString());
    if (dt == null) return d.toString();
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final eq = widget.equipment;
    final status = eq['status']?.toString() ?? 'operational';
    final statusColor = EquipmentService.statusColor(status);

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Stack(
          children: [
            Column(
              children: [
                // Handle
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.borderColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                // Equipment header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.build_outlined,
                            color: statusColor, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              eq['name']?.toString() ?? 'Equipment',
                              style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: context.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              EquipmentService.typeLabel(
                                  eq['type']?.toString() ?? ''),
                              style: TextStyle(
                                  fontSize: 13, color: context.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          EquipmentService.statusLabel(status),
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: statusColor),
                        ),
                      ),
                    ],
                  ),
                ),
                // Dates
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Row(
                    children: [
                      _infoChip(context, 'Last Service',
                          _fmtDate(eq['last_service_date'])),
                      const SizedBox(width: 8),
                      _infoChip(context, 'Next Service',
                          _fmtDate(eq['next_service_date'])),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Divider(height: 1),
                ),
                // Log list header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Text(
                        'Maintenance Logs',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary),
                      ),
                      const Spacer(),
                      if (_logs.isNotEmpty)
                        Text(
                          '${_pager.total} record${_pager.total == 1 ? '' : 's'}',
                          style: TextStyle(
                              fontSize: 12, color: context.textSecondary),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // Scrollable logs
                Expanded(
                  child: _loading
                      ? const Center(
                          child: CircularProgressIndicator(
                              color: Color(0xFFF97316)))
                      : _logs.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.history_outlined,
                                      size: 48, color: context.textSecondary),
                                  const SizedBox(height: 12),
                                  Text('No logs for this equipment',
                                      style: TextStyle(
                                          color: context.textSecondary,
                                          fontSize: 14)),
                                ],
                              ),
                            )
                          : NotificationListener<ScrollNotification>(
                              onNotification: _pager.onScroll,
                              child: ListView.builder(
                                controller: scrollCtrl,
                                padding:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 100),
                                itemCount: _logs.length +
                                    (_PagerFooter.shows(_pager) ? 1 : 0),
                                itemBuilder: (_, i) => i >= _logs.length
                                    ? _PagerFooter(pager: _pager)
                                    : _logCard(context, _logs[i]),
                              ),
                            ),
                ),
              ],
            ),
            // FAB overlay
            Positioned(
              bottom: 20,
              right: 20,
              child: FloatingActionButton.extended(
                onPressed: _showAddLogDialog,
                backgroundColor: const Color(0xFFF97316),
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text('Add Log',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _logCard(BuildContext context, Map<String, dynamic> log) {
    final mType = log['maintenance_type']?.toString() ?? '';
    final Color typeColor;
    switch (mType) {
      case 'emergency':
        typeColor = const Color(0xFFEF4444);
        break;
      case 'repair':
        typeColor = const Color(0xFFF59E0B);
        break;
      case 'inspection':
        typeColor = const Color(0xFF3B82F6);
        break;
      default:
        typeColor = const Color(0xFF22C55E);
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: typeColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  bottomLeft: Radius.circular(12),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: typeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            EquipmentService.maintenanceTypeLabel(mType),
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: typeColor),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _fmtDate(log['maintenance_date']),
                          style: TextStyle(
                              fontSize: 12, color: context.textSecondary),
                        ),
                      ],
                    ),
                    if (log['description'] != null &&
                        log['description'].toString().isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        log['description'].toString(),
                        style: TextStyle(
                            fontSize: 13,
                            color: context.textPrimary,
                            height: 1.4),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (log['cost'] != null)
                          _miniChip(context, '₹${log['cost']}'),
                        if (log['technician'] != null &&
                            log['technician'].toString().isNotEmpty)
                          _miniChip(context, log['technician'].toString()),
                        if (log['parts_replaced'] != null &&
                            log['parts_replaced'].toString().isNotEmpty)
                          _miniChip(context, 'Parts: ${log['parts_replaced']}'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      color: Color(0xFFEF4444), size: 20),
                  onPressed: () async {
                    await widget.onDeleteLog(log['id'].toString());
                    if (!mounted) return;
                    _loadLogs();
                  },
                  tooltip: 'Delete',
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoChip(BuildContext context, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: context.bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: context.borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 10,
                    color: context.textSecondary,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 1),
            Text(value,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569))),
          ],
        ),
      ),
    );
  }

  Widget _miniChip(BuildContext context, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: context.neutralBgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF475569),
              fontWeight: FontWeight.w600)),
    );
  }

  void _showAddLogDialog() {
    final descCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final techCtrl = TextEditingController();
    final partsCtrl = TextEditingController();
    final dateCtrl = TextEditingController();
    String mType = 'routine';
    String date = '';

    const mTypes = ['routine', 'repair', 'emergency', 'inspection'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(
              'Add Log — ${widget.equipment['name'] ?? 'Equipment'}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: mType,
                  decoration: InputDecoration(
                    labelText: 'Maintenance Type',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 10),
                  ),
                  items: mTypes
                      .map((t) => DropdownMenuItem(
                          value: t,
                          child: Text(
                              EquipmentService.maintenanceTypeLabel(t))))
                      .toList(),
                  onChanged: (v) => setSt(() => mType = v!),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final p = await showDatePicker(
                      context: ctx,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (p != null) {
                      final raw =
                          '${p.year}-${p.month.toString().padLeft(2, '0')}-${p.day.toString().padLeft(2, '0')}';
                      final display =
                          '${p.day.toString().padLeft(2, '0')}/${p.month.toString().padLeft(2, '0')}/${p.year}';
                      setSt(() {
                        dateCtrl.text = display;
                        date = raw;
                      });
                    }
                  },
                  child: IgnorePointer(
                    child: TextField(
                      controller: dateCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Date*',
                        suffixIcon: Icon(Icons.calendar_today_outlined,
                            size: 18),
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                            horizontal: 10, vertical: 10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: costCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Cost (optional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: techCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Technician (optional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: partsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Parts Replaced (optional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF97316),
                  foregroundColor: Colors.white),
              onPressed: () async {
                if (date.isEmpty) return;
                Navigator.pop(ctx);
                await widget.onAddLog({
                  'maintenance_type': mType,
                  'maintenance_date': date,
                  if (costCtrl.text.trim().isNotEmpty)
                    'cost': double.tryParse(costCtrl.text.trim()) ??
                        costCtrl.text.trim(),
                  if (techCtrl.text.trim().isNotEmpty)
                    'technician': techCtrl.text.trim(),
                  if (descCtrl.text.trim().isNotEmpty)
                    'description': descCtrl.text.trim(),
                  if (partsCtrl.text.trim().isNotEmpty)
                    'parts_replaced': partsCtrl.text.trim(),
                });
                if (!mounted) return;
                _loadLogs();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
