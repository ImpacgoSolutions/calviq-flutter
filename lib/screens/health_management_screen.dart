// lib/screens/health/health_management_screen.dart
import 'package:calviq/screens/health/all_activities_screen.dart';
import 'package:calviq/screens/health/all_tasks_screen.dart';
import 'package:calviq/screens/health/health_issues_screen.dart';
import 'package:calviq/screens/health/treatment_history_screen.dart';
import 'package:calviq/screens/more/health_issue_detail_screen.dart';
import 'package:calviq/screens/more/vaccination_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../models/health_models.dart';
import '../services/health_management_service.dart';
import '../services/treatment_api_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
//import 'vaccination_detail_screen.dart'; // <-- ADDED import for the new detail screen

class HealthManagementScreen extends StatefulWidget {
  const HealthManagementScreen({super.key});

  @override
  State<HealthManagementScreen> createState() => _HealthManagementScreenState();
}

class _HealthManagementScreenState extends State<HealthManagementScreen> {
  List<Map<String, dynamic>> _treatments = [];
  List<Map<String, dynamic>> _vaccinations = [];
  List<Map<String, dynamic>> _issues = [];
  List<Map<String, dynamic>> _withdrawalActive = [];

  bool _isLoading = true;
  String? _errorMessage;

  // Responsive helpers
  double get _horizontalPadding {
    final width = MediaQuery.of(context).size.width;
    return width > 800 ? 32.0 : 16.0;
  }

