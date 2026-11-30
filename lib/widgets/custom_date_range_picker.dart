import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Shows a custom bottom-sheet date-range picker.
/// Returns [DateTimeRange] on confirm, or null if dismissed.
Future<DateTimeRange?> showCustomDateRangePicker(
  BuildContext context, {
  DateTime? initialStart,
  DateTime? initialEnd,
  Color accentColor = const Color(0xFF1D4ED8),
}) {
  return showModalBottomSheet<DateTimeRange>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => _DateRangeSheet(
      initialStart: initialStart,
      initialEnd: initialEnd,
      accentColor: accentColor,
    ),
  );
}

// ──────────────────────────────────────────────────────────────────────────────

class _DateRangeSheet extends StatefulWidget {
  final DateTime? initialStart;
  final DateTime? initialEnd;
  final Color accentColor;
  const _DateRangeSheet({this.initialStart, this.initialEnd, required this.accentColor});
  @override
  State<_DateRangeSheet> createState() => _DateRangeSheetState();
}

class _DateRangeSheetState extends State<_DateRangeSheet> {
  DateTime? _start;
  DateTime? _end;
  late DateTime _viewMonth;

  static final _monthFmt = DateFormat('MMMM yyyy');
  static final _dayFmt   = DateFormat('dd MMM yyyy');
  static const _weekDays = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

  @override
  void initState() {
    super.initState();
    _start = widget.initialStart != null ? _strip(widget.initialStart!) : null;
    _end   = widget.initialEnd   != null ? _strip(widget.initialEnd!)   : null;
    final anchor = _end ?? DateTime.now();
    _viewMonth = DateTime(anchor.year, anchor.month);
  }

  DateTime _strip(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime get _today => _strip(DateTime.now());

  void _tap(DateTime day) {
    if (day.isAfter(_today)) return;
    setState(() {
      if (_start == null || (_start != null && _end != null)) {
        _start = day; _end = null;
      } else {
        if (day.isBefore(_start!)) { _end = _start; _start = day; }
        else if (day == _start!)   { _start = null; _end = null; }
        else                        { _end = day; }
      }
    });
  }

  void _applyPreset(DateTime s, DateTime e) =>
      setState(() { _start = _strip(s); _end = _strip(e); });

  bool _inRange(DateTime d) =>
      _start != null && _end != null && d.isAfter(_start!) && d.isBefore(_end!);
  bool _isStart(DateTime d) => _start != null && d == _start;
  bool _isEnd(DateTime d)   => _end   != null && d == _end;

  // ─────────────────────────────────────────────── Build ────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final bg      = isDark ? const Color(0xFF1A2332) : Colors.white;
    final surface = isDark ? const Color(0xFF243044) : const Color(0xFFF8FAFC);
    final primary = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondary= isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final accent  = widget.accentColor;
    final rangeColor = accent.withOpacity(isDark ? 0.22 : 0.12);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 40, offset: const Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Drag handle ──────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                      color: secondary.withOpacity(0.35),
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),

