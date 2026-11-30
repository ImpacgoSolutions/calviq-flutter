//lib/screens/health/all_tasks_screen.dart
import '../../services/paginated_list_controller.dart';
import '../../services/merged_paged_list.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';import '../../services/auth/api_client.dart';
import '../../widgets/empty_state.dart';

class AllTasksScreen extends StatefulWidget {
  const AllTasksScreen({super.key});

  @override
  State<AllTasksScreen> createState() => _AllTasksScreenState();
}

class _AllTasksScreenState extends State<AllTasksScreen> {
  // Follow-up treatments, scheduled vaccinations and open issues, merged by
  // date (soonest first) and loaded 50 at a time per endpoint, filtered on the
  // server — instead of downloading all three lists and sorting on every build.
  late final MergedPagedList _list = MergedPagedList([
    MergedSource(
      key: 'treatment',
      controller: PaginatedListController(endpoint: '/treatments', filters: const {
        'requires_followup': 'true', 'sort_by': 'next_treatment_date', 'sort_order': 'asc'}),
      dateOf: (r) => DateTime.tryParse(r['next_treatment_date']?.toString() ?? ''),
    ),
    MergedSource(
      key: 'vaccination',
      controller: PaginatedListController(endpoint: '/vaccinations', filters: const {
        'status': 'Scheduled', 'sort_by': 'scheduled_date', 'sort_order': 'asc'}),
      dateOf: (r) => DateTime.tryParse(r['scheduled_date']?.toString() ?? ''),
    ),
    MergedSource(
      key: 'issue',
      controller: PaginatedListController(endpoint: '/issues', filters: const {
        'sort_by': 'created_at', 'sort_order': 'asc'}),
      dateOf: (r) => DateTime.tryParse(r['created_at']?.toString() ?? ''),
    ),
  ], newestFirst: false);

  String _filterType = 'all'; // all, treatments, vaccinations, issues
  List<Map<String, dynamic>> _tasks = const [];

  @override
  void initState() {
    super.initState();
    _list.addListener(_onListChanged);
    _list.refresh();
  }

  @override
  void dispose() {
    _list.removeListener(_onListChanged);
    _list.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (!mounted) return;
    setState(() => _tasks = _list.items
        .map(_toTask)
        .whereType<Map<String, dynamic>>()
        .toList(growable: false));
  }

  Future<void> _fetchAllData() => _list.refresh();

