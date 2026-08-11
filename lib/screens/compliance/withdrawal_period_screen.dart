import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/compliance_service.dart';

class WithdrawalPeriodScreen extends StatefulWidget {
  const WithdrawalPeriodScreen({super.key});
  @override
  State<WithdrawalPeriodScreen> createState() => _WithdrawalPeriodScreenState();
}

class _WithdrawalPeriodScreenState extends State<WithdrawalPeriodScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await ComplianceService.getWithdrawals();
    if (!mounted) return;
    setState(() { _items = data; _loading = false; });
  }

  int _daysRemaining(dynamic endsAt) {
    if (endsAt == null) return 0;
    try {
      final end = DateTime.parse(endsAt.toString());
      final now = DateTime.now();
      return end.difference(DateTime(now.year, now.month, now.day)).inDays;
    } catch (_) { return 0; }
  }

  @override
  Widget build(BuildContext context) {
    final urgent = _items.where((i) => _daysRemaining(i['withdrawal_ends_at']) <= 2).length;
    final warning = _items.where((i) {
      final d = _daysRemaining(i['withdrawal_ends_at']);
      return d >= 3 && d <= 5;
    }).length;
    final safe = _items.where((i) => _daysRemaining(i['withdrawal_ends_at']) > 5).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Withdrawal Periods',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFFDC2626)),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFDC2626)))
          : RefreshIndicator(
              color: const Color(0xFFDC2626),
              onRefresh: _load,
              child: _items.isEmpty
                  ? _emptyState()
                  : Column(children: [
                      // Summary strip
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(children: [
                          _chip('Urgent', urgent, const Color(0xFFDC2626), const Color(0xFFFEE2E2)),
                          const SizedBox(width: 8),
                          _chip('Warning', warning, const Color(0xFFD97706), const Color(0xFFFEF3C7)),
                          const SizedBox(width: 8),
                          _chip('Safe', safe, const Color(0xFF16A34A), const Color(0xFFDCFCE7)),
                        ]),
                      ),
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _items.length,
                          itemBuilder: (_, i) => _card(_items[i]),
                        ),
                      ),
                    ]),
            ),
    );
  }

  Widget _chip(String label, int count, Color color, Color bg) {
    return Expanded(child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Text('$count', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
      ]),
    ));
  }

  Widget _card(Map<String, dynamic> item) {
    final days = _daysRemaining(item['withdrawal_ends_at']);
    final Color urgencyColor;
    final Color urgencyBg;
    final String urgencyLabel;
    if (days <= 0) {
      urgencyColor = const Color(0xFFDC2626);
      urgencyBg = const Color(0xFFFEE2E2);
      urgencyLabel = 'EXPIRED';
    } else if (days <= 2) {
      urgencyColor = const Color(0xFFDC2626);
      urgencyBg = const Color(0xFFFEE2E2);
      urgencyLabel = '$days day${days == 1 ? '' : 's'} left';
    } else if (days <= 5) {
      urgencyColor = const Color(0xFFD97706);
      urgencyBg = const Color(0xFFFEF3C7);
      urgencyLabel = '$days days left';
    } else {
      urgencyColor = const Color(0xFF16A34A);
      urgencyBg = const Color(0xFFDCFCE7);
      urgencyLabel = '$days days left';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: urgencyColor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: urgencyBg, borderRadius: BorderRadius.circular(8)),
              child: Icon(Icons.no_drinks_outlined, color: urgencyColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Cow #${item['cow_tag'] ?? 'Unknown'}',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
              if (item['diagnosis'] != null && item['diagnosis'].toString().isNotEmpty)
                Text(item['diagnosis'].toString(),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            ])),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: urgencyBg, borderRadius: BorderRadius.circular(20)),
              child: Text(urgencyLabel,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: urgencyColor)),
            ),
          ]),
          const Divider(height: 18, color: Color(0xFFE2E8F0)),
          Row(children: [
            Flexible(child: _infoChip(Icons.medication_outlined, item['medication_name']?.toString() ?? 'Unknown med')),
            const SizedBox(width: 10),
            Flexible(child: _infoChip(Icons.calendar_today_outlined, _fmtDate(item['withdrawal_ends_at']))),
          ]),
          if (item['vet_name'] != null && item['vet_name'].toString().isNotEmpty) ...[
            const SizedBox(height: 6),
            _infoChip(Icons.person_outline, 'Vet: ${item['vet_name']}'),
          ],
        ]),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 14, color: const Color(0xFF64748B)),
      const SizedBox(width: 4),
      Flexible(child: Text(label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
    ]);
  }

  Widget _emptyState() {
    return Center(child: ListView(
      shrinkWrap: true,
      children: [
        Center(child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 80, height: 80,
              decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(40)),
              child: const Icon(Icons.check_circle_outline, size: 40, color: Color(0xFF16A34A)),
            ),
            const SizedBox(height: 20),
            const Text('No Active Withdrawals',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
            const SizedBox(height: 8),
            const Text(
              'All cows are currently cleared for milk collection. '
              'Withdrawal periods are automatically added when you record treatments.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.5),
            ),
          ]),
        )),
      ],
    ));
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString(); }
  }
}