              // ── Header ───────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
                child: Row(children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Select Date Range',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: primary)),
                    const SizedBox(height: 2),
                    Text('Tap to pick start, then end date',
                        style: TextStyle(fontSize: 12, color: secondary)),
                  ]),
                  const Spacer(),
                  if (_start != null)
                    TextButton(
                      onPressed: () => setState(() { _start = null; _end = null; }),
                      child: Text('Clear', style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                ]),
              ),

              const SizedBox(height: 14),

              // ── Quick presets ─────────────────────────────────────────────
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _presetChip('7 days', accent, secondary, () {
                      _applyPreset(_today.subtract(const Duration(days: 6)), _today);
                    }),
                    _presetChip('30 days', accent, secondary, () {
                      _applyPreset(_today.subtract(const Duration(days: 29)), _today);
                    }),
                    _presetChip('This month', accent, secondary, () {
                      final n = DateTime.now();
                      _applyPreset(DateTime(n.year, n.month, 1), _today);
                    }),
                    _presetChip('Last month', accent, secondary, () {
                      final n = DateTime.now();
                      _applyPreset(DateTime(n.year, n.month - 1, 1), DateTime(n.year, n.month, 0));
                    }),
                    _presetChip('3 months', accent, secondary, () {
                      _applyPreset(_today.subtract(const Duration(days: 89)), _today);
                    }),
                    _presetChip('6 months', accent, secondary, () {
                      _applyPreset(_today.subtract(const Duration(days: 179)), _today);
                    }),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ── Month navigation ──────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(children: [
                  _navBtn(Icons.chevron_left_rounded, primary, () {
                    setState(() => _viewMonth = DateTime(_viewMonth.year, _viewMonth.month - 1));
                  }, enabled: true),
                  Expanded(child: Text(
                    _monthFmt.format(_viewMonth),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: primary),
                  )),
                  _navBtn(Icons.chevron_right_rounded, primary, () {
                    setState(() => _viewMonth = DateTime(_viewMonth.year, _viewMonth.month + 1));
                  }, enabled: !(_viewMonth.year == _today.year && _viewMonth.month == _today.month)),
                ]),
              ),

              const SizedBox(height: 10),

              // ── Week-day headers ──────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: _weekDays.map((d) => Expanded(
                    child: Center(child: Text(d,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                            color: secondary, letterSpacing: 0.3))),
                  )).toList(),
                ),
              ),
              const SizedBox(height: 6),

              // ── Calendar grid ─────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildGrid(primary, secondary, accent, rangeColor),
              ),

              const SizedBox(height: 16),

              // ── Date display chips ────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  decoration: BoxDecoration(
                      color: surface, borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: accent.withOpacity(0.15))),
                  child: Row(children: [
                    Expanded(child: _dateChip('Start Date', _start, accent, primary, secondary, true)),
                    Container(width: 1, height: 52, color: accent.withOpacity(0.15)),
                    Expanded(child: _dateChip('End Date', _end, accent, primary, secondary, false)),
                  ]),
                ),
              ),

              const SizedBox(height: 12),

              // ── Apply button ──────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: SizedBox(
                  width: double.infinity, height: 54,
                  child: ElevatedButton(
                    onPressed: _start != null && _end != null
                        ? () => Navigator.pop(context, DateTimeRange(start: _start!, end: _end!))
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      disabledBackgroundColor: secondary.withOpacity(0.12),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: Text(
                      _start == null
                          ? 'Select start date'
                          : _end == null
                              ? 'Now select end date'
                              : 'Apply  ${_dayFmt.format(_start!)} → ${_dayFmt.format(_end!)}',
                      style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700,
                        color: _start != null && _end != null ? Colors.white : secondary,
                      ),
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

  // ── Calendar grid builder ──────────────────────────────────────────────────

  Widget _buildGrid(Color primary, Color secondary, Color accent, Color rangeColor) {
    final firstDay    = DateTime(_viewMonth.year, _viewMonth.month, 1);
    final daysInMonth = DateTime(_viewMonth.year, _viewMonth.month + 1, 0).day;
    final startOffset = (firstDay.weekday - 1) % 7;
    final rows        = ((startOffset + daysInMonth) / 7).ceil();

    return Column(
      children: List.generate(rows, (row) {
        return Row(
          children: List.generate(7, (col) {
            final idx = row * 7 + col;
            final dn  = idx - startOffset + 1;
            if (dn < 1 || dn > daysInMonth) return const Expanded(child: SizedBox(height: 44));

            final day      = DateTime(_viewMonth.year, _viewMonth.month, dn);
            final isStart  = _isStart(day);
            final isEnd    = _isEnd(day);
            final inRange  = _inRange(day);
            final isFuture = day.isAfter(_today);
            final isToday  = day == _today;
            final singleDay= isStart && isEnd;

            // Range strip border radius
            BorderRadius? stripRadius;
            if ((isStart && _end != null && !singleDay)) {
              stripRadius = const BorderRadius.only(
                  topLeft: Radius.circular(22), bottomLeft: Radius.circular(22));
            } else if (isEnd && _start != null && !singleDay) {
              stripRadius = const BorderRadius.only(
                  topRight: Radius.circular(22), bottomRight: Radius.circular(22));
            } else if (inRange) {
              final rowStart = col == 0 || idx == startOffset;
              final rowEnd   = col == 6 || dn == daysInMonth;
              stripRadius = BorderRadius.horizontal(
                left:  Radius.circular(rowStart ? 22 : 0),
                right: Radius.circular(rowEnd   ? 22 : 0),
              );
            }

            final showStrip = (isStart && _end != null) || (isEnd && _start != null) || inRange;

            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: isFuture ? null : () => _tap(day),
                child: SizedBox(
                  height: 46,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Range color strip
                      if (showStrip && !singleDay)
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              color: rangeColor,
                              borderRadius: stripRadius,
                            ),
                          ),
                        ),

                      // Selected circle
                      if (isStart || isEnd)
                        Container(
                          width: 38, height: 38,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: accent.withOpacity(0.35), blurRadius: 8, offset: const Offset(0, 3))
                            ],
                          ),
                        ),

                      // Today ring (only when not selected)
                      if (isToday && !isStart && !isEnd)
                        Container(
                          width: 38, height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: accent.withOpacity(0.6), width: 1.5),
                          ),
                        ),

                      // Day number
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$dn',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: (isStart || isEnd || isToday)
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: isStart || isEnd
                                  ? Colors.white
                                  : isFuture
                                      ? secondary.withOpacity(0.3)
                                      : inRange
                                          ? accent
                                          : primary,
                            ),
                          ),
                          if (isToday && !isStart && !isEnd)
                            Container(
                              width: 4, height: 4,
                              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        );
      }),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Widget _presetChip(String label, Color accent, Color secondary, VoidCallback onTap) {
    final active = _isPreset(label);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? accent : accent.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? accent : accent.withOpacity(0.25), width: 1),
        ),
        child: Text(label, style: TextStyle(
          fontSize: 12, fontWeight: FontWeight.w700,
          color: active ? Colors.white : accent,
        )),
      ),
    );
  }

  bool _isPreset(String label) {
    if (_start == null || _end == null) return false;
    final n = _today;
    switch (label) {
      case '7 days':    return _start == n.subtract(const Duration(days: 6)) && _end == n;
      case '30 days':   return _start == n.subtract(const Duration(days: 29)) && _end == n;
      case '3 months':  return _start == n.subtract(const Duration(days: 89)) && _end == n;
      case '6 months':  return _start == n.subtract(const Duration(days: 179)) && _end == n;
      case 'This month':
        final nm = DateTime.now();
        return _start == DateTime(nm.year, nm.month, 1) && _end == n;
      case 'Last month':
        final nm = DateTime.now();
        return _start == DateTime(nm.year, nm.month - 1, 1) && _end == DateTime(nm.year, nm.month, 0);
      default: return false;
    }
  }

  Widget _navBtn(IconData icon, Color color, VoidCallback onTap, {required bool enabled}) {
    return IconButton(
      icon: Icon(icon, size: 26),
      color: enabled ? color : color.withOpacity(0.2),
      onPressed: enabled ? onTap : null,
      splashRadius: 20,
    );
  }

  Widget _dateChip(String label, DateTime? date, Color accent, Color primary, Color secondary, bool isStart) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(isStart ? Icons.play_arrow_rounded : Icons.stop_rounded,
              size: 12, color: accent),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: secondary, letterSpacing: 0.5)),
        ]),
        const SizedBox(height: 4),
        Text(
          date != null ? _dayFmt.format(date) : '—',
          style: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w700,
            color: date != null ? primary : secondary.withOpacity(0.5),
          ),
        ),
      ]),
    );
  }
}
