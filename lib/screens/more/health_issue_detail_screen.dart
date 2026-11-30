import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/health_management_service.dart';
import 'package:calviq/utils/app_theme.dart';

class HealthIssueDetailScreen extends StatefulWidget {
  final String issueId;
  const HealthIssueDetailScreen({super.key, required this.issueId});

  @override
  State<HealthIssueDetailScreen> createState() =>
      _HealthIssueDetailScreenState();
}

class _HealthIssueDetailScreenState extends State<HealthIssueDetailScreen> {
  Map<String, dynamic>? _issue;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchIssueDetail();
  }

  Future<void> _fetchIssueDetail() async {
    setState(() => _isLoading = true);
    try {
      final data =
          await HealthManagementService.fetchIssueDetail(widget.issueId);
      setState(() {
        _issue = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'Not set';
    try {
      return DateFormat('MMM d, yyyy · hh:mm a')
          .format(DateTime.parse(dateStr));
    } catch (_) {
      return dateStr;
    }
  }

  Color _priorityColor(String priority) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Health Issue Details'),
        backgroundColor: context.surfaceColor,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text('Error: $_error'))
              : _issue == null
                  ? const Center(child: Text('No data'))
                  : RefreshIndicator(
                      onRefresh: _fetchIssueDetail,
                      color: const Color(0xFF166634),
                      child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _issue!['issue_name'] ??
                                              _issue!['issue_type'] ??
                                              'Issue',
                                          style: const TextStyle(
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: _priorityColor(
                                                  _issue!['priority'] ??
                                                      'medium')
                                              .withOpacity(0.1),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          _issue!['priority'] ?? 'Medium',
                                          style: TextStyle(
                                              color: _priorityColor(
                                                  _issue!['priority'] ??
                                                      'medium'),
                                              fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _buildInfoRow('Cow Tag', _issue!['cow_tag']),
                                  _buildInfoRow('Reported',
                                      _formatDate(_issue!['created_at'])),
                                  _buildInfoRow(
                                      'Status',
                                      _issue!['resolved'] == true
                                          ? 'Resolved'
                                          : 'Open'),
                                  if (_issue!['resolved'] == true) ...[
                                    _buildInfoRow('Resolved Date',
                                        _formatDate(_issue!['resolved_date'])),
                                    _buildInfoRow('Resolution Notes',
                                        _issue!['resolution'] ?? 'No notes'),
                                  ],
                                  const Divider(height: 32),
                                  const Text('Description',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16)),
                                  const SizedBox(height: 8),
                                  Text(_issue!['description'] ??
                                      'No description'),
                                  if (_issue!['notes'] != null &&
                                      _issue!['notes']
                                          .toString()
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 16),
                                    const Text('Additional Notes',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16)),
                                    const SizedBox(height: 8),
                                    Text(_issue!['notes']),
                                  ],
                                  if (_issue!['treatment_given'] != null &&
                                      _issue!['treatment_given']
                                          .toString()
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 16),
                                    const Text('Treatment Given',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16)),
                                    const SizedBox(height: 8),
                                    Text(_issue!['treatment_given']),
                                  ],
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

  Widget _buildInfoRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 100,
              child: Text('$label:',
                  style: const TextStyle(
                      fontWeight: FontWeight.w500, color: Colors.grey))),
          Expanded(child: Text(value ?? '—')),
        ],
      ),
    );
  }
}
