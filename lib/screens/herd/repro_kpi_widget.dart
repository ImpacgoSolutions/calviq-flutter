// lib/screens/herd/repro_kpi_widget.dart
//
// DAIRYPRO — Reproduction KPIs (Slide 4: Reproduction Management)
// 4-card grid showing herd-level reproduction metrics.
// Uses: CowApiService.getReproductionKpis

import 'package:flutter/material.dart';
import '../../services/cow_api_service.dart';
import '../../utils/constants.dart';

class ReproKpiWidget extends StatefulWidget {
  const ReproKpiWidget({super.key});

  @override
  State<ReproKpiWidget> createState() => _ReproKpiWidgetState();
}

class _ReproKpiWidgetState extends State<ReproKpiWidget> {
  Map<String, dynamic>? _kpis;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _kpis = await CowApiService.getReproductionKpis();
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator(color: Color(0xFF166534))),
      );
    }
    if (_error != null || _kpis == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E5E4)),
        ),
        child: Column(children: [
          Text('Could not load KPIs', style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: _load, child: const Text('Retry')),
        ]),
      );
    }

    final conception = _kpis!['conception_rate'];
    final daysOpen = _kpis!['avg_days_open'];
    final servPerConc = _kpis!['services_per_conception'];
    final recentHeats = _kpis!['heats_last_21_days'] ?? _kpis!['recent_heats'];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Text('Reproduction KPIs',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        const Spacer(),
        GestureDetector(
          onTap: _load,
          child: Icon(Icons.refresh, size: 18, color: AppColors.textSecondary),
        ),
      ]),
      const SizedBox(height: 12),
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.6,
        children: [
          _kpiCard(
            'Conception Rate',
            conception != null ? '${_fmt(conception)}%' : '—',
            Icons.trending_up,
            _conceptionColor(conception),
            target: '≥50%',
          ),
          _kpiCard(
            'Avg Days Open',
            daysOpen != null ? '${_fmt(daysOpen)}d' : '—',
            Icons.access_time,
            _daysOpenColor(daysOpen),
            target: '≤120 days',
          ),
          _kpiCard(
            'Services / Conception',
            servPerConc != null ? _fmt(servPerConc) : '—',
            Icons.repeat,
            _spcColor(servPerConc),
            target: '≤2.5',
          ),
          _kpiCard(
            'Heats (21d)',
            recentHeats != null ? '$recentHeats' : '—',
            Icons.whatshot,
            const Color(0xFFEF4444),
            target: null,
          ),
        ],
      ),
    ]);
  }

  Widget _kpiCard(String label, String value, IconData icon, Color color,
      {String? target}) {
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
          Row(children: [
            Container(
              width: 28, height: 28,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, size: 14, color: color),
            ),
            const Spacer(),
            Text(value, style: TextStyle(
              fontSize: 20, fontWeight: FontWeight.w700, color: color)),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
            if (target != null)
              Text('Target: $target', style: const TextStyle(
                fontSize: 10, color: Color(0xFF9CA3AF))),
          ]),
        ],
      ),
    );
  }

  String _fmt(dynamic v) {
    if (v is int) return v.toString();
    if (v is double) return v.toStringAsFixed(1);
    return v?.toString() ?? '—';
  }

  Color _conceptionColor(dynamic v) {
    if (v == null) return const Color(0xFF6B7280);
    final d = v is num ? v.toDouble() : 0.0;
    if (d >= 50) return const Color(0xFF059669);
    if (d >= 35) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }

  Color _daysOpenColor(dynamic v) {
    if (v == null) return const Color(0xFF6B7280);
    final d = v is num ? v.toDouble() : 999;
    if (d <= 120) return const Color(0xFF059669);
    if (d <= 150) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }

  Color _spcColor(dynamic v) {
    if (v == null) return const Color(0xFF6B7280);
    final d = v is num ? v.toDouble() : 999;
    if (d <= 2.0) return const Color(0xFF059669);
    if (d <= 3.0) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }
}