  double _responsiveFontSize(double baseSize) {
    final width = MediaQuery.of(context).size.width;
    if (width > 800) return baseSize * 1.1;
    return baseSize;
  }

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
        _fetchHubData(),
        _fetchWithdrawalActive(),
      ]);

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load health data: $e';
      });
    }
  }

  Future<void> _fetchWithdrawalActive() async {
    try {
      final data = await TreatmentApiService.getWithdrawalActive();
      if (mounted) setState(() => _withdrawalActive = data);
    } catch (_) {}
  }

  // Only the rows the hub shows + exact counts (see fetchHubSnapshot).
  int _treatmentTotal = 0;
  int _activeIssueCount = 0;

  Future<void> _fetchHubData() async {
    final s = await HealthManagementService.fetchHubSnapshot();
    if (!mounted) return;
    setState(() {
      _treatments = s.treatments;
      _vaccinations = s.vaccinations;
      _issues = s.activeIssues;
      _treatmentTotal = s.treatmentTotal;
      _activeIssueCount = s.activeIssueCount;
    });
  }



  Future<void> _markVaccinationComplete(String id) async {
    await HealthManagementService.markVaccinationComplete(id);
    await _fetchAllData();
  }

  Future<void> _markTreatmentFollowUpComplete(
      Map<String, dynamic> treatment) async {
    await HealthManagementService.markTreatmentFollowUpComplete(
        treatment['id']);
    await _fetchAllData();
  }

  Future<void> _markIssueResolved(String id) async {
    await HealthManagementService.resolveIssue(id);
    await _fetchAllData();
  }

  DateTime? _safeParseDate(String? dateStr) {
    if (dateStr == null) return null;
    try {
      return DateTime.parse(dateStr);
    } catch (_) {
      return null;
    }
  }

  bool _toBool(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is int) return value != 0;
    if (value is String) return value.toLowerCase() == 'true';
    return false;
  }

  List<Map<String, dynamic>> get _upcomingTasks {
    List<Map<String, dynamic>> tasks = [];

    // Treatments
    for (var treatment in _treatments) {
      if (_toBool(treatment['requires_followup']) &&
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

    // Vaccinations
    for (var vaccination in _vaccinations) {
      final status =
          vaccination['status']?.toString().toLowerCase().trim() ?? '';
      if (status == 'scheduled') {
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

    // Issues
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

    // Filter invalid dates and sort
    tasks.removeWhere((task) => _safeParseDate(task['date']) == null);
    tasks.sort((a, b) =>
        _safeParseDate(a['date'])!.compareTo(_safeParseDate(b['date'])!));
    return tasks.take(2).toList();
  }

  List<Map<String, dynamic>> get _recentActivity {
    List<Map<String, dynamic>> activities = [];

    // Administered vaccinations
    for (var vaccination in _vaccinations) {
      final status = vaccination['status']?.toString().toLowerCase() ?? '';
      if (status == 'administered') {
        final date =
            vaccination['administered_date'] ?? vaccination['scheduled_date'];
        if (date != null) {
          activities.add({
            'type': 'vaccination_completed',
            'title': vaccination['vaccine_name'] ?? 'Vaccination',
            'subtitle': vaccination['disease'] ?? 'Disease',
            'details': vaccination['cows']?.isNotEmpty == true
                ? '${vaccination['cows'].length} cows vaccinated'
                : '${vaccination['blocks']?.length ?? 0} blocks',
            'date': date,
            'status': 'Completed',
            'icon': Icons.vaccines,
            'iconColor': const Color(0xFF16A34A),
            'data': vaccination,
          });
        }
      }
    }

    // Treatments
    for (var treatment in _treatments) {
      final date = treatment['treatment_date'];
      if (date != null) {
        activities.add({
          'type': 'treatment',
          'title': treatment['treatment_type'] ?? 'Treatment',
          'subtitle': treatment['medication_name'] ?? 'Medication',
          'details': 'Cow: ${treatment['cow_tag']}',
          'date': date,
          'status': _toBool(treatment['requires_followup'])
              ? 'Follow-up Required'
              : 'Completed',
          'icon': Icons.medical_services,
          'iconColor': _toBool(treatment['requires_followup'])
              ? const Color(0xFFD97706)
              : const Color(0xFF16A34A),
          'data': treatment,
        });
      }
    }

    activities.removeWhere((a) => _safeParseDate(a['date']) == null);
    activities.sort((a, b) =>
        _safeParseDate(b['date'])!.compareTo(_safeParseDate(a['date'])!));
    return activities.take(5).toList();
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Date not set';
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = date.difference(now).inDays;
      if (difference == 0) return 'Today';
      if (difference == 1) return 'Tomorrow';
      if (difference > 1 && difference <= 7) return 'In $difference days';
      return DateFormat('MMM d, yyyy').format(date);
    } catch (e) {
      return dateString;
    }
  }

  String _formatDateTime(String? dateString) {
    if (dateString == null) return 'Date not set';
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date).inDays;
      if (difference == 0) return 'Today';
      if (difference == 1) return 'Yesterday';
      if (difference < 7) return '$difference days ago';
      return DateFormat('MMM d, yyyy').format(date);
    } catch (e) {
      return dateString;
    }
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

  void _showMarkCompleteDialog(Map<String, dynamic> task) {
    String title =
        task['type'] == 'issue' ? 'Resolve Issue' : 'tasks_mark_complete'.tr();
    String content = task['type'] == 'issue'
        ? 'tasks_mark_complete_body'.tr(args: [task['title']])
        : 'tasks_mark_complete_body'.tr(args: [task['title']]);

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
              child: Text('common_cancel'.tr()),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                if (!mounted) return;

                BuildContext? loadingContext;
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (BuildContext context) {
                    loadingContext = context;
                    return const Center(child: CircularProgressIndicator());
                  },
                );

                try {
                  bool success = false;
                  if (task['type'] == 'vaccination') {
                    await _markVaccinationComplete(task['id']);
                    success = true;
                  } else if (task['type'] == 'treatment_followup') {
                    await _markTreatmentFollowUpComplete(task['data']);
                    success = true;
                  } else if (task['type'] == 'issue') {
                    await _markIssueResolved(task['id']);
                    success = true;
                  }

                  if (loadingContext != null &&
                      mounted &&
                      Navigator.canPop(loadingContext!)) {
                    Navigator.pop(loadingContext!);
                  }

                  if (success && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(task['type'] == 'issue'
                            ? 'health_saved_success'.tr()
                            : 'common_done'.tr()),
                        backgroundColor: const Color(0xFF10B981),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                    await _fetchAllData();
                  }
                } catch (e) {
                  if (loadingContext != null &&
                      mounted &&
                      Navigator.canPop(loadingContext!)) {
                    Navigator.pop(loadingContext!);
                  }
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${'health_save_failed'.tr()}: ${e.toString()}'),
                        backgroundColor: const Color(0xFFEF4444),
                        duration: const Duration(seconds: 3),
                      ),
                    );
                  }
                }
              },
              child: Text(task['type'] == 'issue' ? 'common_confirm'.tr() : 'common_confirm'.tr()),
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
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              children: [
                // Header (responsive)
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.fromLTRB(
                      _horizontalPadding, 20, _horizontalPadding, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: context.isDark
                                  ? const Color(0xFF15803D).withValues(alpha: 0.18)
                                  : context.successBgColor,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.medical_services,
                                color: Color(0xFF15803D),
                                size: 24,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'health_title'.tr(),
                                  style: TextStyle(
                                    fontSize: _responsiveFontSize(22),
                                    fontWeight: FontWeight.w700,
                                    color: context.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'health_compliance_subtitle'.tr(),
                                  style: TextStyle(
                                    fontSize: _responsiveFontSize(14),
                                    color: context.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 1),

                // Content
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                              color: Color(0xFF15803D)))
                      : _errorMessage != null
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.error_outline,
                                      size: 48, color: const Color(0xFFEF4444)),
                                  const SizedBox(height: 16),
                                  Text(
                                    _errorMessage!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: context.textSecondary),
                                  ),
                                  const SizedBox(height: 24),
                                  ElevatedButton(
                                    onPressed: _fetchAllData,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF15803D),
                                    ),
                                    child: Text('common_retry'.tr()),
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _fetchAllData,
                              color: const Color(0xFF15803D),
                              child: SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: EdgeInsets.all(_horizontalPadding),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (_withdrawalActive.isNotEmpty) ...[
                                      _buildWithdrawalBanner(context),
                                      const SizedBox(height: 16),
                                    ],
                                    _buildQuickActions(context),
                                    const SizedBox(height: 24),
                                    _buildUpcomingTasks(context),
                                    const SizedBox(height: 24),
                                    _buildRecentActivity(context),
                                    const SizedBox(height: 16),
                                  ],
                                ),
                              ),
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'dashboard_quick_access'.tr().toUpperCase(),
          style: TextStyle(
            fontSize: _responsiveFontSize(11),
            fontWeight: FontWeight.w700,
            color: context.textSecondary,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),
        // Row 1 — Issue + Treatment
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                'cow_profile_report_issue'.tr(),
                'health_diagnosis_hint'.tr(),
                context.errorBgColor,
                const Color(0xFFDC2626),
                Icons.warning,
                onTap: () async {
                  await context.push('/health/report-issue');
                  if (mounted) _fetchAllData();
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildActionCard(
                'health_add_treatment'.tr(),
                'health_treatment_details'.tr(),
                context.infoBgColor,
                const Color(0xFF2563EB),
                Icons.add_circle,
                onTap: () async {
                  await context.push('/health/add-treatment');
                  if (mounted) _fetchAllData();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Row 2 — Vaccination + Vet Visits
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                'dashboard_treatment'.tr(),
                'health_compliance_subtitle'.tr(),
                context.successBgColor,
                const Color(0xFF15803D),
                Icons.medical_services,
                onTap: () => context.push('/health/vaccination'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildActionCard(
                'health_vet_by'.tr(),
                'health_admin_details'.tr(),
                context.purpleBgColor,
                const Color(0xFF7C3AED),
                Icons.local_hospital,
                onTap: () async {
                  await context.push('/health/vet-visits');
                  if (mounted) _fetchAllData();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Row 3 — Issues list + Treatment History (Phase 2)
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                'health_no_results'.tr(args: [_activeIssueCount.toString()]),
                '$_activeIssueCount issue${_activeIssueCount == 1 ? '' : 's'} recorded',
                context.amberBgColor,
                const Color(0xFFEA580C),
                Icons.health_and_safety,
                onTap: () async {
                  await Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(builder: (_) => const HealthIssuesScreen()),
                  );
                  if (mounted) _fetchAllData();
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildActionCard(
                'dashboard_treatment'.tr(),
                '$_treatmentTotal record${_treatmentTotal == 1 ? '' : 's'} total',
                context.skyBgColor,
                const Color(0xFF0284C7),
                Icons.medication,
                onTap: () async {
                  await Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(builder: (_) => const TreatmentHistoryScreen()),
                  );
                  if (mounted) _fetchAllData();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Row 4 — Reports + Withdrawal
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                'reports_pdf'.tr(),
                'health_compliance'.tr(),
                context.purpleBgColor,
                const Color(0xFF8B5CF6),
                Icons.assignment,
                onTap: () => context.push('/health/reports'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildActionCard(
                'dashboard_withdrawals'.tr(),
                '${_withdrawalActive.length} active ${_withdrawalActive.length == 1 ? 'cow' : 'cows'}',
                _withdrawalActive.isEmpty ? context.neutralBgColor : context.errorBgColor,
                _withdrawalActive.isEmpty ? const Color(0xFF64748B) : const Color(0xFFDC2626),
                Icons.timer_off,
                onTap: () => _showWithdrawalDetails(context),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWithdrawalBanner(BuildContext context) {
    return GestureDetector(
      onTap: () => _showWithdrawalDetails(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.isDark
              ? const Color(0xFFDC2626).withValues(alpha: 0.14)
              : context.errorBgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: context.isDark
                  ? const Color(0xFFDC2626).withValues(alpha: 0.3)
                  : context.errorBorderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                  color: const Color(0xFFDC2626).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.timer_off, color: Color(0xFFDC2626), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '⚠️ ${_withdrawalActive.length} Cow${_withdrawalActive.length > 1 ? 's' : ''} in Milk Withdrawal',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF991B1B)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _withdrawalActive.map((w) => w['cow_tag']?.toString() ?? '').take(3).join(', ') +
                        (_withdrawalActive.length > 3 ? ' +${_withdrawalActive.length - 3} more' : ''),
                    style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626)),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFFDC2626)),
          ],
        ),
      ),
    );
  }

  void _showWithdrawalDetails(BuildContext context) {
    if (_withdrawalActive.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('health_withdrawal_note'.tr(args: ['0'])), backgroundColor: const Color(0xFF10B981)));
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: context.cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (_, scrollCtrl) => Column(
          children: [
            Container(
              width: 40, height: 5,
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(color: context.borderColor, borderRadius: BorderRadius.circular(3)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                        color: context.isDark
                            ? const Color(0xFFDC2626).withValues(alpha: 0.14)
                            : context.errorBgColor,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.timer_off, color: Color(0xFFDC2626), size: 18),
                  ),
                  const SizedBox(width: 12),
                  Text('${'dashboard_withdrawals'.tr()} — ${_withdrawalActive.length} ${'dashboard_active'.tr()}',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary)),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(16),
                itemCount: _withdrawalActive.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final w = _withdrawalActive[i];
                  final endsAt = w['withdrawal_ends_at']?.toString();
                  final endDate = endsAt != null ? DateTime.tryParse(endsAt) : null;
                  final daysLeft = endDate != null ? endDate.difference(DateTime.now()).inDays + 1 : 0;
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.isDark
                          ? const Color(0xFFDC2626).withValues(alpha: 0.12)
                          : context.errorBgColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: context.isDark
                              ? const Color(0xFFDC2626).withValues(alpha: 0.28)
                              : context.errorBorderColor),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.pets, color: Color(0xFFDC2626), size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(w['cow_tag']?.toString() ?? '-',
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF991B1B))),
                              Text('${w['medication_name'] ?? 'Medicine'} · ${w['withdrawal_days'] ?? 0} ${'health_withdrawal_days'.tr()}',
                                  style: TextStyle(fontSize: 12, color: context.textSecondary)),
                              if (w['vet_name'] != null)
                                Text('${'health_vet_by'.tr()}: ${w['vet_name']}', style: TextStyle(fontSize: 12, color: context.textSecondary)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('$daysLeft day${daysLeft == 1 ? '' : 's'} left',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFDC2626))),
                            Text(
                              endDate != null ? 'Until ${endDate.day.toString().padLeft(2, '0')}/${endDate.month.toString().padLeft(2, '0')}/${endDate.year}' : '-',
                              style: TextStyle(fontSize: 11, color: context.textSecondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(String title, String subtitle, Color bgColor,
      Color iconColor, IconData icon,
      {required VoidCallback onTap}) {
    final cardBg = context.isDark ? iconColor.withValues(alpha: 0.13) : bgColor;
    final cardBorder = context.isDark
        ? iconColor.withValues(alpha: 0.28)
        : bgColor.withValues(alpha: 0.5);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cardBorder, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Center(child: Icon(icon, size: 20, color: iconColor)),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: _responsiveFontSize(14),
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: _responsiveFontSize(12),
                  color: context.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUpcomingTasks(BuildContext context) {
    final tasks = _upcomingTasks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'tasks_title'.tr().toUpperCase(),
              style: TextStyle(
                fontSize: _responsiveFontSize(11),
                fontWeight: FontWeight.w700,
                color: context.textSecondary,
                letterSpacing: 0.5,
              ),
            ),
            if (tasks.isNotEmpty)
              GestureDetector(
                onTap: () {
                  Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(
                        builder: (context) => const AllTasksScreen()),
                  ).then((_) => _fetchAllData());
                },
                child: Text(
                  'common_view_all'.tr(),
                  style: TextStyle(
                    fontSize: _responsiveFontSize(12),
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF3B82F6),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (tasks.isEmpty)
          SizedBox(
            height: 180,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.task_alt_rounded,
                      size: 32,
                      color: Color(0xFF10B981),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'tasks_no_tasks'.tr(),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'dashboard_all_caught_up'.tr(),
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Column(
            children: tasks
                .map((task) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildTaskItem(
                        context: context,
                        task: task,
                        title: task['title'],
                        time: _formatDate(task['date']),
                        location: task['subtitle'],
                        priority: task['priority'],
                        priorityColor: task['color'],
                        icon: task['icon'],
                        showAction: true,
                      ),
                    ))
                .toList(),
          ),
      ],
    );
  }

  Widget _buildTaskItem({
    required BuildContext context,
    required Map<String, dynamic> task,
    required String title,
    required String time,
    required String location,
    required String priority,
    required Color priorityColor,
    required IconData icon,
    required bool showAction,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () {
          if (task['type'] == 'issue') {
            // Navigate to the real detail screen with backend data
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (context) =>
                    HealthIssueDetailScreen(issueId: task['id']),
              ),
            );
          } else {
            // Keep original navigation for other task types (no changes)
            context.push(
              '/health/task-detail',
              extra: Task(
                title: title,
                time: time,
                location: location,
                priority: priority,
                priorityColor: priorityColor,
                icon: icon,
                description: getTaskDescription(title),
              ),
            );
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.borderColor, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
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
                        color: priorityColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                          child: Icon(icon, size: 20, color: priorityColor)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(15),
                                  fontWeight: FontWeight.w700,
                                  color: context.textPrimary)),
                          const SizedBox(height: 2),
                          Text(time,
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(12),
                                  color: context.textSecondary)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: priorityColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: priorityColor.withValues(alpha: 0.3), width: 1),
                      ),
                      child: Text(priority,
                          style: TextStyle(
                              fontSize: _responsiveFontSize(11),
                              fontWeight: FontWeight.w700,
                              color: priorityColor)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.location_on,
                        size: 14, color: context.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text(location,
                            style: TextStyle(
                                fontSize: _responsiveFontSize(13),
                                color: context.textSecondary))),
                  ],
                ),
                if (showAction) ...[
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
                            borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                        shadowColor: Colors.transparent,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check, size: 16),
                          const SizedBox(width: 8),
                          Text(
                              task['type'] == 'issue'
                                  ? 'common_confirm'.tr()
                                  : 'tasks_mark_complete'.tr(),
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(14),
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ================== MODIFIED: Recent Activity section ==================
  Widget _buildRecentActivity(BuildContext context) {
    final activities = _recentActivity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'common_record'.tr().toUpperCase(),
              style: TextStyle(
                fontSize: _responsiveFontSize(11),
                fontWeight: FontWeight.w700,
                color: context.textSecondary,
                letterSpacing: 0.5,
              ),
            ),
            if (activities.isNotEmpty)
              GestureDetector(
                onTap: () {
                  Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(
                        builder: (context) => const AllActivitiesScreen()),
                  ).then((_) => _fetchAllData());
                },
                child: Text(
                  'common_view_all'.tr(),
                  style: TextStyle(
                    fontSize: _responsiveFontSize(12),
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF3B82F6),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (activities.isEmpty)
          SizedBox(
            height: 180,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.history_rounded,
                      size: 32,
                      color: Color(0xFF3B82F6),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'dashboard_no_notifications'.tr(),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'dashboard_all_caught_up'.tr(),
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.borderColor, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: activities.map((activityMap) {
                // Create Activity object for display (keeps existing UI)
                final activity = Activity(
                  title: activityMap['title'],
                  details: activityMap['details'],
                  time: _formatDateTime(activityMap['date']),
                  status: activityMap['status'],
                  statusColor: activityMap['iconColor'],
                  icon: activityMap['icon'],
                  iconColor: activityMap['iconColor'],
                );
                // Pass both the activity and the original map
                return _buildActivityRow(context, activity, activityMap);
              }).toList(),
            ),
          ),
      ],
    );
  }

  // ================== MODIFIED: Activity row with conditional navigation ==================
  Widget _buildActivityRow(BuildContext context, Activity activity,
      Map<String, dynamic> originalMap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          // NEW: If this is a vaccination activity, fetch real backend data
          if (originalMap['type'] == 'vaccination_completed') {
            final vaccinationId = originalMap['data']['id'];
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (context) =>
                    VaccinationDetailScreen(vaccinationId: vaccinationId),
              ),
            );
          } else {
            // Keep the original behaviour for other activity types (treatments, etc.)
            context.push('/health/activity-detail', extra: activity);
          }
        },
        child: Container(
          decoration: BoxDecoration(
            border: Border(
                bottom: BorderSide(color: context.borderColor, width: 1)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: activity.iconColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                      child: Icon(activity.icon,
                          size: 20, color: activity.iconColor)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(activity.title,
                          style: TextStyle(
                              fontSize: _responsiveFontSize(14),
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary)),
                      const SizedBox(height: 2),
                      Text(activity.details,
                          style: TextStyle(
                              fontSize: _responsiveFontSize(12),
                              color: context.textSecondary)),
                      const SizedBox(height: 4),
                      Text(activity.time,
                          style: TextStyle(
                              fontSize: _responsiveFontSize(11),
                              color: context.textSecondary)),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: activity.statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: activity.statusColor.withValues(alpha: 0.3), width: 1),
                  ),
                  child: Text(activity.status,
                      style: TextStyle(
                          fontSize: _responsiveFontSize(11),
                          fontWeight: FontWeight.w700,
                          color: activity.statusColor)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String getTaskDescription(String title) {
    switch (title) {
      case 'Deworming Treatment':
        return 'Administer deworming medication to all calves in Block A. Use Ivermectin 1% solution at 1ml per 10kg body weight. Monitor for any adverse reactions.';
      case 'Pregnancy Check':
        return 'Perform ultrasound pregnancy check on 4 selected cows. Record results in health records. Schedule follow-up if needed.';
      case 'Hoof Trimming':
        return 'Trim hooves of all adult cows in Block B. Use proper hoof trimming equipment and disinfect between animals.';
      default:
        return 'Task details not available.';
    }
  }
}
