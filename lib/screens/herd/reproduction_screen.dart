import 'package:flutter/material.dart';
import 'dart:async';
import 'package:intl/intl.dart';
import '../../services/cow_api_service.dart';
import '../../services/paginated_list_controller.dart';
import 'reproduction_action_sheet.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/animal_picker_scanner.dart';

class ReproductionScreen extends StatefulWidget {
  const ReproductionScreen({super.key});

  @override
  State<ReproductionScreen> createState() => _ReproductionScreenState();
}

class _ReproductionScreenState extends State<ReproductionScreen> {
  Map<String, dynamic> _kpis = {};
  List<Map<String, dynamic>> _upcomingCalving = [];
  bool _loadingKpis = true;
  bool _loadingCalving = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([_loadKpis(), _loadUpcomingCalving()]);
  }

  Future<void> _loadKpis() async {
    setState(() => _loadingKpis = true);
    try {
      _kpis = await CowApiService.getReproductionKpis();
    } catch (_) {}
    if (mounted) setState(() => _loadingKpis = false);
  }

  Future<void> _loadUpcomingCalving() async {
    setState(() => _loadingCalving = true);
    try {
      _upcomingCalving = await CowApiService.getUpcomingCalving(days: 60);
    } catch (_) {}
    if (mounted) setState(() => _loadingCalving = false);
  }

  Future<void> _onRefresh() => _loadData();

  void _showCowSelector() async {
    final selected = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _CowSelectorSheet(),
    );
    if (selected == null || !mounted) return;
    final cowId = selected['id']?.toString() ?? '';
    final cowTag = selected['tag_number']?.toString() ?? 'Unknown';
    if (cowId.isEmpty) return;
    final recorded = await showReproductionActions(
      context,
      cowId: cowId,
      cowTag: cowTag,
    );
    if (recorded == true) _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _onRefresh,
                color: const Color(0xFF166534),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildKpiSection(),
                      const SizedBox(height: 24),
                      _buildUpcomingCalvingSection(),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCowSelector,
        backgroundColor: const Color(0xFF166534),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Log Event', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF14532D),
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 4))],
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reproduction Management',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
                ),
                Text(
                  'Track heat, AI service & pregnancy',
                  style: TextStyle(fontSize: 12, color: Color(0xFFBBF7D0)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'KPI OVERVIEW',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.textSecondary, letterSpacing: 0.5),
        ),
        const SizedBox(height: 12),
        _loadingKpis
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF166534)))
            : GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.6,
                children: [
                  _kpiCard(
                    'Conception Rate',
                    _kpis['conception_rate'],
                    Icons.trending_up,
                    _conceptionColor(_kpis['conception_rate']),
                    suffix: '%',
                    target: '≥50%',
                  ),
                  _kpiCard(
                    'Avg Days Open',
                    _kpis['avg_days_open'],
                    Icons.access_time,
                    _daysOpenColor(_kpis['avg_days_open']),
                    suffix: 'd',
                    target: '≤120 days',
                  ),
                  _kpiCard(
                    'Services / Conception',
                    _kpis['avg_services_per_conception'] ?? _kpis['services_per_conception'],
                    Icons.repeat,
                    _spcColor(_kpis['avg_services_per_conception'] ?? _kpis['services_per_conception']),
                    target: '≤2.5',
                  ),
                  _kpiCard(
                    'Heats (21d)',
                    _kpis['heats_last_21d'] ?? _kpis['heats_last_21_days'] ?? _kpis['recent_heats'],
                    Icons.whatshot,
                    const Color(0xFFEF4444),
                  ),
                ],
              ),
      ],
    );
  }

  static double? _parseNum(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }

  Widget _kpiCard(String label, dynamic value, IconData icon, Color color,
      {String suffix = '', String? target}) {
    final n = _parseNum(value);
    final display = n == null
        ? '—'
        : n == n.truncateToDouble()
            ? '${n.toInt()}$suffix'
            : '${n.toStringAsFixed(1)}$suffix';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E5E4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, size: 14, color: color),
              ),
              const Spacer(),
              Text(display,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color)),
            ],
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.textSecondary)),
            if (target != null)
              Text('Target: $target',
                  style: const TextStyle(fontSize: 10, color: Color(0xFF9CA3AF))),
          ]),
        ],
      ),
    );
  }

  Widget _buildUpcomingCalvingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'UPCOMING CALVING',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.textSecondary, letterSpacing: 0.5),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: context.warningBgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Next 60 days',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _loadingCalving
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF166634)))
            : _upcomingCalving.isEmpty
                ? _emptyCalvingState()
                : Column(
                    children: _upcomingCalving.map((calving) => _calvingCard(calving)).toList(),
                  ),
      ],
    );
  }

  Widget _calvingCard(Map<String, dynamic> calving) {
    final cowTag = calving['tag_number']?.toString() ?? 'Unknown';
    final breed = calving['breed']?.toString() ?? '';
    final expectedDate = calving['expected_calving_date']?.toString() ??
        calving['expected_delivery_date']?.toString();
    final daysUntil = _daysUntilCalving(expectedDate);
    final isUrgent = daysUntil != null && daysUntil <= 7;
    final isSoon = daysUntil != null && daysUntil <= 21;

    Color urgencyColor = const Color(0xFF059669);
    Color urgencyBg = context.successBorderColor;
    if (isUrgent) {
      urgencyColor = const Color(0xFFDC2626);
      urgencyBg = context.errorBgColor;
    } else if (isSoon) {
      urgencyColor = const Color(0xFFD97706);
      urgencyBg = context.warningBgColor;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isUrgent ? context.errorBorderColor : const Color(0xFFE7E5E4)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4, offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: urgencyBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Icon(Icons.pregnant_woman, color: urgencyColor, size: 22),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cowTag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary)),
                if (breed.isNotEmpty)
                  Text(breed,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: context.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: urgencyBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  daysUntil == null
                      ? 'Unknown'
                      : daysUntil == 0
                          ? 'Today!'
                          : daysUntil < 0
                              ? 'Overdue'
                              : '${daysUntil}d left',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: urgencyColor),
                ),
              ),
              const SizedBox(height: 4),
              if (expectedDate != null)
                Text(
                  _formatDate(expectedDate),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyCalvingState() {
    return const EmptyStateWidget(
      icon: Icons.favorite_outline_rounded,
      title: 'No Breeding Records',
      subtitle: 'Insemination, pregnancy, and reproductive cycle data will appear here.',
    );
  }

  int? _daysUntilCalving(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return null;
    try {
      final date = DateTime.parse(dateStr);
      return date.difference(DateTime.now()).inDays;
    } catch (_) {
      return null;
    }
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('MMM d, yyyy').format(date);
    } catch (_) {
      return dateStr;
    }
  }

  Color _conceptionColor(dynamic v) {
    final d = _parseNum(v);
    if (d == null) return context.textSecondary;
    if (d >= 50) return const Color(0xFF059669);
    if (d >= 35) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }

  Color _daysOpenColor(dynamic v) {
    final d = _parseNum(v);
    if (d == null) return context.textSecondary;
    if (d <= 120) return const Color(0xFF059669);
    if (d <= 150) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }

  Color _spcColor(dynamic v) {
    final d = _parseNum(v);
    if (d == null) return context.textSecondary;
    if (d <= 2.0) return const Color(0xFF059669);
    if (d <= 3.0) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }
}

