import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/feed_nutrition_service.dart';
import '../../services/paginated_list_controller.dart';
import '../../widgets/empty_state.dart';
import 'package:calviq/utils/app_theme.dart';

class PastureManagementScreen extends StatefulWidget {
  const PastureManagementScreen({super.key});

  @override
  State<PastureManagementScreen> createState() => _PastureManagementScreenState();
}

class _PastureManagementScreenState extends State<PastureManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  // "All Readings" uses server-side pagination (last 60 days, 50 per page).
  // The Feed Wedge comes from the separate /pasture-covers/summary endpoint.
  final _list = PaginatedListController(endpoint: '/pasture-covers', filters: const {'days': '60'});
  Map<String, dynamic> _summary = {};
  bool _loading = true; // summary (Feed Wedge) loading

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _list.addListener(_onListChanged);
    _load();
  }

  @override
  void dispose() {
    _list.removeListener(_onListChanged);
    _list.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  /// Reloads the Feed Wedge summary and page 1 of the readings.
  /// Used on open, pull-to-refresh and after add / delete.
  Future<void> _load() => Future.wait([_list.refresh(), _loadSummary()]);

  Future<void> _loadSummary() async {
    setState(() => _loading = true);
    final summary = await FeedNutritionService.getPastureSummary();
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Pasture Management',
            style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: const [],
        bottom: TabBar(
          controller: _tabs,
          labelColor: const Color(0xFF166534),
          unselectedLabelColor: const Color(0xFF64748B),
          indicatorColor: const Color(0xFF166534),
          tabs: const [Tab(text: 'Feed Wedge'), Tab(text: 'All Readings')],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFF166534),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text('Log Reading', style: TextStyle(fontSize: _rfs(13), color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: _loading || !_list.hasStarted
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF166634)))
          : TabBarView(
              controller: _tabs,
              children: [
                _feedWedgeTab(hp),
                _allReadingsTab(hp),
              ],
            ),
    );
  }

  // ── Feed Wedge tab ───────────────────────────────────────────────────────────

  Widget _feedWedgeTab(double hp) {
    final wedge = (_summary['wedge'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    return RefreshIndicator(
      onRefresh: _load,
      color: const Color(0xFF166634),
      child: SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(hp, hp, hp, 100),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _infoBanner(),
        const SizedBox(height: 20),
        _coverGuide(),
        const SizedBox(height: 20),
        if (wedge.isEmpty)
          _emptyWedge()
        else ...[
          Text('LATEST PADDOCK COVERS',
              style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                  color: context.textSecondary, letterSpacing: 0.5)),
          const SizedBox(height: 12),
          ...wedge.map((p) => _paddockWedgeCard(p)),
        ],
      ]),
    ),
    );
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.infoBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.infoBorderColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.info_outline, color: Color(0xFF3B82F6), size: 16),
          const SizedBox(width: 8),
          Text('What is Pasture Management?',
              style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF1E40AF))),
        ]),
        const SizedBox(height: 8),
        Text(
          'This screen tracks how much grass is available in each paddock (field). '
          'You measure grass cover before the cows enter (pre-grazing) and after they leave (post-grazing). '
          'This tells you how much they ate and how fast the grass is growing back.\n\n'
          'The "Feed Wedge" is a chart showing all paddocks sorted by cover — it helps you decide '
          'which paddock to graze next to keep grass growing optimally.',
          style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF1E40AF), height: 1.5),
        ),
      ]),
    );
  }

  Widget _coverGuide() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Optimal Cover Targets (kg DM/ha)',
            style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w700, color: context.textPrimary)),
        const SizedBox(height: 10),
        _guideRow(Icons.arrow_upward, const Color(0xFF166534), 'Pre-grazing',
            '2,500 – 3,000 kg DM/ha', 'Grass height before cows enter the paddock'),
        const SizedBox(height: 8),
        _guideRow(Icons.arrow_downward, const Color(0xFF0891B2), 'Post-grazing',
            '1,500 – 1,600 kg DM/ha', 'Residual cover after grazing — don\'t graze lower'),
        const SizedBox(height: 8),
        _guideRow(Icons.trending_up, const Color(0xFFD97706), 'Growth Rate',
            '50 – 80 kg DM/ha/day', 'How fast the grass is regrowing each day'),
      ]),
    );
  }

  Widget _guideRow(IconData icon, Color color, String label, String range, String hint) {
    return Row(children: [
      Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: color, size: 16),
      ),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(label, style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600, color: context.textPrimary)),
          const SizedBox(width: 8),
          Text(range, style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w700, color: color)),
        ]),
        Text(hint, style: TextStyle(fontSize: _rfs(10), color: const Color(0xFF94A3B8))),
      ])),
    ]);
  }

  Widget _emptyWedge() {
    return const EmptyStateWidget(
      icon: Icons.landscape_outlined,
      title: 'No Pasture Records',
      subtitle: 'Pasture rotation, quality, and grazing records will be tracked here.',
    );
  }

  // ── Paddock card ─────────────────────────────────────────────────────────────

  Widget _paddockWedgeCard(Map<String, dynamic> p) {
    final pre = _n(p['pre_grazing_kg_dm']);
    final post = _n(p['post_grazing_kg_dm']);
    final eaten = pre > 0 && post > 0 ? pre - post : 0.0;
    final growth = _n(p['growth_rate_kg_dm_day']);
    const maxPre = 4000.0;

    final preStatus = pre == 0 ? null : pre >= 2500 && pre <= 3000 ? 'Good' : pre < 2500 ? 'Low' : 'High';
    final preStatusColor = preStatus == 'Good' ? const Color(0xFF166534) : preStatus == 'Low' ? const Color(0xFFDC2626) : const Color(0xFFD97706);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(color: context.successBgColor, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.grass, color: Color(0xFF166534), size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(p['paddock_name'] ?? '',
                style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w700, color: context.textPrimary))),
            if (preStatus != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: preStatusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(preStatus, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: preStatusColor)),
              ),
          ]),
          if (p['allocated_group'] != null && p['allocated_group'].toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                Icon(Icons.group_outlined, size: 13, color: context.textSecondary),
                const SizedBox(width: 4),
                Text('Group: ${p['allocated_group']}',
                    style: TextStyle(fontSize: 12, color: context.textSecondary)),
                const Spacer(),
                Text(_formatDate(p['cover_date']),
                    style: TextStyle(fontSize: 12, color: context.textSecondary)),
              ]),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(_formatDate(p['cover_date']),
                    style: TextStyle(fontSize: 12, color: context.textSecondary)),
              ),
            ),
          const SizedBox(height: 14),
          Tooltip(
            message: 'Target: 2,500–3,000 kg DM/ha',
            child: _coverBar('Pre-grazing', pre, maxPre, const Color(0xFF166534), 'kg DM/ha before grazing'),
          ),
          const SizedBox(height: 8),
          Tooltip(
            message: 'Target: 1,500–1,600 kg DM/ha — do not graze lower',
            child: _coverBar('Post-grazing', post, maxPre, const Color(0xFF86EFAC), 'kg DM/ha after grazing'),
          ),
          const SizedBox(height: 12),
          Row(children: [
            if (eaten > 0) ...[
              Expanded(child: _kpiPill('Consumed', '${eaten.toStringAsFixed(0)} kg DM', 'Amount eaten')),
              const SizedBox(width: 8),
            ],
            if (growth > 0) ...[
              Expanded(child: _kpiPill('Growth', '${growth.toStringAsFixed(1)} kg/day', 'Regrowth rate')),
              const SizedBox(width: 8),
            ],
            if (p['area_ha'] != null)
              Expanded(child: _kpiPill('Area', '${_n(p['area_ha']).toStringAsFixed(1)} ha', 'Paddock size')),
          ]),
        ]),
      ),
    );
  }

  Widget _coverBar(String label, double value, double max, Color color, String hint) {
    final pct = max > 0 ? (value / max).clamp(0.0, 1.0) : 0.0;
    return Row(children: [
      SizedBox(width: 94, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 11, color: context.textSecondary)),
        Text(hint, style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
      ])),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 10,
            backgroundColor: context.borderColor,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 44,
        child: Text(value.toStringAsFixed(0),
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
      ),
    ]);
  }

  Widget _kpiPill(String label, String value, String sub) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(color: context.successBgColor, borderRadius: BorderRadius.circular(8)),
      child: Column(children: [
        const Text('', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF166534))),
        Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF166534))),
        Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        Text(sub, style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
      ]),
    );
  }

  // ── All Readings tab ─────────────────────────────────────────────────────────

  Widget _allReadingsTab(double hp) {
    final covers = _list.items;
    if (_list.isLoading && covers.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF166634)));
    }
    if (covers.isEmpty && _list.hasError) return _buildError();
    if (covers.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.landscape_outlined,
        title: 'No Pasture Records',
        subtitle: 'Pasture rotation, quality, and grazing records will be tracked here.',
      );
    }
    return Column(children: [
      Container(
        color: context.successBgColor,
        padding: EdgeInsets.symmetric(horizontal: hp, vertical: 8),
        child: Row(children: [
          Icon(Icons.touch_app, size: 14, color: context.textSecondary),
          const SizedBox(width: 6),
          Text('Long-press a row to delete it',
              style: TextStyle(fontSize: _rfs(11), color: context.textSecondary)),
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _load,
          color: const Color(0xFF166634),
          child: NotificationListener<ScrollNotification>(
          onNotification: _list.onScroll,
          child: ListView.builder(
          padding: EdgeInsets.fromLTRB(hp, 8, hp, 100),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: covers.length + (_list.hasNext || _list.hasError ? 1 : 0),
          itemBuilder: (_, i) {
            if (i >= covers.length) return _buildListFooter();
            final c = covers[i];
            final pre = _n(c['pre_grazing_kg_dm']);
            final post = _n(c['post_grazing_kg_dm']);
            final preColor = pre >= 2500 && pre <= 3000
                ? const Color(0xFF166534)
                : pre > 0 && pre < 2500 ? const Color(0xFFDC2626) : const Color(0xFFD97706);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: context.borderColor)),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onLongPress: () => _deleteCover(c['id'].toString()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    Container(
                      width: 40, height: 40,
                      decoration: BoxDecoration(color: context.successBgColor, borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.grass, color: Color(0xFF166534), size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c['paddock_name'] ?? '',
                          style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w600, color: context.textPrimary)),
                      const SizedBox(height: 2),
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: preColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6)),
                          child: Text('Pre: ${pre.toStringAsFixed(0)}',
                              style: TextStyle(fontSize: 11, color: preColor, fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 6),
                        Text('Post: ${post.toStringAsFixed(0)} kg DM/ha',
                            style: TextStyle(fontSize: _rfs(11), color: context.textSecondary)),
                      ]),
                    ])),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(_formatDate(c['cover_date']),
                          style: TextStyle(fontSize: _rfs(11), color: context.textSecondary)),
                      if (_n(c['growth_rate_kg_dm_day']) > 0)
                        Text('${_n(c['growth_rate_kg_dm_day']).toStringAsFixed(1)} kg/day',
                            style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF166534),
                                fontWeight: FontWeight.w600)),
                    ]),
                  ]),
                ),
              ),
            );
          },
        ),
        ),
        ),
      ),
    ]);
  }

  // ── Pagination footer / error ───────────────────────────────────────────────

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildListFooter() {
    if (_list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: _list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFF166534)),
            label: const Text('Failed to load more', style: TextStyle(color: Color(0xFF166534))),
          ),
        ),
      );
    }
    // Trigger the next page if the list is shorter than the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _list.loadMore());
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(width: 22, height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF166534))),
      ),
    );
  }

  Widget _buildError() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 8),
          Text('Failed to load readings', style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: _list.retry, child: const Text('Retry')),
        ]),
      );

  // ── Dialogs ──────────────────────────────────────────────────────────────────

  Future<void> _deleteCover(String id) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Reading'),
            content: const Text('Remove this pasture reading? This cannot be undone.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Delete', style: TextStyle(color: Color(0xFFDC2626)))),
            ],
          ),
        ) ??
        false;
    if (ok) {
      await FeedNutritionService.deletePastureCover(id);
      _load();
    }
  }

  void _showAddDialog() {
    final paddockCtrl = TextEditingController();
    final preCtrl = TextEditingController();
    final postCtrl = TextEditingController();
    final growthCtrl = TextEditingController();
    final areaCtrl = TextEditingController();
    String group = '';
    String date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(DateTime.now()));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Log Pasture Reading'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Info
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: context.successBgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Measure grass cover with a plate meter or ruler. '
                  'Enter cover in kg of dry matter per hectare (kg DM/ha).',
                  style: TextStyle(fontSize: 12, color: Color(0xFF166534), height: 1.4),
                ),
              ),
              _tf(paddockCtrl, 'Paddock Name*', hint: 'e.g. North Paddock, Field 3'),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setSt(() {
                      date = DateFormat('yyyy-MM-dd').format(picked);
                      dateCtrl.text = DateFormat('dd/MM/yyyy').format(picked);
                    });
                  }
                },
                child: IgnorePointer(child: _tf(dateCtrl, 'Date of Reading')),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: _tf(preCtrl, 'Pre-grazing', hint: '2500–3000 is ideal', num: true),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _tf(postCtrl, 'Post-grazing', hint: 'Target >1500', num: true),
                ),
              ]),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Row(children: [
                  Expanded(child: Text('Before cows enter\n(kg DM/ha)',
                      style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8)))),
                  SizedBox(width: 8),
                  Expanded(child: Text('After cows leave\n(kg DM/ha)',
                      style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8)))),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: _tf(growthCtrl, 'Growth Rate', hint: '50–80 kg DM/day', num: true),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _tf(areaCtrl, 'Paddock Area', hint: 'in hectares (ha)', num: true),
                ),
              ]),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: group.isEmpty ? null : group,
                decoration: const InputDecoration(
                  labelText: 'Which cow group is grazing here?',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                items: ['', 'Lactating', 'Dry', 'Pregnant', 'Calves', 'All']
                    .map((g) => DropdownMenuItem(value: g, child: Text(g.isEmpty ? 'None / Not allocated' : g)))
                    .toList(),
                onChanged: (v) => setSt(() => group = v ?? ''),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
              onPressed: () async {
                if (paddockCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await FeedNutritionService.addPastureCover({
                  'paddock_name': paddockCtrl.text.trim(),
                  'cover_date': date,
                  'pre_grazing_kg_dm': double.tryParse(preCtrl.text),
                  'post_grazing_kg_dm': double.tryParse(postCtrl.text),
                  'growth_rate_kg_dm_day': double.tryParse(growthCtrl.text),
                  'area_ha': double.tryParse(areaCtrl.text),
                  'allocated_group': group.isEmpty ? null : group,
                });
                _load();
              },
              child: const Text('Save Reading'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tf(TextEditingController c, String label, {bool num = false, String? hint}) {
    return TextField(
      controller: c,
      keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }

  String _formatDate(dynamic d) {
    if (d == null) return '';
    try {
      return DateFormat('dd MMM').format(DateTime.parse(d.toString()));
    } catch (_) {
      return d.toString();
    }
  }
}
