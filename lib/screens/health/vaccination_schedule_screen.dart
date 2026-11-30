// lib/screens/health/vaccination_schedule_screen.dart
import '../../services/paginated_list_controller.dart';
import 'package:calviq/screens/health/add_vaccination_screen.dart';
import 'package:calviq/screens/more/vaccination_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/app_theme.dart';
import '../../services/auth/api_client.dart';
import '../../widgets/empty_state.dart';

class VaccinationScheduleScreen extends StatefulWidget {
  const VaccinationScheduleScreen({super.key});

  @override
  State<VaccinationScheduleScreen> createState() =>
      _VaccinationScheduleScreenState();
}

class _VaccinationScheduleScreenState extends State<VaccinationScheduleScreen> {
  // Loaded 50 at a time from the server (newest scheduled first), instead of
  // downloading every vaccination and building every card at once.
  //  • All / Upcoming: all vaccinations (Upcoming = not administered or
  //    cancelled, filtered on the loaded pages; more pages load automatically
  //    until the screen is filled)
  //  • Completed: status=Administered, filtered on the server
  final _all = PaginatedListController(endpoint: '/vaccinations');
  final _completed = PaginatedListController(
      endpoint: '/vaccinations', filters: const {'status': 'Administered'});
  int _selectedFilterIndex = 0; // 0: Upcoming, 1: Completed, 2: All
  List<Map<String, dynamic>> _filtered = const [];

  PaginatedListController get _activeList => _selectedFilterIndex == 1 ? _completed : _all;

  bool get _isLoading => _filtered.isEmpty && (!_activeList.hasStarted || _activeList.isLoading);
  String? get _errorMessage =>
      _activeList.hasError && _activeList.items.isEmpty ? _activeList.error.toString() : null;

  @override
  void initState() {
    super.initState();
    _all.addListener(_onListChanged);
    _completed.addListener(_onListChanged);
    _all.refresh();
  }

  @override
  void dispose() {
    _all.removeListener(_onListChanged);
    _completed.removeListener(_onListChanged);
    _all.dispose();
    _completed.dispose();
    super.dispose();
  }

  // after add / mark-as-done both tabs must show the change
  Future<void> _fetchVaccinations() =>
      Future.wait([_all.refresh(), if (_completed.hasStarted) _completed.refresh()]);

  // Filter once per data change (not in every build / itemBuilder call).
  void _onListChanged() {
    if (!mounted) return;
    final items = _activeList.items;
    setState(() {
      _filtered = _selectedFilterIndex == 0
          ? items.where((v) {
              final status = v['status']?.toString().toLowerCase() ?? '';
              return status != 'administered' && status != 'cancelled';
            }).toList(growable: false)
          : items;
    });
    // Upcoming is filtered on the device: keep loading until the screen has
    // enough rows or the list ends (short lists cannot trigger scroll events).
    if (_selectedFilterIndex == 0 && _filtered.length < 20 && _all.hasNext &&
        !_all.isLoading && !_all.isLoadingMore && !_all.hasError) {
      _all.loadMore();
    }
  }

  bool _onScroll(ScrollNotification n) => _activeList.onScroll(n);

  void _selectFilter(int index) {
    setState(() => _selectedFilterIndex = index);
    if (!_activeList.hasStarted) {
      _activeList.refresh();
    } else {
      _onListChanged();
    }
  }

  List<Map<String, dynamic>> get _filteredVaccinations => _filtered;

  Widget _buildListHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.borderColor),
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(child: _buildFilterChip('Upcoming', _selectedFilterIndex == 0)),
              Expanded(child: _buildFilterChip('Completed', _selectedFilterIndex == 1)),
              Expanded(child: _buildFilterChip('All', _selectedFilterIndex == 2)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          const ['UPCOMING VACCINATIONS', 'RECENTLY COMPLETED', 'ALL VACCINATIONS'][_selectedFilterIndex],
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: context.textSecondary,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  // Same cards as before, per tab.
  Widget _buildCardFor(Map<String, dynamic> v) {
    final isCompleted = _selectedFilterIndex == 1 ||
        (_selectedFilterIndex == 2 && v['status']?.toString().toLowerCase() == 'administered');
    return _buildVaccinationCard(
      v['vaccine_name'] ?? 'Unknown Vaccine',
      _getLocationText(v),
      isCompleted
          ? 'Completed: ${_formatDate(v['administered_date'] ?? v['scheduled_date'])}'
          : 'Due: ${_formatDate(v['scheduled_date'])}',
      isCompleted ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
      isCompleted ? Icons.medical_services : Icons.vaccines,
      id: v['id'],
      isCompleted: isCompleted,
    );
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
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Vaccination Schedule',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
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
                  Text(
                    'Loading vaccinations...',
                    style: TextStyle(
                      fontSize: 14,
                      color: context.textSecondary,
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
                        style: TextStyle(
                          fontSize: 16,
                          color: context.textPrimary,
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
              : RefreshIndicator(
                  onRefresh: _fetchVaccinations,
                  color: const Color(0xFF166634),
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      // header, then one card per record (or the empty state),
                      // then a bottom loader / retry while more pages exist
                      itemCount: 1 +
                          (_filteredVaccinations.isEmpty ? 1 : _filteredVaccinations.length) +
                          (_activeList.hasNext || _activeList.hasError ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == 0) return _buildListHeader();
                        final items = _filteredVaccinations;
                        if (items.isEmpty && index == 1) {
                          return _activeList.hasNext
                              ? const SizedBox.shrink()
                              : _buildEmptyState(const [
                                  'No upcoming vaccinations',
                                  'No completed vaccinations',
                                  'No vaccinations found',
                                ][_selectedFilterIndex]);
                        }
                        final i = index - 1;
                        if (i >= items.length) {
                          return _activeList.hasError
                              ? Center(child: TextButton(onPressed: _activeList.retry, child: const Text('Retry')))
                              : const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                );
                        }
                        return _buildCardFor(items[i]);
                      },
                    ),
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
          _selectFilter(label == 'Upcoming'
              ? 0
              : label == 'Completed'
                  ? 1
                  : 2);
        }
      },
      selectedColor: const Color(0xFF15803D),
      backgroundColor: context.successBgColor,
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
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.neutralBgColor),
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
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      location,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textSecondary,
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
    return const EmptyStateWidget(
      icon: Icons.vaccines_outlined,
      title: 'No Vaccinations Scheduled',
      subtitle: 'Add vaccination schedules to keep your herd protected and up to date.',
    );
  }
}
