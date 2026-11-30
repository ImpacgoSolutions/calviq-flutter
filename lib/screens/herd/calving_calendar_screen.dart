import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/herd_service.dart';
import '../../services/task_service.dart';
import '../../services/calving_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

// ---------------------------------------------------------------------------
// Data model
// ---------------------------------------------------------------------------

class _CalendarEvent {
  final String type; // 'calving_expected' | 'calving_recorded' | 'task_due'
  final String label;
  final Color color;
  const _CalendarEvent({
    required this.type,
    required this.label,
    required this.color,
  });
}

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

class CalvingCalendarScreen extends StatefulWidget {
  const CalvingCalendarScreen({super.key});

  @override
  State<CalvingCalendarScreen> createState() => _CalvingCalendarScreenState();
}

class _CalvingCalendarScreenState extends State<CalvingCalendarScreen> {
  // ── State ──────────────────────────────────────────────────────────────────

  DateTime _focusedMonth =
      DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedDate;
  Map<DateTime, List<_CalendarEvent>> _events = {};
  bool _loading = true;

  List<Map<String, dynamic>> _dryCows = [];
  List<Map<String, dynamic>> _tasks = [];
  List<Map<String, dynamic>> _calvings = [];

  /// Bumped on every month request so a slow response for a month the user
  /// already left cannot overwrite the events of the visible month.
  int _monthRequest = 0;

  // ── Constants ──────────────────────────────────────────────────────────────

  static const _teal = Color(0xFF059669);
  static const _blue = Color(0xFF2563EB);
  static const _orange = Color(0xFFEA580C);

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ── Data helpers ───────────────────────────────────────────────────────────

  int _daysInMonth(DateTime m) => DateTime(m.year, m.month + 1, 0).day;

  /// 0 = Sunday, …, 6 = Saturday
  int _firstWeekday(DateTime m) => DateTime(m.year, m.month, 1).weekday % 7;

  void _buildEvents() {
    _events = {};

    void addEvent(String? dateStr, _CalendarEvent event) {
      if (dateStr == null) return;
      final d = DateTime.tryParse(dateStr);
      if (d == null) return;
      final key = DateTime.utc(d.year, d.month, d.day);
      _events[key] = [...(_events[key] ?? []), event];
    }

    for (final c in _dryCows) {
      if (c['expected_calving_date'] != null) {
        addEvent(
          c['expected_calving_date'].toString(),
          _CalendarEvent(
            type: 'calving_expected',
            label: 'Expected: ${c['cow_tag']}',
            color: _teal,
          ),
        );
      }
    }

    for (final c in _calvings) {
      if (c['calving_date'] != null) {
        addEvent(
          c['calving_date'].toString(),
          _CalendarEvent(
            type: 'calving_recorded',
            label: 'Calved: ${c['cow_tag']}',
            color: _blue,
          ),
        );
      }
    }

    for (final t in _tasks) {
      if (t['due_date'] != null && t['status'] != 'completed') {
        addEvent(
          t['due_date'].toString(),
          _CalendarEvent(
            type: 'task_due',
            label: t['title']?.toString() ?? 'Task',
            color: _orange,
          ),
        );
      }
    }
  }

  // Tasks and calvings are requested only for the displayed month (server
  // start_date/end_date on due_date / calving_date). The range is padded by
  // one day on each side so a date that the API serialises as the previous /
  // next UTC day still lands in the grid exactly as before.
  // Dry cows: /herd/dry-cows has no date filter and is a small list of
  // not-yet-calved cows, so it is still loaded once in full.
  Future<List<List<Map<String, dynamic>>>> _fetchMonth(DateTime month) {
    final from = DateTime(month.year, month.month, 1)
        .subtract(const Duration(days: 1));
    final to = DateTime(month.year, month.month + 1, 1);
    return Future.wait([
      TaskService.getTasksDueBetween(from, to),
      CalvingService.getCalvingsBetween(from, to),
    ]);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final request = ++_monthRequest;
    final month = _focusedMonth;
    final results = await Future.wait([
      HerdService.getDryCows(),
      _fetchMonth(month),
    ]);
    if (!mounted) return;
    _dryCows = results[0] as List<Map<String, dynamic>>;
    if (request == _monthRequest) {
      final monthData = results[1] as List<List<Map<String, dynamic>>>;
      _tasks = monthData[0];
      _calvings = monthData[1];
    }
    _buildEvents();
    setState(() => _loading = false);
  }

