import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/attendance_service.dart';
import '../../services/auth/auth_service.dart';
import '../../controllers/staff_controller.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  DateTime _selectedDate = DateTime.now();
  bool _loading = true;
  bool _marking = false;

  // Logged-in user context — loaded once on init
  bool _isAdmin = false;
  String? _loggedInUserId;
  String? _loggedInUsername;

  /// Each item: { id, name, role, attendance: Map?{status, notes, ...} }
  List<Map<String, dynamic>> _staffList = [];

  String get _dateStr => DateFormat('yyyy-MM-dd').format(_selectedDate);

  String get _displayDate =>
      DateFormat('EEEE, dd MMM yyyy').format(_selectedDate);

  bool get _isToday {
    final now = DateTime.now();
    return _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
  }

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    // Load logged-in user identity before building the staff list
    final results = await Future.wait([
      AuthService.isAdmin(),
      AuthService.getUserId(),
      AuthService.getUsername(),
    ]);
    if (!mounted) return;
    _isAdmin        = results[0] as bool;
    _loggedInUserId = results[1] as String?;
    _loggedInUsername = results[2] as String?;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // Load staff list and attendance for the selected date in parallel
      final results = await Future.wait([
        StaffController.getStaffMembers(),
        AttendanceService.getAttendance(date: _dateStr),
      ]);
      if (!mounted) return;

      final staffMembers = results[0] as dynamic;
      final attendanceResp = results[1] as Map<String, dynamic>;

      // Build a map of staffId -> attendance record
      final attendanceList = attendanceResp['data'];
      final Map<String, Map<String, dynamic>> attendanceMap = {};
      if (attendanceList is List) {
        for (final record in attendanceList) {
          if (record is Map<String, dynamic>) {
            final sid = record['staff_id']?.toString() ?? '';
            if (sid.isNotEmpty) {
              attendanceMap[sid] = Map<String, dynamic>.from(record);
            }
          }
        }
      }

      final List<Map<String, dynamic>> allMerged = [];
      for (final member in staffMembers) {
        final id = member.id;
        allMerged.add({
          'id': id,
          'name': member.username,
          'role': member.role,
          'attendance': attendanceMap[id],
        });
      }

      // Staff users can only see and mark their own attendance.
      // Admin users see the full list.
      List<Map<String, dynamic>> visible = allMerged;
      if (!_isAdmin && _loggedInUserId != null) {
        visible = allMerged
            .where((m) => m['id']?.toString() == _loggedInUserId)
            .toList();
        // Fallback: if own record not in list (e.g. user not in staff table yet),
        // show a placeholder so they can still mark themselves.
        if (visible.isEmpty) {
          visible = [{
            'id': _loggedInUserId,
            'name': _loggedInUsername ?? 'You',
            'role': 'staff',
            'attendance': attendanceMap[_loggedInUserId],
          }];
        }
      }

      setState(() {
        _staffList = visible;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _markStatus(Map<String, dynamic> staff, String status) async {
    setState(() => _marking = true);
    try {
      await AttendanceService.markAttendance(
        staffId: staff['id'].toString(),
        staffName: staff['name'].toString(),
        date: _dateStr,
        status: status,
      );
    } catch (_) {}
    if (!mounted) return;
    setState(() => _marking = false);
    await _load();
  }

  Future<void> _markAllPresent() async {
    final unmarked = _staffList
        .where((s) => s['attendance'] == null)
        .toList();
    if (unmarked.isEmpty) return;

    setState(() => _marking = true);
    for (final staff in unmarked) {
      try {
        await AttendanceService.markAttendance(
          staffId: staff['id'].toString(),
          staffName: staff['name'].toString(),
          date: _dateStr,
          status: 'present',
        );
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _marking = false);
    await _load();
  }

  void _changeDate(int days) {
    final newDate = _selectedDate.add(Duration(days: days));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (newDate.isAfter(today)) return;
    setState(() => _selectedDate = newDate);
    _load();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(primary: Color(0xFF0891B2)),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
      _load();
    }
  }

  // --- Summary counts ---
  int get _presentCount => _staffList
      .where((s) => s['attendance']?['status'] == 'present')
      .length;
  int get _absentCount => _staffList
      .where((s) => s['attendance']?['status'] == 'absent')
      .length;
  int get _lateCount => _staffList
      .where((s) => s['attendance']?['status'] == 'late')
      .length;
  int get _unmarkedCount =>
      _staffList.where((s) => s['attendance'] == null).length;

  bool get _hasUnmarked => _unmarkedCount > 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Staff Attendance',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF0891B2)),
            onPressed: _load,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildDateNav(),
          const SizedBox(height: 4),
          if (!_loading) _buildSummaryStrip(),
          if (!_loading && _hasUnmarked) _buildMarkAllButton(),
          const SizedBox(height: 4),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF0891B2),
                    ),
                  )
                : _staffList.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        color: const Color(0xFF0891B2),
                        onRefresh: _load,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: _staffList.length,
                          itemBuilder: (_, i) => _buildStaffCard(_staffList[i]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateNav() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, color: Color(0xFF1E293B)),
            onPressed: () => _changeDate(-1),
            splashRadius: 20,
          ),
          Expanded(
            child: GestureDetector(
              onTap: _pickDate,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _displayDate,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: Color(0xFF0891B2),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.chevron_right,
              color: _isToday
                  ? const Color(0xFFCBD5E1)
                  : const Color(0xFF1E293B),
            ),
            onPressed: _isToday ? null : () => _changeDate(1),
            splashRadius: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryStrip() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _summaryChip(
            label: 'Present',
            count: _presentCount,
            color: const Color(0xFF16A34A),
            bg: const Color(0xFFDCFCE7),
          ),
          _summaryChip(
            label: 'Absent',
            count: _absentCount,
            color: const Color(0xFFDC2626),
            bg: const Color(0xFFFEE2E2),
          ),
          _summaryChip(
            label: 'Late',
            count: _lateCount,
            color: const Color(0xFFD97706),
            bg: const Color(0xFFFEF3C7),
          ),
          _summaryChip(
            label: 'Total',
            count: _staffList.length,
            color: const Color(0xFF0891B2),
            bg: const Color(0xFFE0F2FE),
          ),
        ],
      ),
    );
  }

  Widget _summaryChip({
    required String label,
    required int count,
    required Color color,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMarkAllButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _marking ? null : _markAllPresent,
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF16A34A),
            side: const BorderSide(color: Color(0xFF16A34A)),
            padding: const EdgeInsets.symmetric(vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: _marking
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF16A34A),
                  ),
                )
              : const Icon(Icons.check_circle_outline, size: 18),
          label: Text(
            _marking
                ? 'Marking...'
                : 'Mark All Present ($_unmarkedCount unmarked)',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStaffCard(Map<String, dynamic> staff) {
    final name = staff['name']?.toString() ?? 'Staff';
    final role = staff['role']?.toString() ?? 'staff';
    final attendance = staff['attendance'] as Map<String, dynamic>?;
    final currentStatus = attendance?['status']?.toString();

    // Avatar color based on name hash
    final avatarColors = [
      const Color(0xFF0891B2),
      const Color(0xFF7C3AED),
      const Color(0xFF16A34A),
      const Color(0xFFD97706),
      const Color(0xFFDC2626),
      const Color(0xFF2563EB),
    ];
    final colorIndex = name.isNotEmpty ? name.codeUnitAt(0) % avatarColors.length : 0;
    final avatarColor = avatarColors[colorIndex];
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    const statuses = ['present', 'absent', 'late', 'half_day'];
    final statusLabels = ['Present', 'Absent', 'Late', 'Half Day'];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Avatar
            CircleAvatar(
              radius: 22,
              backgroundColor: avatarColor.withValues(alpha: 0.15),
              child: Text(
                initial,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: avatarColor,
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Name + role + chips
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _roleLabel(role),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(statuses.length, (i) {
                      final s = statuses[i];
                      final label = statusLabels[i];
                      final isSelected = currentStatus == s;
                      final fg = AttendanceService.statusColor(s);
                      final bg = AttendanceService.statusBg(s);

                      return GestureDetector(
                        onTap: _marking
                            ? null
                            : () => _markStatus(staff, s),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? bg : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isSelected
                                  ? fg
                                  : const Color(0xFFCBD5E1),
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? fg
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(
                Icons.people_outline,
                size: 40,
                color: Color(0xFF0891B2),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No staff found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add staff in User Management',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'Admin';
      case 'manager':
        return 'Manager';
      case 'vet':
        return 'Veterinarian';
      case 'staff':
        return 'Staff';
      default:
        return role.isNotEmpty
            ? role[0].toUpperCase() + role.substring(1)
            : 'Staff';
    }
  }
}
