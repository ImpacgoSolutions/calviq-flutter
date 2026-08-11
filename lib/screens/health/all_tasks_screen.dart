//lib/screens/health/all_tasks_screen.dart
import 'package:dfms/utils/constants.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';import '../../services/auth/api_client.dart';

class AllTasksScreen extends StatefulWidget {
  const AllTasksScreen({super.key});

  @override
  State<AllTasksScreen> createState() => _AllTasksScreenState();
}

class _AllTasksScreenState extends State<AllTasksScreen> {
  
  
  List<Map<String, dynamic>> _treatments = [];
  List<Map<String, dynamic>> _vaccinations = [];
  List<Map<String, dynamic>> _issues = [];
  
  bool _isLoading = true;
  String? _errorMessage;
  String _filterType = 'all'; // all, treatments, vaccinations, issues

  @override
  void initState() {
    super.initState();
    _fetchAllData();
  }

  Future<void> _fetchAllData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await Future.wait([
        _fetchTreatments(),
        _fetchVaccinations(),
        _fetchIssues(),
      ]);
      
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load tasks: $e';
      });
    }
  }

Future<void> _fetchTreatments() async {
  try {
    final response = await ApiClient.get("/treatments");

    if (response['success'] == true) {
      setState(() {
        _treatments =
            List<Map<String, dynamic>>.from(response['data'] ?? []);
      });
    }
  } catch (e) {
    print('Error fetching treatments: $e');
  }
}
Future<void> _fetchIssues() async {
  try {
    final response = await ApiClient.get("/issues");
    if (response != null && response['success'] == true) {
      setState(() {
        _issues = List<Map<String, dynamic>>.from(response['data'] ?? [])
            .where((issue) => issue['resolved'] != true)
            .toList();
      });
    }
  } catch (e) {
    print('Error fetching issues: $e');
  }
}

Future<void> _fetchVaccinations() async {
  try {
    final response = await ApiClient.get("/vaccinations");

    if (response != null && response['success'] == true) {
      setState(() {
        _vaccinations =
            List<Map<String, dynamic>>.from(response['data'] ?? []);
      });
    }
  } catch (e) {
    print('Error fetching vaccinations: $e');
  }
}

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
  List<Map<String, dynamic>> get _allTasks {
    List<Map<String, dynamic>> tasks = [];
    
    // Add follow-up treatments (only those with requires_followup = true)
    for (var treatment in _treatments) {
      if (treatment['requires_followup'] == true && 
          treatment['next_treatment_date'] != null) {
        tasks.add({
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
        });
      }
    }
    
    // Add upcoming vaccinations (only scheduled ones)
    for (var vaccination in _vaccinations) {
      if (vaccination['status']?.toString().toLowerCase() == 'scheduled') {
        tasks.add({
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
        });
      }
    }
    
    // Add open issues
    for (var issue in _issues) {
      tasks.add({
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
      });
    }
    
    // Sort by date (closest first)
    tasks.sort((a, b) {
  final dateA =
      DateTime.tryParse(a['date'] ?? '')?.millisecondsSinceEpoch ?? 0;
  final dateB =
      DateTime.tryParse(b['date'] ?? '')?.millisecondsSinceEpoch ?? 0;

  return dateA.compareTo(dateB);
});
    
    // Apply filter
    if (_filterType != 'all') {
      tasks = tasks.where((task) => task['type'] == _filterType).toList();
    }
    
    return tasks;
  }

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
        return const Color(0xFF6B7280);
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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'All Tasks',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Container(
  color: Colors.white,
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
                        style: const TextStyle(
                          color: Color(0xFF6B7280),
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
                      ? SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: Container(
                            height: MediaQuery.of(context).size.height - 200,
                            padding: const EdgeInsets.all(16),
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.task_alt,
                                    size: 64,
                                    color: const Color(0xFF9CA3AF),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No ${_filterType == 'all' ? '' : _filterType.replaceAll('_', ' ')} tasks found',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1E293B),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'All completed tasks are removed from the list',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: AppColors.textSecondary,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _allTasks.length,
                          itemBuilder: (context, index) {
                            final task = _allTasks[index];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: _buildTaskCard(task),
                            );
                          },
                        ),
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
          color: isSelected ? Colors.white : const Color(0xFF64748B),
        ),
      ),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filterType = selected ? value : 'all';
        });
      },
      backgroundColor: Colors.white,
      selectedColor: const Color(0xFF15803D),
      checkmarkColor: Colors.white,
      side: BorderSide(
        color: isSelected ? const Color(0xFF15803D) : const Color(0xFFE2E8F0),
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
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFF3F4F6), width: 1),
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
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatDate(task['date']),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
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
                    color: const Color(0xFF64748B),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      task['subtitle'],
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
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

