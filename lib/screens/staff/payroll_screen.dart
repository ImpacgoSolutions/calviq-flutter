import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:calviq/services/lookup_service.dart';
import '../../services/payroll_service.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class PayrollScreen extends StatefulWidget {
  const PayrollScreen({super.key});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  static const Color _teal = Color(0xFF0891B2);

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  List<Map<String, dynamic>> _staff = [];
  bool _loading = false;
  bool _generating = false;

  String get _monthStr => DateFormat('yyyy-MM').format(_selectedMonth);
  String get _monthLabel => DateFormat('MMMM yyyy').format(_selectedMonth);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await PayrollService.getPayroll(month: _monthStr);
    if (!mounted) return;
    setState(() {
      _staff = data;
      _loading = false;
    });
  }

  void _prevMonth() {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
    });
    _load();
  }

  void _nextMonth() {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
    });
    _load();
  }

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1, 12),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: 'Select Month',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: _teal,
              onPrimary: Colors.white,
              surface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null) return;
    if (!mounted) return;
    setState(() {
      _selectedMonth = DateTime(picked.year, picked.month);
    });
    _load();
  }

  Future<void> _generatePayroll() async {
    setState(() => _generating = true);
    try {
      await LookupService.generatePayroll(_monthStr);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Payroll generated for $_monthLabel. Review and adjust as needed.'),
          backgroundColor: const Color(0xFF16A34A),
        ),
      );
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to generate payroll: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _generating = false);
      }
    }
  }

  void _export() {
    final lines = <String>['Staff Payroll - $_monthLabel', '=' * 40];
    for (final s in _staff) {
      lines.add('${s['staff_name']} (${s['role']})');
      lines.add('  Present: ${s['days_worked']} | Absent: ${s['days_absent']}');
      lines.add('  Net Pay: ₹${s['net_pay']}');
      lines.add('');
    }
    Share.share(lines.join('\n'), subject: 'Payroll $_monthLabel');
  }

  int get _totalStaff => _staff.length;

  double get _totalPayable {
    double total = 0;
    for (final s in _staff) {
      total += (s['net_pay'] as num? ?? 0).toDouble();
    }
    return total;
  }

  double get _avgPresentDays {
    if (_staff.isEmpty) return 0;
    double total = 0;
    for (final s in _staff) {
      total += (s['days_worked'] as num? ?? 0).toDouble();
    }
    return total / _staff.length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Staff Payroll',
          style: TextStyle(
            color: context.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        iconTheme: IconThemeData(color: context.textPrimary),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share_outlined, color: _teal),
            tooltip: 'Export as Text',
            onPressed: _staff.isEmpty ? null : _export,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildMonthSelector(),
          _buildGenerateSection(),
          if (!_loading && _staff.isNotEmpty) _buildSummaryStrip(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _teal))
                : _staff.isEmpty
                    ? const EmptyStateWidget(
                        icon: Icons.payments_outlined,
                        title: 'No Payroll Records',
                        subtitle: 'Staff salary and payment records will appear here. Add staff members to get started.',
                      )
                    : _buildStaffList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthSelector() {
    return Container(
      color: context.surfaceColor,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded),
            color: _teal,
            onPressed: _prevMonth,
            splashRadius: 22,
          ),
          GestureDetector(
            onTap: _pickMonth,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              decoration: BoxDecoration(
                color: _teal.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.calendar_month_outlined, size: 16, color: _teal),
                  const SizedBox(width: 6),
                  Text(
                    _monthLabel,
                    style: const TextStyle(
                      color: _teal,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded),
            color: _teal,
            onPressed: _nextMonth,
            splashRadius: 22,
          ),
        ],
      ),
    );
  }

  Widget _buildGenerateSection() {
    return Container(
      color: context.surfaceColor,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _generating
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: CircularProgressIndicator(color: Color(0xFF16A34A)),
                  ),
                )
              : ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _generatePayroll,
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: const Text(
                    'Auto-Generate',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
          const SizedBox(height: 6),
          Text(
            'Auto-fills days present/absent from attendance records. You can edit individual entries after generation.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: context.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryStrip() {
    final fmt = NumberFormat('#,##0', 'en_IN');
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_teal, Color(0xFF0E7490)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: _teal.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          _summaryItem(
            icon: Icons.people_alt_outlined,
            label: 'Total Staff',
            value: '$_totalStaff',
          ),
          _summaryDivider(),
          _summaryItem(
            icon: Icons.currency_rupee_rounded,
            label: 'Total Payable',
            value: '₹${fmt.format(_totalPayable)}',
          ),
          _summaryDivider(),
          _summaryItem(
            icon: Icons.today_outlined,
            label: 'Avg Present',
            value: _avgPresentDays.toStringAsFixed(1),
          ),
        ],
      ),
    );
  }

  Widget _summaryItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.85), size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryDivider() {
    return Container(
      width: 1,
      height: 40,
      color: Colors.white.withValues(alpha: 0.25),
    );
  }

  Widget _buildStaffList() {
    return RefreshIndicator(
      onRefresh: _load,
      color: const Color(0xFF166634),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: _staff.length,
        itemBuilder: (context, index) => _buildPayrollCard(_staff[index]),
      ),
    );
  }

  Widget _buildPayrollCard(Map<String, dynamic> s) {
    final name = s['staff_name'] as String? ?? 'Unknown';
    final role = s['role'] as String? ?? '';
    final monthlySalary = (s['base_salary'] as num? ?? 0).toDouble();
    final presentDays = (s['days_worked'] as num? ?? 0).toInt();
    final absentDays = (s['days_absent'] as num? ?? 0).toInt();
    final netPay = (s['net_pay'] as num? ?? 0).toDouble();
    final deduction = (s['deductions'] as num? ?? 0).toDouble();

    final totalDays = presentDays + absentDays;
    final attendanceRate = totalDays > 0
        ? (presentDays / totalDays).clamp(0.0, 1.0)
        : 0.0;

    final fmt = NumberFormat('#,##0', 'en_IN');
    final fmtSal = NumberFormat('#,##0.##', 'en_IN');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: _teal.withValues(alpha: 0.12),
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(
                      color: _teal,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: context.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        role,
                        style: TextStyle(
                          color: context.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${fmt.format(netPay)}',
                      style: const TextStyle(
                        color: _teal,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      'Net Pay',
                      style: TextStyle(
                        color: context.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildAttendanceRow(presentDays, 0, 0, absentDays),
            const SizedBox(height: 10),
            _buildAttendanceBar(attendanceRate),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Salary: ₹${fmtSal.format(monthlySalary)}/month',
                  style: TextStyle(
                    color: context.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (deduction > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: context.errorBgColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '-₹${fmt.format(deduction)} for $absentDays absent',
                      style: const TextStyle(
                        color: Color(0xFFDC2626),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceRow(
      int present, int late, int half, int absent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _attendancePill(
              label: 'Present', value: present, color: const Color(0xFF16A34A)),
          _attendanceSep(),
          _attendancePill(
              label: 'Late', value: late, color: const Color(0xFFD97706)),
          _attendanceSep(),
          _attendancePill(
              label: 'Half', value: half, color: const Color(0xFF7C3AED)),
          _attendanceSep(),
          _attendancePill(
              label: 'Absent', value: absent, color: const Color(0xFFDC2626)),
        ],
      ),
    );
  }

  Widget _attendancePill({
    required String label,
    required int value,
    required Color color,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$value',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: context.textSecondary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _attendanceSep() {
    return Container(
      width: 1,
      height: 28,
      color: context.borderColor,
    );
  }

  Widget _buildAttendanceBar(double rate) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Attendance Rate',
              style: TextStyle(
                color: context.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              '${(rate * 100).toStringAsFixed(1)}%',
              style: TextStyle(
                color: _barColor(rate),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: rate,
            minHeight: 6,
            backgroundColor: context.borderColor,
            valueColor: AlwaysStoppedAnimation<Color>(_barColor(rate)),
          ),
        ),
      ],
    );
  }

  Color _barColor(double rate) {
    if (rate >= 0.85) return const Color(0xFF16A34A);
    if (rate >= 0.65) return const Color(0xFFD97706);
    return const Color(0xFFDC2626);
  }

}
