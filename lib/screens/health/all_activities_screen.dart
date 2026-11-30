//lib/screens/health/all_activities_screen.dart

import '../../services/paginated_list_controller.dart';
import '../../services/merged_paged_list.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';


class AllActivitiesScreen extends StatefulWidget {

  const AllActivitiesScreen({super.key});


  @override

  State<AllActivitiesScreen> createState() => _AllActivitiesScreenState();

}


class _AllActivitiesScreenState extends State<AllActivitiesScreen> {
  // Treatments and administered vaccinations, merged by date and loaded 50 at a
  // time from each endpoint (instead of downloading both lists in full and
  // re-sorting them on every build).
  late final MergedPagedList _list = MergedPagedList([
    MergedSource(
      key: 'treatment',
      controller: PaginatedListController(endpoint: '/treatments'),
      dateOf: (r) => DateTime.tryParse(r['treatment_date']?.toString() ?? ''),
    ),
    MergedSource(
      key: 'vaccination',
      controller: PaginatedListController(
          endpoint: '/vaccinations',
          filters: const {'status': 'Administered', 'sort_by': 'administered_date'}),
      dateOf: (r) => DateTime.tryParse(r['administered_date']?.toString() ?? ''),
    ),
  ]);

  String _filterType = 'all'; // all, treatments, vaccinations
  List<Map<String, dynamic>> _activities = const [];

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

  // Map rows to activity cards once per data change (not on every build).
  void _onListChanged() {
    if (!mounted) return;
    setState(() => _activities = _list.items.map(_toActivity).toList(growable: false));
  }

  Future<void> _fetchAllData() => _list.refresh();

  bool get _isLoading => _list.isLoading && _activities.isEmpty;
  String? get _errorMessage =>
      _list.hasError && _activities.isEmpty ? 'Failed to load activities: ${_list.error}' : null;

  Map<String, dynamic> _toActivity(Map<String, dynamic> row) {
    if (row['_source'] == 'vaccination') {
      final vaccination = row;
      return {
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
      };
    }
    final treatment = row;
    return {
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
    };
  }

  List<Map<String, dynamic>> get _allActivities => _activities;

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

      backgroundColor: context.bgColor,

      appBar: AppBar(

        backgroundColor: context.surfaceColor,

        elevation: 0,

        leading: IconButton(

          icon: Icon(Icons.arrow_back, color: context.textPrimary),

          onPressed: () => Navigator.pop(context),

        ),

        title: Text(

          'All Activities',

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

                  child: _allActivities.isEmpty

                      ? const EmptyStateWidget(
                          icon: Icons.history_outlined,
                          title: 'No Activities',
                          subtitle: 'Recent farm health activities and events will appear here.',
                        )

                      : NotificationListener<ScrollNotification>(
                          onNotification: _list.onScroll,
                          child: ListView.builder(

                          padding: const EdgeInsets.all(16),

                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: _allActivities.length + (_list.hasMore || _list.hasError ? 1 : 0),

                          itemBuilder: (context, index) {

                            if (index >= _allActivities.length) {
                              return _list.hasError
                                  ? Center(child: TextButton(onPressed: _list.retry, child: const Text('Retry')))
                                  : const Padding(
                                      padding: EdgeInsets.all(16),
                                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                    );
                            }
                            final activity = _allActivities[index];

                            return Container(

                              margin: const EdgeInsets.only(bottom: 8),

                              child: _buildActivityCard(activity),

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
        _list.setEnabled(_filterType == 'treatments'
            ? {'treatment'}
            : _filterType == 'vaccinations'
                ? {'vaccination'}
                : null);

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

            color: context.cardColor,

            borderRadius: BorderRadius.circular(12),

            border: Border.all(color: context.borderColor, width: 1),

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

                        style: TextStyle(

                          fontSize: 16,

                          fontWeight: FontWeight.w700,

                          color: context.textPrimary,

                        ),

                      ),

                      const SizedBox(height: 4),

                      Text(

                        activity['details'],

                        style: TextStyle(

                          fontSize: 14,

                          color: context.textSecondary,

                        ),

                      ),

                      const SizedBox(height: 4),

                      Row(

                        children: [

                          Icon(

                            Icons.access_time,

                            size: 12,

                            color: context.textSecondary,

                          ),

                          const SizedBox(width: 4),

                          Text(

                            _formatDateTime(activity['date']),

                            style: TextStyle(

                              fontSize: 12,

                              color: context.textSecondary,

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

            color: context.cardColor,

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

                        color: context.textPrimary,

                      ),

                    ),

                    IconButton(

                      icon: Icon(Icons.close, color: context.textSecondary),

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

                              style: TextStyle(

                                fontSize: 18,

                                fontWeight: FontWeight.w700,

                                color: context.textPrimary,

                              ),

                            ),

                            const SizedBox(height: 4),

                            Text(

                              activity['subtitle'],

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

              style: TextStyle(

                color: context.textSecondary,

                fontSize: 14,

              ),

            ),

          ),

          Expanded(

            child: Text(

              value,

              style: TextStyle(

                color: context.textPrimary,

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