  bool get _isLoading => _list.isLoading && _tasks.isEmpty;
  String? get _errorMessage =>
      _list.hasError && _tasks.isEmpty ? 'Failed to load tasks: ${_list.error}' : null;

Future<void> _markVaccinationComplete(String id) async {
  try {
    await ApiClient.put(
      "/vaccinations/$id/status",
      {
        'status': 'Administered',
        'administeredDate':
            DateFormat('yyyy-MM-dd').format(DateTime.now()),
      },
    );
    await _fetchAllData();
  }catch (e) {
    print('Error completing vaccination: $e');
    rethrow;
  }
}

Future<void> _markTreatmentFollowUpComplete(
    Map<String, dynamic> treatment) async {
  try {
    await ApiClient.put(
      "/treatments/${treatment['id']}",
      {
        'requiresFollowup': false,
      },
    );
    await _fetchAllData();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Treatment follow-up marked as completed'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    }
  } catch (e) {
    print('Error completing treatment: $e');
  }
}
Future<void> _markIssueResolved(String id) async {
  try {
    await ApiClient.put(
      "/issues/$id/resolve",
      {
        'resolvedBy': 'Farm Staff',
        'resolution': 'Issue resolved',
        'resolved': true,
        'resolved_date':
            DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now()),
      },
    );

    await _fetchAllData();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Issue resolved successfully'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    }
  } catch (e) {
    print('Error resolving issue: $e');
  }
}
  Map<String, dynamic>? _toTask(Map<String, dynamic> row) {
    switch (row['_source']) {
      case 'treatment':
        final treatment = row;
        if (treatment['next_treatment_date'] == null) return null; // same rule as before
        return {
          'type': 'treatment_followup',
          'id': treatment['id'],
          'title': 'Treatment Follow-up',
          'subtitle': treatment['medication_name'] ?? 'Medication',
          'cow_tag': treatment['cow_tag'],
          'date': treatment['next_treatment_date'],
          'priority': 'Medium',
          'icon': Icons.medical_services,
          'color': const Color(0xFF3B82F6),
          'data': treatment,
        };
      case 'vaccination':
        final vaccination = row;
        return {
          'type': 'vaccination',
          'id': vaccination['id'],
          'title': vaccination['vaccine_name'] ?? 'Vaccination',
          'subtitle': vaccination['disease'] ?? 'Disease',
          'cow_tag': vaccination['cows']?.isNotEmpty == true
              ? '${vaccination['cows'].length} cows'
              : '${vaccination['blocks']?.length ?? 0} blocks',
          'date': vaccination['scheduled_date'],
          'priority': 'Medium',
          'icon': Icons.vaccines,
          'color': const Color(0xFF10B981),
          'data': vaccination,
        };
      default:
        final issue = row;
        if (issue['resolved'] == true) return null; // same rule as before
        return {
          'type': 'issue',
          'id': issue['id'],
          'title': issue['issue_type'] ?? 'Health Issue',
          'subtitle': issue['cow_tag'] ?? 'Unknown cow',
          'cow_tag': issue['cow_tag'],
          'date': issue['created_at'],
          'priority': issue['priority'] ?? 'Medium',
          'icon': Icons.warning,
          'color': _getPriorityColor(issue['priority'] ?? 'Medium'),
          'data': issue,
        };
    }
  }

  List<Map<String, dynamic>> get _allTasks => _tasks;

  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'critical':
        return const Color(0xFF7C2AED);
      case 'high':
        return const Color(0xFFEF4444);
      case 'medium':
        return const Color(0xFFF59E0B);
      case 'low':
        return const Color(0xFF10B981);
      default:
        return context.textSecondary;
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Date not set';
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = date.difference(now).inDays;

      if (difference == 0) {
        return 'Today';
      } else if (difference == 1) {
        return 'Tomorrow';
      } else if (difference > 1 && difference <= 7) {
        return 'In $difference days';
      } else {
        return DateFormat('MMM d, yyyy').format(date);
      }
    } catch (e) {
      return dateString;
    }
  }

  void _showMarkCompleteDialog(Map<String, dynamic> task) {
  String title = task['type'] == 'issue' ? 'Resolve Issue' : 'Mark as Complete';
  String content = task['type'] == 'issue'
      ? 'Are you sure you want to resolve "${task['title']}"?'
      : 'Are you sure you want to mark "${task['title']}" as complete?';

  // Close any existing snackbars
  ScaffoldMessenger.of(context).clearSnackBars();

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              // Close the confirmation dialog
              Navigator.pop(dialogContext);

              // Show loading dialog with its own context
              if (!mounted) return;

              // Create a new BuildContext for the loading dialog
              BuildContext? loadingContext;
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (BuildContext context) {
                  loadingContext = context;
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                },
              );

              try {
                if (task['type'] == 'vaccination') {
                  await _markVaccinationComplete(task['id']);
                } else if (task['type'] == 'treatment_followup') {
                  await _markTreatmentFollowUpComplete(task['data']);
                } else if (task['type'] == 'issue') {
                  await _markIssueResolved(task['id']);
                }

                // Close loading dialog if it exists
                if (loadingContext != null && mounted) {
                  if (Navigator.canPop(loadingContext!)) {
                    Navigator.pop(loadingContext!);
                  }
                }

                if (mounted) {
                  // Show success message
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Task completed successfully'),
                      backgroundColor: Color(0xFF10B981),
                      duration: Duration(seconds: 2),
                    ),
                  );
                }

              } catch (e) {
                // Close loading dialog if it exists
                if (loadingContext != null && mounted) {
                  if (Navigator.canPop(loadingContext!)) {
                    Navigator.pop(loadingContext!);
                  }
                }

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed to complete: ${e.toString()}'),
                      backgroundColor: const Color(0xFFEF4444),
                      duration: const Duration(seconds: 3),
                    ),
                  );
                }
              }
            },
            child: Text(task['type'] == 'issue' ? 'Resolve' : 'Confirm'),
          ),
        ],
      );
    },
  );
}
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
          'All Tasks',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Container(
  color: context.surfaceColor,
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    physics: const BouncingScrollPhysics(),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildFilterChip('All', 'all'),
          const SizedBox(width: 8),
          _buildFilterChip('Treatments', 'treatment_followup'),
          const SizedBox(width: 8),
          _buildFilterChip('Vaccinations', 'vaccination'),
          const SizedBox(width: 8),
          _buildFilterChip('Issues', 'issue'),
        ],
      ),
    ),
  ),
),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF15803D),
              ),
            )
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 48,
                        color: const Color(0xFFEF4444),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: _fetchAllData,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF15803D),
                        ),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchAllData,
                  color: const Color(0xFF15803D),
                  child: _allTasks.isEmpty
                      ? const EmptyStateWidget(
                          icon: Icons.task_alt,
                          title: 'No Tasks',
                          subtitle: 'Health-related tasks and follow-up actions will appear here.',
                        )
                      : NotificationListener<ScrollNotification>(
                          onNotification: _list.onScroll,
                          child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: _allTasks.length + (_list.hasMore || _list.hasError ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index >= _allTasks.length) {
                              return _list.hasError
                                  ? Center(child: TextButton(onPressed: _list.retry, child: const Text('Retry')))
                                  : const Padding(
                                      padding: EdgeInsets.all(16),
                                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                    );
                            }
                            final task = _allTasks[index];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: _buildTaskCard(task),
                            );
                          },
                        )),
                ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _filterType == value;
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isSelected ? Colors.white : context.textSecondary,
        ),
      ),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filterType = selected ? value : 'all';
        });
        _list.setEnabled(switch (_filterType) {
          'treatment_followup' || 'treatments' => {'treatment'},
          'vaccination' || 'vaccinations' => {'vaccination'},
          'issue' || 'issues' => {'issue'},
          _ => null,
        });
      },
      backgroundColor: context.cardColor,
      selectedColor: const Color(0xFF15803D),
      checkmarkColor: Colors.white,
      side: BorderSide(
        color: isSelected ? const Color(0xFF15803D) : context.borderColor,
        width: 1,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
  }

  Widget _buildTaskCard(Map<String, dynamic> task) {
    final priorityColor = task['color'];

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.neutralBgColor, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: priorityColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Icon(task['icon'], size: 20, color: priorityColor),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task['title'],
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatDate(task['date']),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: priorityColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: priorityColor.withOpacity(0.3), width: 1),
                    ),
                    child: Text(
                      task['priority'],
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: priorityColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 14,
                    color: context.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      task['subtitle'],
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => _showMarkCompleteDialog(task),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: priorityColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                    shadowColor: Colors.transparent,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        task['type'] == 'issue' ? 'Resolve Issue' : 'Mark Complete',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
