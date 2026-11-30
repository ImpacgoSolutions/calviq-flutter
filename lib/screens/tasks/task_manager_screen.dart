import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/task_service.dart';
import '../../services/paginated_list_controller.dart';
import '../../services/auth/api_client.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class TaskManagerScreen extends StatefulWidget {
  const TaskManagerScreen({super.key});
  @override
  State<TaskManagerScreen> createState() => _TaskManagerScreenState();
}

class _TaskManagerScreenState extends State<TaskManagerScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  // Server-side pagination: one controller per tab, 50 tasks per page.
  final _all = PaginatedListController(endpoint: '/tasks');
  final _today = PaginatedListController(endpoint: '/tasks/today', includeTotal: true);
  final _overdue = PaginatedListController(endpoint: '/tasks/overdue', includeTotal: true);
  // "All" tab label = open (not completed) tasks, counted on the server:
  // total tasks − completed tasks (both via pagination.total_records).
  int _openCount = 0;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(() { if (!_tabs.indexIsChanging) setState(() {}); });
    for (final l in [_all, _today, _overdue]) {
      l.addListener(_onListChanged);
    }
    _load();
  }

  @override
  void dispose() {
    for (final l in [_all, _today, _overdue]) {
      l.removeListener(_onListChanged);
      l.dispose();
    }
    _tabs.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  /// Reloads page 1 of every tab plus the open-task count.
  /// Used on open, pull-to-refresh and after add / complete / delete.
  Future<void> _load() => Future.wait([
        _all.refresh(),
        _today.refresh(),
        _overdue.refresh(),
        _loadOpenCount(),
      ]);

  /// `pagination.total_records` of a 1-row page (exact server-side count).
  Future<int?> _countTasks(String query) async {
    try {
      final r = await ApiClient.getRaw('/tasks?limit=1&include_total=true$query');
      final pg = r is Map ? r['pagination'] : null;
      return pg is Map ? (pg['total_records'] as num?)?.toInt() : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadOpenCount() async {
    final res = await Future.wait([_countTasks(''), _countTasks('&status=completed')]);
    if (!mounted || res[0] == null || res[1] == null) return;
    final open = res[0]! - res[1]!;
    setState(() => _openCount = open < 0 ? 0 : open);
  }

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
        title: Text('tasks_title'.tr(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: const [],
        bottom: TabBar(
          controller: _tabs,
          labelColor: const Color(0xFFEA580C),
          unselectedLabelColor: context.textSecondary,
          indicatorColor: const Color(0xFFEA580C),
          tabs: [
            Tab(text: 'tasks_tab_all'.tr(args: [_openCount.toString()])),
            Tab(text: 'tasks_tab_today'.tr(args: [_today.total.toString()])),
            Tab(text: _overdue.total > 0 ? 'tasks_tab_overdue'.tr(args: [_overdue.total.toString()]) : 'tasks_tab_overdue'.tr(args: ['0'])),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFFEA580C),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text('tasks_new_task'.tr(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: !_all.hasStarted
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

  Widget _buildList(PaginatedListController list) {
    final items = list.items;
    if (list.isLoading && items.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFEA580C)));
    }
    if (items.isEmpty) return list.hasError ? _buildError(list) : _emptyState();
    return RefreshIndicator(
      color: const Color(0xFFEA580C),
      onRefresh: _load,
      child: NotificationListener<ScrollNotification>(
        onNotification: list.onScroll,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: items.length + (list.hasNext || list.hasError ? 1 : 0),
          itemBuilder: (_, i) => i < items.length
              ? _taskCard(items[i])
              : _buildListFooter(list),
        ),
      ),
    );
  }

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildListFooter(PaginatedListController list) {
    if (list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFFEA580C)),
            label: Text('common_failed'.tr(), style: const TextStyle(color: Color(0xFFEA580C))),
          ),
        ),
      );
    }
    // Trigger the next page if the list is shorter than the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => list.loadMore());
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(width: 22, height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFFEA580C))),
      ),
    );
  }

  Widget _buildError(PaginatedListController list) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 8),
          Text('common_failed'.tr(), style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: list.retry, child: const Text('Retry')),
        ]),
      );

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
      color: context.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isOverdueTask ? const Color(0xFFDC2626).withValues(alpha: 0.4)
              : context.borderColor,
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
                    color: isCompleted ? const Color(0xFF94A3B8) : context.textPrimary,
                    decoration: isCompleted ? TextDecoration.lineThrough : null,
                  ),
                )),
                _statusChip(status),
              ]),
              if (task['description'] != null && task['description'].toString().isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(task['description'].toString(),
                    style: TextStyle(fontSize: 12, color: context.textSecondary),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 4, children: [
                _chip(TaskService.categoryLabel(task['category']?.toString()),
                    context.neutralBgColor, const Color(0xFF475569)),
                if (task['due_date'] != null)
                  _chip(
                    '📅 ${_fmtDate(task['due_date'])}',
                    isOverdueTask ? context.errorBgColor : context.neutralBgColor,
                    isOverdueTask ? const Color(0xFFDC2626) : const Color(0xFF475569),
                  ),
                if (task['assigned_to_name'] != null && task['assigned_to_name'].toString().isNotEmpty)
                  _chip('👤 ${task['assigned_to_name']}',
                      context.neutralBgColor, const Color(0xFF475569)),
              ]),
            ]),
          )),
          // Actions
          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (!isCompleted)
              IconButton(
                icon: const Icon(Icons.check_circle_outline, color: Color(0xFF16A34A), size: 20),
                onPressed: () => _confirmComplete(task),
                tooltip: 'tasks_mark_complete'.tr(),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                constraints: const BoxConstraints(),
              ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
              onPressed: () => _confirmDelete(task['id'].toString()),
              tooltip: 'tasks_delete'.tr(),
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
      case 'completed': color = const Color(0xFF16A34A); bg = context.successBorderColor; break;
      case 'in_progress': color = const Color(0xFF2563EB); bg = context.infoBgColor; break;
      default: color = const Color(0xFF64748B); bg = context.neutralBgColor;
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
        title: Text('tasks_mark_complete_title'.tr()),
        content: Text('tasks_mark_complete_body'.tr(args: [task['title']?.toString() ?? ''])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('common_cancel'.tr())),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('tasks_complete_btn'.tr()),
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
        title: Text('tasks_delete_title'.tr()),
        content: Text('tasks_delete_body'.tr()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('common_cancel'.tr())),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('tasks_delete'.tr(), style: const TextStyle(color: Color(0xFFDC2626)))),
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
          title: Text('tasks_new_task'.tr()),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            _tf(titleCtrl, 'tasks_title_label'.tr()),
            const SizedBox(height: 10),
            _tf(descCtrl, 'tasks_description'.tr()),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(
                value: priority,
                decoration: InputDecoration(labelText: 'tasks_priority'.tr(), border: const OutlineInputBorder(), isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                items: priorities.map((p) => DropdownMenuItem(value: p, child: Text(TaskService.priorityLabel(p)))).toList(),
                onChanged: (v) => setSt(() => priority = v!),
              )),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String>(
                value: category,
                decoration: InputDecoration(labelText: 'tasks_category'.tr(), border: const OutlineInputBorder(), isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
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
                  labelText: 'tasks_due_date'.tr(),
                  suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
                  border: const OutlineInputBorder(), isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  hintText: dateCtrl.text.isEmpty ? 'tasks_pick_date'.tr() : null,
                ),
              )),
            ),
            const SizedBox(height: 10),
            _tf(assignCtrl, 'tasks_assign_to'.tr()),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('common_cancel'.tr())),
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
              child: Text('common_save'.tr()),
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
    final idx = _tabs.index;
    if (idx == 2) {
      // Overdue tab — no overdue tasks is a good thing
      return const EmptyStateWidget(
        icon: Icons.check_circle_outline,
        title: 'No Completed Tasks',
        subtitle: 'Tasks you mark as done will appear here.',
      );
    }
    return const EmptyStateWidget(
      icon: Icons.task_alt,
      title: 'No Pending Tasks',
      subtitle: 'All tasks are done! New tasks will appear here.',
    );
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString(); }
  }
}
