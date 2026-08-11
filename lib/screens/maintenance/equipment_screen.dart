import 'package:flutter/material.dart';
import 'package:dfms/services/equipment_service.dart';

class EquipmentScreen extends StatefulWidget {
  const EquipmentScreen({super.key});

  @override
  State<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends State<EquipmentScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  List<Map<String, dynamic>> _equipment = [];
  List<Map<String, dynamic>> _allLogs = [];
  bool _loadingEquipment = true;
  bool _loadingLogs = true;

  static const _orange = Color(0xFFF97316);
  static const _bg = Color(0xFFF8FAFC);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) setState(() {});
    });
    _loadEquipment();
    _loadAllLogs();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadEquipment() async {
    setState(() => _loadingEquipment = true);
    final data = await EquipmentService.getEquipment();
    if (!mounted) return;
    setState(() {
      _equipment = data;
      _loadingEquipment = false;
    });
  }

  Future<void> _loadAllLogs() async {
    setState(() => _loadingLogs = true);
    final data = await EquipmentService.getMaintenanceLogs();
    if (!mounted) return;
    setState(() {
      _allLogs = data;
      _loadingLogs = false;
    });
  }

  Future<void> _refreshAll() async {
    await Future.wait([_loadEquipment(), _loadAllLogs()]);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Equipment Maintenance',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1E293B)),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: _orange),
            onPressed: _refreshAll,
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelColor: _orange,
          unselectedLabelColor: const Color(0xFF64748B),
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
            onRefresh: _loadEquipment,
            onAdd: _showAddEquipmentDialog,
            onTap: _showEquipmentBottomSheet,
            onDelete: _deleteEquipment,
          ),
          _MaintenanceLogTab(
            logs: _allLogs,
            loading: _loadingLogs,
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
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Add Equipment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
              },
              child: const Text('Save'),
            ),
          ],
        ),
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

// ── Tab 1: Equipment List ──────────────────────────────────────────────────────

class _EquipmentTab extends StatelessWidget {
  final List<Map<String, dynamic>> equipment;
  final bool loading;
  final Future<void> Function() onRefresh;
  final VoidCallback onAdd;
  final void Function(Map<String, dynamic>) onTap;
  final void Function(String) onDelete;

  const _EquipmentTab({
    required this.equipment,
    required this.loading,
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
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.5,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(40),
                      ),
                      child: const Icon(Icons.build_outlined,
                          size: 40, color: Color(0xFFF97316)),
                    ),
                    const SizedBox(height: 20),
                    const Text('No equipment yet',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B))),
                    const SizedBox(height: 8),
                    const Text('Tap the + button to add equipment.',
                        style:
                            TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      color: const Color(0xFFF97316),
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: equipment.length,
        itemBuilder: (_, i) => _EquipmentCard(
          item: equipment[i],
          onTap: () => onTap(equipment[i]),
          onDelete: () => onDelete(equipment[i]['id'].toString()),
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
              : const Color(0xFFE2E8F0),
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
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E293B)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          EquipmentService.typeLabel(
                              item['type']?.toString() ?? ''),
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF64748B)),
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
                    'Last Service',
                    _fmtDate(item['last_service_date']),
                    false,
                  ),
                  const SizedBox(width: 8),
                  _dateChip(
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
                  style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                      height: 1.4),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.touch_app_outlined,
                      size: 13, color: Color(0xFF94A3B8)),
                  const SizedBox(width: 4),
                  const Text('Tap to view maintenance logs',
                      style: TextStyle(
                          fontSize: 11, color: Color(0xFF94A3B8))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dateChip(String label, String value, bool highlight) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: highlight
              ? const Color(0xFFFEE2E2)
              : const Color(0xFFF1F5F9),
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
                        : const Color(0xFF94A3B8),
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
  final Future<void> Function() onRefresh;
  final void Function(String) onDelete;

  const _MaintenanceLogTab({
    required this.logs,
    required this.loading,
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
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.5,
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.history_outlined,
                        size: 56, color: Color(0xFF94A3B8)),
                    SizedBox(height: 16),
                    Text('No maintenance logs yet',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B))),
                    SizedBox(height: 6),
                    Text('Tap an equipment card to add a log.',
                        style: TextStyle(
                            fontSize: 13, color: Color(0xFF64748B))),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      color: const Color(0xFFF97316),
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: logs.length,
        itemBuilder: (_, i) {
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
              side: const BorderSide(color: Color(0xFFE2E8F0)),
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
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1E293B)),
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
                                  _fmtDate(log['date']),
                                  Icons.calendar_today_outlined),
                              if (log['cost'] != null)
                                _chip(
                                    '₹${log['cost']}',
                                    Icons.currency_rupee),
                              if (log['technician'] != null &&
                                  log['technician'].toString().isNotEmpty)
                                _chip(log['technician'].toString(),
                                    Icons.person_outline),
                            ],
                          ),
                          if (log['description'] != null &&
                              log['description'].toString().isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              log['description'].toString(),
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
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
                                const Icon(Icons.settings_outlined,
                                    size: 12, color: Color(0xFF94A3B8)),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Parts: ${log['parts_replaced']}',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF94A3B8)),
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
    );
  }

  Widget _chip(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: const Color(0xFF64748B)),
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
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    setState(() => _loading = true);
    final data = await EquipmentService.getMaintenanceLogs(
        equipmentId: widget.equipment['id'].toString());
    if (!mounted) return;
    setState(() {
      _logs = data;
      _loading = false;
    });
  }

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
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
                      color: const Color(0xFFCBD5E1),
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
                              style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1E293B)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              EquipmentService.typeLabel(
                                  eq['type']?.toString() ?? ''),
                              style: const TextStyle(
                                  fontSize: 13, color: Color(0xFF64748B)),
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
                      _infoChip('Last Service',
                          _fmtDate(eq['last_service_date'])),
                      const SizedBox(width: 8),
                      _infoChip('Next Service',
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
                      const Text(
                        'Maintenance Logs',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B)),
                      ),
                      const Spacer(),
                      if (_logs.isNotEmpty)
                        Text(
                          '${_logs.length} record${_logs.length == 1 ? '' : 's'}',
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF64748B)),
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
                          ? const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.history_outlined,
                                      size: 48, color: Color(0xFF94A3B8)),
                                  SizedBox(height: 12),
                                  Text('No logs for this equipment',
                                      style: TextStyle(
                                          color: Color(0xFF64748B),
                                          fontSize: 14)),
                                ],
                              ),
                            )
                          : ListView.builder(
                              controller: scrollCtrl,
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 100),
                              itemCount: _logs.length,
                              itemBuilder: (_, i) =>
                                  _logCard(_logs[i]),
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

  Widget _logCard(Map<String, dynamic> log) {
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
        side: const BorderSide(color: Color(0xFFE2E8F0)),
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
                          _fmtDate(log['date']),
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                    if (log['description'] != null &&
                        log['description'].toString().isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        log['description'].toString(),
                        style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF1E293B),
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
                          _miniChip('₹${log['cost']}'),
                        if (log['technician'] != null &&
                            log['technician'].toString().isNotEmpty)
                          _miniChip(log['technician'].toString()),
                        if (log['parts_replaced'] != null &&
                            log['parts_replaced'].toString().isNotEmpty)
                          _miniChip('Parts: ${log['parts_replaced']}'),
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

  Widget _infoChip(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF94A3B8),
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

  Widget _miniChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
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
                  'date': date,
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