  /// Re-requests tasks/calvings for the newly displayed month. The calendar
  /// stays visible (no full-screen loader) and dots appear when data arrives.
  Future<void> _loadMonth() async {
    final request = ++_monthRequest;
    final month = _focusedMonth;
    final monthData = await _fetchMonth(month);
    if (!mounted || request != _monthRequest) return;
    _tasks = monthData[0];
    _calvings = monthData[1];
    _buildEvents();
    setState(() {});
  }

  void _previousMonth() {
    setState(() {
      _focusedMonth =
          DateTime(_focusedMonth.year, _focusedMonth.month - 1);
      _selectedDate = null;
    });
    _loadMonth();
  }

  void _nextMonth() {
    setState(() {
      _focusedMonth =
          DateTime(_focusedMonth.year, _focusedMonth.month + 1);
      _selectedDate = null;
    });
    _loadMonth();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.cardColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'breeding_calving_calendar'.tr(),
          style: TextStyle(
            color: context.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        iconTheme: IconThemeData(color: context.textPrimary),
        actions: const [],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _teal))
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFF166634),
              child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                _buildMonthNav(),
                const SizedBox(height: 12),
                _buildCalendarCard(),
                const SizedBox(height: 12),
                _buildLegend(),
                if (_selectedDate != null) ...[
                  const SizedBox(height: 12),
                  _buildEventsPanel(),
                ],
                const SizedBox(height: 24),
              ],
            ),
            ),
    );
  }

  // ── Month navigation ───────────────────────────────────────────────────────

  Widget _buildMonthNav() {
    final label = DateFormat('MMMM yyyy').format(_focusedMonth);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded, size: 28),
            color: context.textPrimary,
            splashRadius: 20,
            onPressed: _previousMonth,
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded, size: 28),
            color: context.textPrimary,
            splashRadius: 20,
            onPressed: _nextMonth,
          ),
        ],
      ),
    );
  }

  // ── Calendar card ──────────────────────────────────────────────────────────

  Widget _buildCalendarCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildWeekdayHeaders(),
          const SizedBox(height: 4),
          _buildDayGrid(),
        ],
      ),
    );
  }

  Widget _buildWeekdayHeaders() {
    const labels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    return Row(
      children: List.generate(7, (i) => Expanded(
        child: Center(
          child: Text(
            labels[i],
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: i == 0 || i == 6
                  ? const Color(0xFFEF4444).withValues(alpha: 0.7)
                  : const Color(0xFF9CA3AF),
              letterSpacing: 0.2,
            ),
          ),
        ),
      )),
    );
  }

  Widget _buildDayGrid() {
    final firstWeekday = _firstWeekday(_focusedMonth);
    final daysInMonth = _daysInMonth(_focusedMonth);
    // Round up to complete week rows
    final totalCells = ((firstWeekday + daysInMonth) / 7).ceil() * 7;

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        childAspectRatio: 1.0,
        mainAxisSpacing: 2,
        crossAxisSpacing: 0,
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: totalCells,
      itemBuilder: (_, index) {
        if (index < firstWeekday || index >= firstWeekday + daysInMonth) {
          return const SizedBox.shrink();
        }
        final day = index - firstWeekday + 1;
        return _buildDayCell(day);
      },
    );
  }

  Widget _buildDayCell(int day) {
    final date = DateTime.utc(_focusedMonth.year, _focusedMonth.month, day);
    final dayEvents = _events[date] ?? [];

    final now = DateTime.now();
    final isToday = date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
    final isSelected = _selectedDate != null &&
        _selectedDate!.year == date.year &&
        _selectedDate!.month == date.month &&
        _selectedDate!.day == date.day;
    final isWeekend = date.weekday == DateTime.sunday || date.weekday == DateTime.saturday;

    // Collect unique event type colors (up to 3 dots)
    final dotColors = <Color>[];
    final seenTypes = <String>{};
    for (final e in dayEvents) {
      if (!seenTypes.contains(e.type)) {
        seenTypes.add(e.type);
        dotColors.add(e.color);
        if (dotColors.length == 3) break;
      }
    }

    Color circleBg;
    Color numColor;
    bool hasRing = false;

    if (isSelected) {
      circleBg = _blue;
      numColor = Colors.white;
    } else if (isToday) {
      circleBg = _teal;
      numColor = Colors.white;
    } else if (dayEvents.isNotEmpty) {
      circleBg = dayEvents.first.color.withValues(alpha: 0.12);
      numColor = isWeekend ? const Color(0xFFEF4444) : context.textPrimary;
      hasRing = true;
    } else {
      circleBg = Colors.transparent;
      numColor = isWeekend ? const Color(0xFFEF4444).withValues(alpha: 0.6) : context.textPrimary;
    }

    return GestureDetector(
      onTap: () => setState(() {
        _selectedDate = isSelected ? null : date;
      }),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: circleBg,
          shape: BoxShape.circle,
          border: hasRing && !isSelected && !isToday
              ? Border.all(color: dayEvents.first.color.withValues(alpha: 0.4), width: 1.2)
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$day',
              style: TextStyle(
                fontSize: 13,
                fontWeight: isToday || isSelected || dayEvents.isNotEmpty
                    ? FontWeight.w700
                    : FontWeight.w400,
                color: numColor,
                height: 1,
              ),
            ),
            if (dotColors.isNotEmpty) ...[
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: dotColors.map((c) => Container(
                  width: 4,
                  height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 0.8),
                  decoration: BoxDecoration(
                    color: isSelected || isToday ? Colors.white.withValues(alpha: 0.9) : c,
                    shape: BoxShape.circle,
                  ),
                )).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Legend ─────────────────────────────────────────────────────────────────

  Widget _buildLegend() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: const [
          _LegendChip(color: _teal, label: 'Expected Calving'),
          _LegendChip(color: _blue, label: 'Calved'),
          _LegendChip(color: _orange, label: 'Task Due'),
        ],
      ),
    );
  }

  // ── Events panel ───────────────────────────────────────────────────────────

  Widget _buildEventsPanel() {
    final date = _selectedDate!;
    final key = DateTime.utc(date.year, date.month, date.day);
    final dayEvents = _events[key] ?? [];
    final formatted = DateFormat('EEEE, d MMMM yyyy').format(date);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Events for $formatted',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: context.dividerColor),
          if (dayEvents.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No events on this day',
                  style: TextStyle(
                    fontSize: 14,
                    color: context.textSecondary,
                  ),
                ),
              ),
            )
          else
            ...dayEvents.map((e) => _buildEventTile(e)),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildEventTile(_CalendarEvent event) {
    String badgeLabel;
    switch (event.type) {
      case 'calving_expected':
        badgeLabel = 'Expected Calving';
        break;
      case 'calving_recorded':
        badgeLabel = 'Calved';
        break;
      case 'task_due':
        badgeLabel = 'Task Due';
        break;
      default:
        badgeLabel = event.type;
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: event.color, width: 4),
        ),
        color: event.color.withValues(alpha: 0.06),
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              event.label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: context.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: event.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              badgeLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: event.color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Legend chip helper widget
// ---------------------------------------------------------------------------

class _LegendChip extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendChip({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: context.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
