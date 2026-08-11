//lib/screens/health/all_activities_screen.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dfms/utils/constants.dart';
import '../../services/auth/api_client.dart';


class AllActivitiesScreen extends StatefulWidget {

  const AllActivitiesScreen({super.key});


  @override

  State<AllActivitiesScreen> createState() => _AllActivitiesScreenState();

}


class _AllActivitiesScreenState extends State<AllActivitiesScreen> {

  

  List<Map<String, dynamic>> _treatments = [];

  List<Map<String, dynamic>> _vaccinations = [];

  

  bool _isLoading = true;

  String? _errorMessage;

  String _filterType = 'all'; // all, treatments, vaccinations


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

      ]);

      

      setState(() {

        _isLoading = false;

      });

    } catch (e) {

      setState(() {

        _isLoading = false;

        _errorMessage = 'Failed to load activities: $e';

      });

    }

  }


  Future<void> _fetchTreatments() async {
    try {
      final response = await ApiClient.get("/treatments");
      if (response['success'] == true) {
        setState(() {
          _treatments = List<Map<String, dynamic>>.from(response['data'] ?? []);
        });
      }
    } catch (_) {}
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

  List<Map<String, dynamic>> get _allActivities {

    List<Map<String, dynamic>> activities = [];

    

    // Add administered vaccinations

    for (var vaccination in _vaccinations) {

      if (vaccination['status']?.toString().toLowerCase() == 'administered') {

        activities.add({

          'type': 'vaccination_completed',

          'title': vaccination['vaccine_name'] ?? 'Vaccination',

          'subtitle': vaccination['disease'] ?? 'Disease',

          'details': vaccination['cows']?.isNotEmpty == true

              ? '${vaccination['cows'].length} cows vaccinated'

              : '${vaccination['blocks']?.length ?? 0} blocks',

          'date': vaccination['administered_date'] ?? vaccination['scheduled_date'],

          'status': 'Completed',

          'icon': Icons.vaccines,

          'iconColor': const Color(0xFF16A34A),

          'data': vaccination,

        });

      }

    }

    

    // Add treatments

    for (var treatment in _treatments) {

      activities.add({

        'type': 'treatment',

        'title': treatment['treatment_type'] ?? 'Treatment',

        'subtitle': treatment['medication_name'] ?? 'Medication',

        'details': 'Cow: ${treatment['cow_tag']}',

        'date': treatment['treatment_date'],

        'status': treatment['requires_followup'] == true ? 'Follow-up Required' : 'Completed',

        'icon': Icons.medical_services,

        'iconColor': treatment['requires_followup'] == true 

            ? const Color(0xFFD97706)

            : const Color(0xFF16A34A),

        'data': treatment,

      });

    }

    

    // Sort by date (most recent first)

    activities.sort((a, b) {

      final dateA = DateTime.parse(a['date']).millisecondsSinceEpoch;

      final dateB = DateTime.parse(b['date']).millisecondsSinceEpoch;

      return dateB.compareTo(dateA);

    });

    

    // Apply filter

    if (_filterType != 'all') {

      if (_filterType == 'treatments') {

        activities = activities.where((activity) => activity['type'] == 'treatment').toList();

      } else if (_filterType == 'vaccinations') {

        activities = activities.where((activity) => activity['type'] == 'vaccination_completed').toList();

      }

    }

    

    return activities;

  }


  String _formatDateTime(String? dateString) {

    if (dateString == null) return 'Date not set';

    try {

      final date = DateTime.parse(dateString);

      final now = DateTime.now();

      final difference = now.difference(date).inDays;

      

      if (difference == 0) {

        return 'Today';

      } else if (difference == 1) {

        return 'Yesterday';

      } else if (difference < 7) {

        return '$difference days ago';

      } else {

        return DateFormat('MMM d, yyyy').format(date);

      }

    } catch (e) {

      return dateString;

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

          'All Activities',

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

            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),

            child: Row(

              children: [

                _buildFilterChip('All', 'all'),

                const SizedBox(width: 8),

                _buildFilterChip('Treatments', 'treatments'),

                const SizedBox(width: 8),

                _buildFilterChip('Vaccinations', 'vaccinations'),

              ],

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

                  child: _allActivities.isEmpty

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

                                    Icons.history,

                                    size: 64,

                                    color: const Color(0xFF9CA3AF),

                                  ),

                                  const SizedBox(height: 16),

                                  Text(

                                    'No ${_filterType == 'all' ? '' : _filterType} activities found',

                                    style: const TextStyle(

                                      fontSize: 16,

                                      fontWeight: FontWeight.w600,

                                      color: Color(0xFF1E293B),

                                    ),

                                  ),

                                  const SizedBox(height: 8),

                                  const Text(

                                    'Activities will appear here when treatments are given or vaccinations are administered',

                                    style: TextStyle(

                                      fontSize: 14,

                                      color: Color(0xFF64748B),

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

                          itemCount: _allActivities.length,

                          itemBuilder: (context, index) {

                            final activity = _allActivities[index];

                            return Container(

                              margin: const EdgeInsets.only(bottom: 8),

                              child: _buildActivityCard(activity),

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


  Widget _buildActivityCard(Map<String, dynamic> activity) {

    return Material(

      color: Colors.transparent,

      borderRadius: BorderRadius.circular(12),

      child: InkWell(

        onTap: () {

          // Show activity details

          _showActivityDetails(activity);

        },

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

            child: Row(

              children: [

                Container(

                  width: 48,

                  height: 48,

                  decoration: BoxDecoration(

                    color: activity['iconColor'].withOpacity(0.1),

                    borderRadius: BorderRadius.circular(12),

                  ),

                  child: Center(

                    child: Icon(

                      activity['icon'], 

                      size: 24, 

                      color: activity['iconColor']

                    ),

                  ),

                ),

                const SizedBox(width: 16),

                Expanded(

                  child: Column(

                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [

                      Text(

                        activity['title'],

                        style: const TextStyle(

                          fontSize: 16,

                          fontWeight: FontWeight.w700,

                          color: Color(0xFF1E293B),

                        ),

                      ),

                      const SizedBox(height: 4),

                      Text(

                        activity['details'],

                        style: const TextStyle(

                          fontSize: 14,

                          color: Color(0xFF64748B),

                        ),

                      ),

                      const SizedBox(height: 4),

                      Row(

                        children: [

                          Icon(

                            Icons.access_time,

                            size: 12,

                            color: const Color(0xFF94A3B8),

                          ),

                          const SizedBox(width: 4),

                          Text(

                            _formatDateTime(activity['date']),

                            style: const TextStyle(

                              fontSize: 12,

                              color: Color(0xFF94A3B8),

                            ),

                          ),

                        ],

                      ),

                    ],

                  ),

                ),

                Container(

                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),

                  decoration: BoxDecoration(

                    color: activity['iconColor'].withOpacity(0.1),

                    borderRadius: BorderRadius.circular(20),

                    border: Border.all(

                      color: activity['iconColor'].withOpacity(0.3), 

                      width: 1

                    ),

                  ),

                  child: Text(

                    activity['status'],

                    style: TextStyle(

                      fontSize: 11,

                      fontWeight: FontWeight.w700,

                      color: activity['iconColor'],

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


  void _showActivityDetails(Map<String, dynamic> activity) {

    showDialog(

      context: context,

      builder: (context) => Dialog(

        backgroundColor: Colors.transparent,

        insetPadding: const EdgeInsets.all(20),

        child: Container(

          decoration: BoxDecoration(

            color: Colors.white,

            borderRadius: BorderRadius.circular(20),

            boxShadow: [

              BoxShadow(

                color: Colors.black.withOpacity(0.15),

                blurRadius: 20,

                offset: const Offset(0, 10),

              ),

            ],

          ),

          child: Padding(

            padding: const EdgeInsets.all(24),

            child: Column(

              mainAxisSize: MainAxisSize.min,

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [

                Row(

                  mainAxisAlignment: MainAxisAlignment.spaceBetween,

                  children: [

                    Text(

                      'Activity Details',

                      style: TextStyle(

                        fontSize: 20,

                        fontWeight: FontWeight.w700,

                        color: const Color(0xFF1E293B),

                      ),

                    ),

                    IconButton(

                      icon: Icon(Icons.close, color: const Color(0xFF64748B)),

                      onPressed: () => Navigator.pop(context),

                    ),

                  ],

                ),

                const SizedBox(height: 20),

                Container(

                  padding: const EdgeInsets.all(16),

                  decoration: BoxDecoration(

                    color: activity['iconColor'].withOpacity(0.05),

                    borderRadius: BorderRadius.circular(12),

                  ),

                  child: Row(

                    children: [

                      Container(

                        width: 56,

                        height: 56,

                        decoration: BoxDecoration(

                          color: activity['iconColor'].withOpacity(0.1),

                          borderRadius: BorderRadius.circular(16),

                        ),

                        child: Center(

                          child: Icon(

                            activity['icon'],

                            size: 28,

                            color: activity['iconColor'],

                          ),

                        ),

                      ),

                      const SizedBox(width: 16),

                      Expanded(

                        child: Column(

                          crossAxisAlignment: CrossAxisAlignment.start,

                          children: [

                            Text(

                              activity['title'],

                              style: const TextStyle(

                                fontSize: 18,

                                fontWeight: FontWeight.w700,

                                color: Color(0xFF1E293B),

                              ),

                            ),

                            const SizedBox(height: 4),

                            Text(

                              activity['subtitle'],

                              style: const TextStyle(

                                fontSize: 14,

                                color: Color(0xFF64748B),

                              ),

                            ),

                          ],

                        ),

                      ),

                    ],

                  ),

                ),

                const SizedBox(height: 20),

                _buildDetailRow('Date', _formatDateTime(activity['date'])),

                _buildDetailRow('Details', activity['details']),

                _buildDetailRow('Status', activity['status']),

                if (activity['type'] == 'treatment') ...[

                  _buildDetailRow('Cow Tag', activity['data']['cow_tag'] ?? 'N/A'),

                  _buildDetailRow('Treatment Type', activity['data']['treatment_type'] ?? 'N/A'),

                  _buildDetailRow('Medication', activity['data']['medication_name'] ?? 'N/A'),

                ],

                if (activity['type'] == 'vaccination_completed') ...[

                  _buildDetailRow('Vaccine', activity['data']['vaccine_name'] ?? 'N/A'),

                  _buildDetailRow('Disease', activity['data']['disease'] ?? 'N/A'),

                  _buildDetailRow('Batch No', activity['data']['batch_no'] ?? 'N/A'),

                ],

                const SizedBox(height: 24),

                SizedBox(

                  width: double.infinity,

                  child: ElevatedButton(

                    onPressed: () => Navigator.pop(context),

                    style: ElevatedButton.styleFrom(

                      backgroundColor: const Color(0xFF15803D),

                      foregroundColor: Colors.white,

                      padding: const EdgeInsets.symmetric(vertical: 14),

                      shape: RoundedRectangleBorder(

                        borderRadius: BorderRadius.circular(12),

                      ),

                    ),

                    child: const Text(

                      'Close',

                      style: TextStyle(

                        fontSize: 16,

                        fontWeight: FontWeight.w600,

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


  Widget _buildDetailRow(String label, String value) {

    return Padding(

      padding: const EdgeInsets.symmetric(vertical: 8),

      child: Row(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          SizedBox(

            width: 100,

            child: Text(

              label,

              style: const TextStyle(

                color: Color(0xFF64748B),

                fontSize: 14,

              ),

            ),

          ),

          Expanded(

            child: Text(

              value,

              style: const TextStyle(

                color: Color(0xFF1E293B),

                fontSize: 14,

                fontWeight: FontWeight.w600,

              ),

            ),

          ),

        ],

      ),

    );

  }

}