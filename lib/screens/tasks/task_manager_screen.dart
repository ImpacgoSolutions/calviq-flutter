import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/task_service.dart';

class TaskManagerScreen extends StatefulWidget {
  const TaskManagerScreen({super.key});
  @override
  State<TaskManagerScreen> createState() => _TaskManagerScreenState();
}

class _TaskManagerScreenState extends State<TaskManagerScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  List<Map<String, dynamic>> _all = [];
  List<Map<String, dynamic>> _today = [];
  List<Map<String, dynamic>> _overdue = [];
  bool _loading = true;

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
    final results = await Future.wait([
      TaskService.getTasks(),
      TaskService.getTodayTasks(),
      TaskService.getOverdueTasks(),
    ]);
    if (!mounted) return;
    setState(() {
      _all = results[0];
      _today = results[1];
      _overdue = results[2];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Task Manager',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        centerTitle: true,
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: Color(0xFFEA580C)), onPressed: _load),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelColor: const Color(0xFFEA580C),
          unselectedLabelColor: const Color(0xFF64748B),
          indicatorColor: const Color(0xFFEA580C),
          tabs: [
            Tab(text: 'All (${_all.where((t) => t['status'] != 'completed').length})'),
            Tab(text: 'Today (${_today.length})'),
            Tab(text: _overdue.isNotEmpty ? 'Overdue (${_overdue.length})' : 'Overdue'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFFEA580C),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('New Task', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFEA580C)))
          : TabBarView(
              controller: _tabs,
              children: [
                _buildList(_all),
                _buildList(_today),
                _buildList(_overdue),
              ],
            ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return _emptyState();
    return RefreshIndicator(
      color: const Color(0xFFEA580C),
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: items.length,
        itemBuilder: (_, i) => _taskCard(items[i]),
      ),
    );
  }

  Widget _taskCard(Map<String, dynamic> task) {
    final priority = task['priority']?.toString() ?? 'medium';
    final status = task['status']?.toString() ?? 'pending';
    final isCompleted = status == 'completed';
    final Color priorityColor;
    switch (priority) {
      case 'high': priorityColor = const Color(0xFFDC2626); break;
      case 'medium': priorityColor = const Color(0xFFD97706); break;
      default: priorityColor = const Color(0xFF16A34A);
    }
    final dueDateStr = task['due_date']?.toString();
    final bool isOverdueTask = dueDateStr != null && !isCompleted &&
        DateTime.tryParse(dueDateStr)?.isBefore(DateTime.now().subtract(const Duration(days: 1))) == true;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isOverdueTask ? const Color(0xFFDC2626).withValues(alpha: 0.4)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Priority indicator
          Container(
            width: 4,
            decoration: BoxDecoration(
              color: isCompleted ? const Color(0xFF94A3B8) : priorityColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12), bottomLeft: Radius.circular(12),
              ),
            ),
          ),
          Expanded(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(
                  task['title']?.toString() ?? '',
                  style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700,
                    color: isCompleted ? const Color(0xFF94A3B8) : const Color(0xFF1E293B),
                    decoration: isCompleted ? TextDecoration.lineThrough : null,
                  ),
                )),
                _statusChip(status),
              ]),
              if (task['description'] != null && task['description'].toString().isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(task['description'].toString(),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 4, children: [
                _chip(TaskService.categoryLabel(task['category']?.toString()),
                    const Color(0xFFF1F5F9), const Color(0xFF475569)),
                if (task['due_date'] != null)
                  _chip(
                    '📅 ${_fmtDate(task['due_date'])}',
                    isOverdueTask ? const Color(0xFFFEE2E2) : const Color(0xFFF1F5F9),
                    isOverdueTask ? const Color(0xFFDC2626) : const Color(0xFF475569),
                  ),
                if (task['assigned_to_name'] != null && task['assigned_to_name'].toString().isNotEmpty)
                  _chip('👤 ${task['assigned_to_name']}',
                      const Color(0xFFF1F5F9), const Color(0xFF475569)),
              ]),
            ]),
          )),
          // Actions
          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (!isCompleted)
              IconButton(
                icon: const Icon(Icons.check_circle_outline, color: Color(0xFF16A34A), size: 20),
                onPressed: () => _confirmComplete(task),
                tooltip: 'Mark complete',
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                constraints: const BoxConstraints(),
              ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
              onPressed: () => _confirmDelete(task['id'].toString()),
              tooltip: 'Delete',
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              constraints: const BoxConstraints(),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _statusChip(String status) {
    final Color color;
    final Color bg;
    switch (status) {
      case 'completed': color = const Color(0xFF16A34A); bg = const Color(0xFFDCFCE7); break;
      case 'in_progress': color = const Color(0xFF2563EB); bg = const Color(0xFFDBEAFE); break;
      default: color = const Color(0xFF64748B); bg = const Color(0xFFF1F5F9);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(TaskService.statusLabel(status),
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
    );
  }

  Widget _chip(String label, Color bg, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
    );
  }

  Future<void> _confirmComplete(Map<String, dynamic> task) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark as Complete'),
        content: Text('Mark "${task['title']}" as completed?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Complete'),
          ),
        ],
      ),
    ) ?? false;
    if (ok) { await TaskService.completeTask(task['id'].toString()); _load(); }
  }

  Future<void> _confirmDelete(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Task'),
        content: const Text('Remove this task permanently?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete', style: TextStyle(color: Color(0xFFDC2626)))),
        ],
      ),
    ) ?? false;
    if (ok) { await TaskService.deleteTask(id); _load(); }
  }

  void _showAddDialog() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final assignCtrl = TextEditingController();
    String priority = 'medium';
    String category = 'general';
    String date = '';
    final dateCtrl = TextEditingController();
    const priorities = ['low', 'medium', 'high'];
    const categories = ['general', 'feeding', 'health', 'milking', 'maintenance', 'reproduction'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('New Task'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            _tf(titleCtrl, 'Title*'),
            const SizedBox(height: 10),
            _tf(descCtrl, 'Description (optional)'),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(
                value: priority,
                decoration: const InputDecoration(labelText: 'Priority', border: OutlineInputBorder(), isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                items: priorities.map((p) => DropdownMenuItem(value: p, child: Text(TaskService.priorityLabel(p)))).toList(),
                onChanged: (v) => setSt(() => priority = v!),
              )),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder(), isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                items: categories.map((c) => DropdownMenuItem(value: c, child: Text(TaskService.categoryLabel(c)))).toList(),
                onChanged: (v) => setSt(() => category = v!),
              )),
            ]),
            const SizedBox(height: 10),
            InkWell(
              onTap: () async {
                final p = await showDatePicker(context: ctx, initialDate: DateTime.now(),
                    firstDate: DateTime.now().subtract(const Duration(days: 1)),
                    lastDate: DateTime.now().add(const Duration(days: 365)));
                if (p != null) {
                  setSt(() {
                    date = DateFormat('yyyy-MM-dd').format(p);
                    dateCtrl.text = DateFormat('dd/MM/yyyy').format(p);
                  });
                }
              },
              child: IgnorePointer(child: TextField(
                controller: dateCtrl,
                decoration: InputDecoration(
                  labelText: 'Due Date (optional)',
                  suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
                  border: const OutlineInputBorder(), isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  hintText: dateCtrl.text.isEmpty ? 'Pick a date' : null,
                ),
              )),
            ),
            const SizedBox(height: 10),
            _tf(assignCtrl, 'Assign to (optional)'),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEA580C), foregroundColor: Colors.white),
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await TaskService.createTask({
                  'title': titleCtrl.text.trim(),
                  'description': descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                  'priority': priority,
                  'category': category,
                  'due_date': date.isEmpty ? null : date,
                  'assigned_to_name': assignCtrl.text.trim().isEmpty ? null : assignCtrl.text.trim(),
                });
                _load();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tf(TextEditingController c, String label) {
    return TextField(
      controller: c,
      decoration: InputDecoration(
        labelText: label, border: const OutlineInputBorder(), isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }

  Widget _emptyState() {
    final labels = ['No tasks yet', 'Nothing due today', 'No overdue tasks'];
    final icons = [Icons.task_outlined, Icons.today, Icons.check_circle_outline];
    final colors = [const Color(0xFFEA580C), const Color(0xFF2563EB), const Color(0xFF16A34A)];
    final bgs = [const Color(0xFFFFF7ED), const Color(0xFFDBEAFE), const Color(0xFFDCFCE7)];
    final idx = _tabs.index;
    return Center(child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 80, height: 80,
          decoration: BoxDecoration(color: bgs[idx], borderRadius: BorderRadius.circular(40)),
          child: Icon(icons[idx], size: 40, color: colors[idx]),
        ),
        const SizedBox(height: 20),
        Text(labels[idx],
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        const SizedBox(height: 8),
        if (idx == 2)
          const Text('Great job! All tasks are up to date.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
        if (idx != 2)
          const Text('Tap the + button to add a new task.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
      ]),
    ));
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString(); }
  }
}
