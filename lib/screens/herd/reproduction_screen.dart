import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/cow_api_service.dart';
import '../../services/auth/api_client.dart';
import 'reproduction_action_sheet.dart';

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
      backgroundColor: Colors.white,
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
      backgroundColor: const Color(0xFFF8FAFC),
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
          GestureDetector(
            onTap: _onRefresh,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.refresh, color: Colors.white, size: 20),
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
        const Text(
          'KPI OVERVIEW',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B), letterSpacing: 0.5),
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
        color: Colors.white,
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
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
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
            const Text(
              'UPCOMING CALVING',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B), letterSpacing: 0.5),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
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
    Color urgencyBg = const Color(0xFFDCFCE7);
    if (isUrgent) {
      urgencyColor = const Color(0xFFDC2626);
      urgencyBg = const Color(0xFFFEE2E2);
    } else if (isSoon) {
      urgencyColor = const Color(0xFFD97706);
      urgencyBg = const Color(0xFFFEF3C7);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isUrgent ? const Color(0xFFFECACA) : const Color(0xFFE7E5E4)),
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
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
                if (breed.isNotEmpty)
                  Text(breed,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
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
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E5E4)),
      ),
      child: const Center(
        child: Column(
          children: [
            Icon(Icons.pregnant_woman, size: 48, color: Color(0xFFCBD5E1)),
            SizedBox(height: 12),
            Text('No calving expected in the next 60 days',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Color(0xFF64748B))),
          ],
        ),
      ),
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
    if (d == null) return const Color(0xFF6B7280);
    if (d >= 50) return const Color(0xFF059669);
    if (d >= 35) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }

  Color _daysOpenColor(dynamic v) {
    final d = _parseNum(v);
    if (d == null) return const Color(0xFF6B7280);
    if (d <= 120) return const Color(0xFF059669);
    if (d <= 150) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }

  Color _spcColor(dynamic v) {
    final d = _parseNum(v);
    if (d == null) return const Color(0xFF6B7280);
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
  List<Map<String, dynamic>> _cows = [];
  List<Map<String, dynamic>> _filtered = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadCows();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCows() async {
    try {
      final r = await ApiClient.get('/cows?limit=500&status=active');
      if (r is List) {
        _cows = List<Map<String, dynamic>>.from(r);
        _filtered = List.from(_cows);
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _onSearch(String query) {
    setState(() {
      if (query.isEmpty) {
        _filtered = List.from(_cows);
      } else {
        final q = query.toLowerCase();
        _filtered = _cows.where((c) {
          final tag = c['tag_number']?.toString().toLowerCase() ?? '';
          final breed = c['breed']?.toString().toLowerCase() ?? '';
          return tag.contains(q) || breed.contains(q);
        }).toList();
      }
    });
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
                  color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Select Cow',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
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
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF166634)))
                : _filtered.isEmpty
                    ? const Center(child: Text('No cows found', style: TextStyle(color: Color(0xFF64748B))))
                    : ListView.builder(
                        controller: sc,
                        itemCount: _filtered.length,
                        itemBuilder: (context, index) {
                          final cow = _filtered[index];
                          final tag = cow['tag_number']?.toString() ?? 'Unknown';
                          final breed = cow['breed']?.toString() ?? '';
                          final status = cow['status']?.toString() ?? '';
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFFDCFCE7),
                              child: Text(
                                tag.length >= 2 ? tag.substring(0, 2).toUpperCase() : tag.toUpperCase(),
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF166634)),
                              ),
                            ),
                            title: Text(tag,
                                style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
                            subtitle: Text(
                                [if (breed.isNotEmpty) breed, if (status.isNotEmpty) status].join(' · '),
                                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                            onTap: () => Navigator.pop(context, cow),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
