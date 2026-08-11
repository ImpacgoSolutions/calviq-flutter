import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/milk_service.dart';
import '../../services/auth/api_client.dart';

class LactationCurveScreen extends StatefulWidget {
  const LactationCurveScreen({super.key});
  @override
  State<LactationCurveScreen> createState() => _LactationCurveScreenState();
}

class _LactationCurveScreenState extends State<LactationCurveScreen> {
  List<Map<String, dynamic>> _cows = [];
  String _selectedCowId = '';
  bool _loadingCows = true;
  bool _loadingCurve = false;
  Map<String, dynamic> _curveData = {};

  @override
  void initState() {
    super.initState();
    _loadCows();
  }

  Future<void> _loadCows() async {
    try {
      final r = await ApiClient.get('/cows?status=Lactating');
      List data = [];
      if (r is List) data = r;
      else if (r is Map) data = r['cows'] ?? r['data'] ?? [];
      setState(() {
        _cows = List<Map<String, dynamic>>.from(data);
        _loadingCows = false;
      });
      if (_cows.isNotEmpty) _selectCow(_cows.first['id'].toString(), _cows.first['tag_number'] ?? '');
    } catch (_) {
      if (mounted) setState(() => _loadingCows = false);
    }
  }

  void _selectCow(String id, String tag) {
    setState(() { _selectedCowId = id; });
    _loadCurve(id);
  }

  Future<void> _loadCurve(String cowId) async {
    setState(() => _loadingCurve = true);
    final data = await MilkService.getLactationCurve(cowId);
    if (mounted) setState(() { _curveData = data; _loadingCurve = false; });
  }

  List<FlSpot> get _actualSpots {
    final actual = _curveData['actual'] as List? ?? [];
    return actual
        .where((p) => p['dim'] != null && (p['actual'] ?? 0) > 0)
        .map((p) => FlSpot(
              (p['dim'] as num).toDouble(),
              (p['actual'] as num).toDouble(),
            ))
        .toList();
  }

  List<FlSpot> get _expectedSpots {
    final curve = _curveData['curve'] as List? ?? [];
    return curve
        .where((p) => p['dim'] != null)
        .map((p) => FlSpot(
              (p['dim'] as num).toDouble(),
              (p['expected'] as num).toDouble(),
            ))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(child: Column(children: [
        _appBar(),
        const Divider(height: 1),
        Expanded(child: _loadingCows
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF7C3AED)))
          : ListView(padding: const EdgeInsets.all(16), children: [
              _cowDropdown(),
              const SizedBox(height: 16),
              if (_loadingCurve)
                const Center(child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(color: Color(0xFF7C3AED)),
                ))
              else if (_selectedCowId.isNotEmpty) ...[
                _infoCards(),
                const SizedBox(height: 16),
                _chart(),
                const SizedBox(height: 16),
                _legend(),
              ],
            ])),
      ])),
    );
  }

  Widget _appBar() => Container(
    color: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(children: [
      SizedBox(width: 44, height: 44, child: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero,
      )),
      const Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Lactation Curve', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        Text('Actual vs Wood\'s Model', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
      ]))),
      const SizedBox(width: 44),
    ]),
  );

  Widget _cowDropdown() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFFE5E7EB)),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: _selectedCowId.isEmpty ? null : _selectedCowId,
        isExpanded: true,
        hint: const Text('Select cow', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 14)),
        items: _cows.map<DropdownMenuItem<String>>((c) => DropdownMenuItem(
          value: c['id'].toString(),
          child: Text('${c['tag_number']} — ${c['breed'] ?? ''}',
            style: const TextStyle(fontSize: 14), overflow: TextOverflow.ellipsis),
        )).toList(),
        onChanged: (v) {
          if (v == null) return;
          final c = _cows.firstWhere((x) => x['id'].toString() == v, orElse: () => {});
          _selectCow(v, c['tag_number']?.toString() ?? '');
        },
        icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF6B7280)),
        dropdownColor: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
    ),
  );

  Widget _infoCards() {
    final actual = _curveData['actual'] as List? ?? [];
    final calvingDate = _curveData['calvingDate']?.toString() ?? '—';
    final lactN = _curveData['lactationCount']?.toString() ?? '—';
    final peakActual = actual.isEmpty ? 0.0 :
        actual.fold<double>(0, (m, p) => (p['actual'] as num? ?? 0) > m ? (p['actual'] as num).toDouble() : m);
    return Row(children: [
      _infoTile('Calving Date', calvingDate.length >= 10 ? calvingDate.substring(0,10) : calvingDate, Icons.event),
      const SizedBox(width: 10),
      _infoTile('Lactation #', lactN, Icons.repeat),
      const SizedBox(width: 10),
      _infoTile('Peak Actual', '${peakActual.toStringAsFixed(1)} L', Icons.trending_up),
    ]);
  }

  Widget _infoTile(String label, String value, IconData icon) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(children: [
        Icon(icon, size: 18, color: const Color(0xFF7C3AED)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF64748B))),
      ]),
    ),
  );

  Widget _chart() {
    final actual   = _actualSpots;
    final expected = _expectedSpots;
    if (expected.isEmpty) {
      return const Center(child: Text('No data available', style: TextStyle(color: Color(0xFF64748B))));
    }
    return Container(
      height: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: LineChart(LineChartData(
        minX: 0, maxX: 305, minY: 0,
        gridData: FlGridData(
          show: true,
          getDrawingHorizontalLine: (_) => FlLine(color: const Color(0xFFF1F5F9), strokeWidth: 1),
          getDrawingVerticalLine: (_) => FlLine(color: const Color(0xFFF1F5F9), strokeWidth: 1),
        ),
        borderData: FlBorderData(
          show: true,
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(
            showTitles: true, reservedSize: 32,
            getTitlesWidget: (v, _) => Text('${v.toInt()}L', style: const TextStyle(fontSize: 9, color: Color(0xFF6B7280))),
          )),
          bottomTitles: AxisTitles(sideTitles: SideTitles(
            showTitles: true, reservedSize: 22, interval: 60,
            getTitlesWidget: (v, _) => Text('${v.toInt()}d', style: const TextStyle(fontSize: 9, color: Color(0xFF6B7280))),
          )),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        lineBarsData: [
          // Wood's expected curve
          LineChartBarData(
            spots: expected,
            isCurved: true,
            color: const Color(0xFF7C3AED),
            barWidth: 2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: const Color(0xFF7C3AED).withOpacity(0.05),
            ),
          ),
          // Actual daily yield
          if (actual.isNotEmpty)
            LineChartBarData(
              spots: actual,
              isCurved: false,
              color: const Color(0xFF15803D),
              barWidth: 0,
              dotData: FlDotData(
                show: true,
                getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                  radius: 3,
                  color: const Color(0xFF15803D),
                  strokeWidth: 1,
                  strokeColor: Colors.white,
                ),
              ),
            ),
        ],
      )),
    );
  }

  Widget _legend() => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
    _legendItem(const Color(0xFF7C3AED), 'Wood\'s Expected'),
    const SizedBox(width: 20),
    _legendItem(const Color(0xFF15803D), 'Actual Yield'),
  ]);

  Widget _legendItem(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 16, height: 3, color: c, margin: const EdgeInsets.only(right: 6)),
    Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF374151))),
  ]);
}
