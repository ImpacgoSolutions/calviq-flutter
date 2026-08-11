// lib/screens/health/vaccination_schedule_screen.dart
import 'package:dfms/screens/health/add_vaccination_screen.dart';
import 'package:dfms/screens/more/vaccination_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/constants.dart';
import '../../services/auth/api_client.dart';

class VaccinationScheduleScreen extends StatefulWidget {
  const VaccinationScheduleScreen({super.key});

  @override
  State<VaccinationScheduleScreen> createState() =>
      _VaccinationScheduleScreenState();
}

class _VaccinationScheduleScreenState extends State<VaccinationScheduleScreen> {
  List<Map<String, dynamic>> _vaccinations = [];
  bool _isLoading = true;
  String? _errorMessage;
  int _selectedFilterIndex = 0; // 0: Upcoming, 1: Completed, 2: All

  @override
  void initState() {
    super.initState();
    _fetchVaccinations();
  }

  Future<void> _fetchVaccinations() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      print("🚀 FETCHING VACCINATIONS...");
      // ApiClient.get() should return the 'data' array directly
      final data = await ApiClient.get("/vaccinations");
      print("📥 RESPONSE DATA: $data");

      if (data is List) {
        setState(() {
          _vaccinations = List<Map<String, dynamic>>.from(data);
          _isLoading = false;
        });
        print("✅ TOTAL VACCINATIONS: ${_vaccinations.length}");
      } else {
        throw Exception("Unexpected response format: $data");
      }
    } catch (e) {
      print("❌ ERROR: $e");
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  List<Map<String, dynamic>> get _filteredVaccinations {
    if (_selectedFilterIndex == 0) {
      // Upcoming (Hold): not administered/cancelled, and scheduled date >= today (optional)
      return _vaccinations.where((v) {
        final status = v['status']?.toString().toLowerCase() ?? '';
        return status != 'administered' && status != 'cancelled';
      }).toList();
    } else if (_selectedFilterIndex == 1) {
      // Completed
      return _vaccinations.where((v) {
        final status = v['status']?.toString().toLowerCase() ?? '';
        return status == 'administered';
      }).toList();
    } else {
      // All
      return _vaccinations;
    }
  }

  Future<void> _markAsDone(String id) async {
    try {
      await ApiClient.patch(
        "/vaccinations/$id/status",
        {
          'status': 'Administered',
          'administeredDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        },
      );
      await _fetchVaccinations();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vaccination marked as completed'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update: $e'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Date not set';
    try {
      final date = DateTime.parse(dateString);
      return DateFormat('MMM d, yyyy').format(date);
    } catch (e) {
      return dateString;
    }
  }

  /// Builds a human-readable location string from the vaccination record.
  /// Uses the `blocks` and `cows` arrays. If both are empty, tries to derive
  /// from `cow_id` or `block_id` (for backward compatibility).
  String _getLocationText(Map<String, dynamic> v) {
    List<String> blocks = [];
    List<String> cows = [];

    // Prefer the arrays if they exist
    if (v['blocks'] is List) blocks = List<String>.from(v['blocks']);
    if (v['cows'] is List) cows = List<String>.from(v['cows']);

    // Fallback: if arrays are empty but cow_id or block_id exist, use them
    if (blocks.isEmpty && cows.isEmpty) {
      if (v['cow_id'] != null && v['cow_tag'] != null) {
        cows = [v['cow_tag'].toString()];
      } else if (v['block_id'] != null && v['block_name'] != null) {
        blocks = [v['block_name'].toString()];
      } else if (v['cows'] == null && v['blocks'] == null) {
        // No target info – assume "All animals"
        return 'All animals';
      }
    }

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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Vaccination Schedule',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Color(0xFF1E293B)),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddVaccinationScreen(),
                ),
              ).then((_) => _fetchVaccinations());
            },
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(
                    color: Color(0xFF15803D),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Loading vaccinations...',
                    style: TextStyle(
                      fontSize: 14,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            )
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 48,
                        color: Color(0xFFEF4444),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _errorMessage!,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: _fetchVaccinations,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF15803D),
                        ),
                        child: const Text('Try Again'),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Filter Section
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildFilterChip(
                                  'Upcoming', _selectedFilterIndex == 0),
                            ),
                            Expanded(
                              child: _buildFilterChip(
                                  'Completed', _selectedFilterIndex == 1),
                            ),
                            Expanded(
                              child: _buildFilterChip(
                                  'All', _selectedFilterIndex == 2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Upcoming Vaccinations Section (Hold)
                      if (_selectedFilterIndex == 0) ...[
                        const Text(
                          'UPCOMING VACCINATIONS',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF6B7280),
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_filteredVaccinations.isEmpty)
                          _buildEmptyState('No upcoming vaccinations')
                        else
                          ..._filteredVaccinations
                              .map((v) => _buildVaccinationCard(
                                    v['vaccine_name'] ?? 'Unknown Vaccine',
                                    _getLocationText(v),
                                    'Due: ${_formatDate(v['scheduled_date'])}',
                                    const Color(0xFFF59E0B),
                                    Icons.vaccines,
                                    id: v['id'],
                                    isCompleted: false,
                                  )),
                      ],

                      // Completed Vaccinations Section
                      if (_selectedFilterIndex == 1) ...[
                        const Text(
                          'RECENTLY COMPLETED',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF6B7280),
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_filteredVaccinations.isEmpty)
                          _buildEmptyState('No completed vaccinations')
                        else
                          ..._filteredVaccinations
                              .map((v) => _buildVaccinationCard(
                                    v['vaccine_name'] ?? 'Unknown Vaccine',
                                    _getLocationText(v),
                                    'Completed: ${_formatDate(v['administered_date'] ?? v['scheduled_date'])}',
                                    const Color(0xFF10B981),
                                    Icons.medical_services,
                                    id: v['id'],
                                    isCompleted: true,
                                  )),
                      ],

                      // All Vaccinations Section
                      if (_selectedFilterIndex == 2) ...[
                        const Text(
                          'ALL VACCINATIONS',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF6B7280),
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_filteredVaccinations.isEmpty)
                          _buildEmptyState('No vaccinations found')
                        else
                          ..._filteredVaccinations.map((v) {
                            final isCompleted =
                                v['status']?.toString().toLowerCase() ==
                                    'administered';
                            return _buildVaccinationCard(
                              v['vaccine_name'] ?? 'Unknown Vaccine',
                              _getLocationText(v),
                              isCompleted
                                  ? 'Completed: ${_formatDate(v['administered_date'] ?? v['scheduled_date'])}'
                                  : 'Due: ${_formatDate(v['scheduled_date'])}',
                              isCompleted
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFF59E0B),
                              isCompleted
                                  ? Icons.medical_services
                                  : Icons.vaccines,
                              id: v['id'],
                              isCompleted: isCompleted,
                            );
                          }),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() {
            if (label == 'Upcoming')
              _selectedFilterIndex = 0;
            else if (label == 'Completed')
              _selectedFilterIndex = 1;
            else
              _selectedFilterIndex = 2;
          });
        }
      },
      selectedColor: const Color(0xFF15803D),
      backgroundColor: const Color(0xFFF0FDF4),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : const Color(0xFF15803D),
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFF15803D)),
      ),
    );
  }

  Widget _buildVaccinationCard(
    String title,
    String location,
    String date,
    Color color,
    IconData icon, {
    required String id,
    required bool isCompleted,
  }) {
    return GestureDetector(
      onTap: () => _viewVaccinationDetails(id), // tap on card opens details
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFF3F4F6)),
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
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 24, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      location,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      date,
                      style: TextStyle(
                        fontSize: 12,
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              // Wrap the button in a GestureDetector that stops propagation
              GestureDetector(
                onTap: isCompleted ? null : () => _markAsDone(id),
                child: isCompleted
                    ? const Icon(Icons.check_circle,
                        color: Color(0xFF10B981), size: 24)
                    : ElevatedButton(
                        onPressed: () => _markAsDone(id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Mark Done',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _viewVaccinationDetails(String id) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VaccinationDetailScreen(vaccinationId: id),
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF3F4F6)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.vaccines_outlined,
            size: 48,
            color: Color(0xFF9CA3AF),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddVaccinationScreen(),
                ),
              ).then((_) => _fetchVaccinations());
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF15803D),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child: const Text('Add Vaccination'),
          ),
        ],
      ),
    );
  }
}
