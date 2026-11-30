// lib/screens/health/vaccination_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/health_management_service.dart';
import 'package:calviq/utils/app_theme.dart';

class VaccinationDetailScreen extends StatefulWidget {
  final String vaccinationId;
  const VaccinationDetailScreen({super.key, required this.vaccinationId});

  @override
  State<VaccinationDetailScreen> createState() =>
      _VaccinationDetailScreenState();
}

class _VaccinationDetailScreenState extends State<VaccinationDetailScreen> {
  Map<String, dynamic>? _data;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchDetail();
  }

  Future<void> _fetchDetail() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await HealthManagementService.fetchVaccinationById(
          widget.vaccinationId);
      setState(() {
        _data = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Not set';
    try {
      return DateFormat('MMM d, yyyy').format(DateTime.parse(dateString));
    } catch (_) {
      return dateString;
    }
  }

  /// Builds a human-readable target summary (blocks/cows)
  String _getTargetSummary() {
    List<String> blocks = [];
    List<String> cows = [];
    if (_data?['blocks'] is List) blocks = List<String>.from(_data!['blocks']);
    if (_data?['cows'] is List) cows = List<String>.from(_data!['cows']);

    if (blocks.isNotEmpty && cows.isNotEmpty) {
      return '${blocks.join(', ')} • ${cows.length} animal(s)';
    } else if (blocks.isNotEmpty) {
      return blocks.join(', ');
    } else if (cows.isNotEmpty) {
      return '${cows.length} animal(s)';
    } else {
      return 'All animals';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Vaccination Details'),
        backgroundColor: context.surfaceColor,
        foregroundColor: context.textPrimary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF15803D)))
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline,
                          size: 48, color: Color(0xFFEF4444)),
                      const SizedBox(height: 16),
                      Text(_error!,
                          style: TextStyle(color: context.textSecondary)),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: _fetchDetail,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF15803D)),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchDetail,
                  color: const Color(0xFF166634),
                  child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Main card
                      Container(
                        decoration: BoxDecoration(
                          color: context.cardColor,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header with icon and title
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: context.successBgColor,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(16),
                                  topRight: Radius.circular(16),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: context.cardColor,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Center(
                                      child: Icon(
                                        Icons.vaccines,
                                        size: 24,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _data?['vaccine_name'] ??
                                              'Unknown Vaccine',
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                            color: context.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _data?['disease'] ??
                                              'No disease specified',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: context.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Date and target info
                            Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.calendar_today,
                                          size: 16, color: context.textSecondary),
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatDate(_data?['scheduled_date']),
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: context.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Icon(Icons.location_on,
                                          size: 16, color: context.textSecondary),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _getTargetSummary(),
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: context.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_data?['administered_date'] != null) ...[
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        const Icon(Icons.check_circle,
                                            size: 16, color: Color(0xFF10B981)),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Administered on ${_formatDate(_data?['administered_date'])}',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: Color(0xFF10B981),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Divider(height: 1, color: context.borderColor),
                            // Additional Information section
                            Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Additional Information',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _buildInfoRow(
                                      'Status', _data?['status'] ?? '—'),
                                  _buildInfoRow(
                                      'Dosage', _data?['dosage'] ?? '—'),
                                  _buildInfoRow(
                                      'Route', _data?['route'] ?? '—'),
                                  _buildInfoRow('Recorded By',
                                      _data?['recorded_by'] ?? 'Not specified'),
                                  _buildInfoRow('Location',
                                      _data?['location'] ?? 'Not specified'),
                                  _buildInfoRow(
                                      'Notes', _data?['notes'] ?? 'No notes'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ),
                ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: context.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                color: context.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