class _CowSelectorSheet extends StatefulWidget {
  const _CowSelectorSheet();

  @override
  State<_CowSelectorSheet> createState() => _CowSelectorSheetState();
}

class _CowSelectorSheetState extends State<_CowSelectorSheet> {
  // Searchable picker loaded progressively from the server (30 cows at a
  // time, searched server-side) instead of downloading the whole herd —
  // the old `limit=500` request was also silently capped by the server.
  static const _baseFilters = {'status': 'active', 'sort_by': 'tag_number', 'sort_order': 'asc'};
  final _list = PaginatedListController(endpoint: '/cows', pageSize: 30, filters: _baseFilters);
  Timer? _debounce;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _list.addListener(_onListChanged);
    _list.refresh();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _list.removeListener(_onListChanged);
    _list.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  bool get _loading => !_list.hasStarted || (_list.isLoading && _list.items.isEmpty);
  List<Map<String, dynamic>> get _filtered => _list.items;

  void _onSearch(String query, {bool immediate = false}) {
    _debounce?.cancel();
    void apply() => _list.setFilters({..._baseFilters, 'search': query});
    if (immediate) {
      apply();
    } else {
      _debounce = Timer(const Duration(milliseconds: 300), apply);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (context, sc) => Column(
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 8, bottom: 12),
              decoration: BoxDecoration(
                  color: context.borderColor, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Select Cow',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _onSearch,
                    decoration: InputDecoration(
                      hintText: 'Search by tag or breed…',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: () async {
                    final result = await Navigator.of(context).push<Map<String, dynamic>>(
                      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
                    if (result != null) {
                      final tag = result['tag_number']?.toString() ?? '';
                      _searchCtrl.text = tag;
                      _onSearch(tag, immediate: true);
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF166634)))
                : _filtered.isEmpty
                    ? Center(
                        child: _list.hasError
                            ? TextButton(onPressed: _list.retry, child: const Text('Retry'))
                            : Text('No cows found', style: TextStyle(color: context.textSecondary)))
                    : NotificationListener<ScrollNotification>(
                        onNotification: _list.onScroll,
                        child: ListView.builder(
                        controller: sc,
                        itemCount: _filtered.length + (_list.hasNext || _list.hasError ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index >= _filtered.length) {
                            if (_list.hasError) {
                              return Center(child: TextButton(onPressed: _list.retry, child: const Text('Retry')));
                            }
                            WidgetsBinding.instance.addPostFrameCallback((_) => _list.loadMore());
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 14),
                              child: Center(
                                  child: SizedBox(width: 20, height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF166634)))),
                            );
                          }
                          final cow = _filtered[index];
                          final tag = cow['tag_number']?.toString() ?? 'Unknown';
                          final breed = cow['breed']?.toString() ?? '';
                          final status = cow['status']?.toString() ?? '';
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: context.successBorderColor,
                              child: Text(
                                tag.length >= 2 ? tag.substring(0, 2).toUpperCase() : tag.toUpperCase(),
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF166634)),
                              ),
                            ),
                            title: Text(tag,
                                style: TextStyle(fontWeight: FontWeight.w600, color: context.textPrimary)),
                            subtitle: Text(
                                [if (breed.isNotEmpty) breed, if (status.isNotEmpty) status].join(' · '),
                                style: TextStyle(fontSize: 12, color: context.textSecondary)),
                            onTap: () => Navigator.pop(context, cow),
                          );
                        },
                      ),
                      ),
          ),
        ],
      ),
    );
  }
}
