import 'package:flutter/material.dart';
import '../../../widgets/export_sheet.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../../../services/report_service.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/widgets/custom_date_range_picker.dart';
import '../../../widgets/empty_state.dart';

class FinanceReportScreen extends StatefulWidget {
  const FinanceReportScreen({super.key});
  @override
  State<FinanceReportScreen> createState() => _FinanceReportScreenState();
}

class _FinanceReportScreenState extends State<FinanceReportScreen> {
  String _filter = 'month';
  bool _isLoading = true;
  Map<String, dynamic> _data = {};
  DateTime? _customStart;
  DateTime? _customEnd;

  static const _green     = Color(0xFF059669);
  static const _darkGreen = Color(0xFF047857);
  static const _red       = Color(0xFFEF4444);

  final List<String> _filters = ['day', 'week', 'month', 'year', 'custom'];

  @override
  void initState() { super.initState(); _loadReport(); }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showCustomDateRangePicker(
      context,
      initialStart: _customStart ?? now.subtract(const Duration(days: 30)),
      initialEnd:   _customEnd   ?? now,
      accentColor:  _darkGreen,
    );
    if (range != null) {
      setState(() { _filter = 'custom'; _customStart = range.start; _customEnd = range.end; });
      _loadReport();
    }
  }

  Future<void> _loadReport() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final res = await ReportService.fetchFinanceReport(
        filter:    _filter,
        startDate: _customStart != null ? DateFormat('yyyy-MM-dd').format(_customStart!) : null,
        endDate:   _customEnd   != null ? DateFormat('yyyy-MM-dd').format(_customEnd!)   : null,
      );
      if (mounted) setState(() => _data = res);
    } catch (_) {
      if (mounted) _showSnack('Unable to load report — check connection');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getDateRange() {
    if (_filter == 'custom' && _customStart != null && _customEnd != null) {
      return '${DateFormat('dd MMM').format(_customStart!)} – ${DateFormat('dd MMM yyyy').format(_customEnd!)}';
    }
    final now = DateTime.now();
    switch (_filter) {
      case 'day':  return DateFormat('dd MMM yyyy').format(now);
      case 'week':
        final s = now.subtract(Duration(days: now.weekday - 1));
        return '${DateFormat('dd MMM').format(s)} – ${DateFormat('dd MMM yyyy').format(s.add(const Duration(days: 6)))}';
      case 'year': return DateFormat('yyyy').format(now);
      default:     return DateFormat('MMMM yyyy').format(now);
    }
  }

  double _d(dynamic v) => double.tryParse(v?.toString() ?? '0') ?? 0;

  String _fmtMoney(dynamic v) {
    final d = _d(v);
    if (d >= 100000) return '₹${(d / 100000).toStringAsFixed(1)}L';
    if (d >= 1000)   return '₹${(d / 1000).toStringAsFixed(1)}K';
    return '₹${d.toStringAsFixed(0)}';
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString().split('T')[0]; }
  }

  // ── Income vs Expense line chart ──────────────────────────────────────────

  List<LineChartBarData> _buildChartBars() {
    final daily = (_data['daily_data'] as List?) ?? [];
    if (daily.isEmpty) return [];
    final incomeSpots = <FlSpot>[];
    final expenseSpots = <FlSpot>[];
    for (int i = 0; i < daily.length; i++) {
      incomeSpots.add(FlSpot(i.toDouble(),  _d(daily[i]['income'])));
      expenseSpots.add(FlSpot(i.toDouble(), _d(daily[i]['expense'])));
    }
    return [
      LineChartBarData(
        spots: incomeSpots, isCurved: true, barWidth: 2.5,
        color: _green, dotData: FlDotData(show: false),
        belowBarData: BarAreaData(show: true, color: _green.withOpacity(0.07)),
      ),
      LineChartBarData(
        spots: expenseSpots, isCurved: true, barWidth: 2.5,
        color: _red, dotData: FlDotData(show: false),
        belowBarData: BarAreaData(show: true, color: _red.withOpacity(0.07)),
      ),
    ];
  }

  // ── PDF export ─────────────────────────────────────────────────────────────

  Future<void> _sharePDF() async {
    final pdf  = pw.Document();
    final summary  = _data['summary'] ?? {};
    final rows     = _data['data']    ?? [];
    final cats     = _data['category_breakdown'] ?? [];

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      build: (ctx) => [
        pw.Center(child: pw.Text('Finance Report',
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 6),
        pw.Center(child: pw.Text('Period: ${_getDateRange()}',
            style: pw.TextStyle(fontSize: 12, color: PdfColor.fromInt(0xFF666666)))),
        pw.SizedBox(height: 20),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColor.fromInt(0xFFE0E0E0)), borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
            _ps('Total Income',  _fmtMoney(summary['total_income'])),
            _ps('Total Expense', _fmtMoney(summary['total_expense'])),
            _ps('Net Profit',    _fmtMoney(summary['net_profit'])),
            _ps('Margin',        '${summary['profit_margin_pct'] ?? 0}%'),
          ]),
        ),
        pw.SizedBox(height: 20),
        if (cats.isNotEmpty) ...[
          pw.Text('Category Breakdown', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
            children: [
              pw.TableRow(decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
                children: ['Category', 'Type', 'Total'].map((h) => _pc(h, isHeader: true)).toList()),
              ...cats.map((c) => pw.TableRow(children: [
                _pc(c['category'] ?? '-'),
                _pc(c['type'] ?? '-'),
                _pc(_fmtMoney(c['total'])),
              ])),
            ],
          ),
          pw.SizedBox(height: 20),
        ],
        pw.Text('Transactions', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
          columnWidths: {
            0: const pw.FlexColumnWidth(1.5),
            1: const pw.FlexColumnWidth(1),
            2: const pw.FlexColumnWidth(1.5),
            3: const pw.FlexColumnWidth(1.5),
            4: const pw.FlexColumnWidth(2),
          },
          children: [
            pw.TableRow(decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
              children: ['Date', 'Type', 'Category', 'Amount', 'Description']
                  .map((h) => _pc(h, isHeader: true)).toList()),
            ...rows.take(50).map((r) => pw.TableRow(children: [
              _pc(_fmtDate(r['transaction_date'])),
              _pc(r['type'] ?? '-'),
              _pc(r['category'] ?? '-'),
              _pc(_fmtMoney(r['amount'])),
              _pc(r['description'] ?? '-'),
            ])),
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Align(alignment: pw.Alignment.bottomRight,
            child: pw.Text('Generated: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}',
                style: pw.TextStyle(fontSize: 8, color: PdfColor.fromInt(0xFF999999)))),
      ],
    ));
    await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'finance_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf');
  }

  pw.Widget _ps(String t, String v) => pw.Container(padding: const pw.EdgeInsets.all(8),
      child: pw.Column(children: [pw.Text(t, style: pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 4), pw.Text(v, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold))]));

  pw.Widget _pc(String text, {bool isHeader = false, pw.Alignment align = pw.Alignment.centerLeft}) =>
      pw.Container(padding: const pw.EdgeInsets.all(6), alignment: align,
          child: pw.Text(text, style: pw.TextStyle(fontSize: 9, fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal)));

  // ── Build ──────────────────────────────────────────────────────────────────

  // Export (Excel / CSV) with the period currently shown.
  void _export() {
    final range = exportRangeForFilter(_filter, _customStart, _customEnd);
    showExportSheet(context,
      reportTypes: const ['finance'],
      start: range.start, end: range.end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary  = (_data['summary']            as Map?) ?? {};
    final cats     = (_data['category_breakdown'] as List?) ?? [];
    final txList   = (_data['data']               as List?) ?? [];
    final net      = _d(summary['net_profit']);
    final profitPct = _d(summary['profit_margin_pct']);

    return Scaffold(
      backgroundColor: context.bgColor,
      body: RefreshIndicator(
        onRefresh: _loadReport,
        color: const Color(0xFF166634),
        child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // ── Header ─────────────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 180,
            pinned: true,
            backgroundColor: _darkGreen,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              IconButton(icon: const Icon(Icons.file_download_outlined, color: Colors.white), tooltip: 'Export', onPressed: _export),
              IconButton(
                icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white),
                onPressed: _sharePDF,
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                      colors: [Color(0xFF059669), Color(0xFF047857)]),
                ),
                child: SafeArea(child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                    const Icon(Icons.account_balance_wallet_rounded, color: Colors.white70, size: 28),
                    const SizedBox(height: 8),
                    const Text('Finance Report',
                        style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(_getDateRange(), style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ]),
                )),
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(48),
              child: Container(
                color: _darkGreen,
                padding: const EdgeInsets.only(bottom: 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: _filters.map((f) {
                      final sel = _filter == f;
                      final label = f == 'custom'
                          ? (sel && _customStart != null ? DateFormat('dd MMM').format(_customStart!) : 'CUSTOM')
                          : f.toUpperCase();
                      return GestureDetector(
                        onTap: () {
                          if (f == 'custom') {
                            _pickRange();
                          } else {
                            setState(() { _filter = f; _customStart = null; _customEnd = null; });
                            _loadReport();
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: sel ? Colors.white : Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                              color: sel ? _darkGreen : Colors.white)),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),

          if (_isLoading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _green)))
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── KPI Cards ───────────────────────────────────────
                    Row(children: [
                      _kpiCard('Income', _fmtMoney(summary['total_income']),
                          Icons.trending_up_rounded, _green, context.successBgColor),
                      const SizedBox(width: 10),
                      _kpiCard('Expense', _fmtMoney(summary['total_expense']),
                          Icons.trending_down_rounded, _red, context.errorBgColor),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      _kpiCard(
                        'Net Profit',
                        _fmtMoney(summary['net_profit']),
                        net >= 0 ? Icons.savings_rounded : Icons.money_off_rounded,
                        net >= 0 ? _green : _red,
                        net >= 0 ? context.successBgColor : context.errorBgColor,
                      ),
                      const SizedBox(width: 10),
                      _kpiCard('Margin', '${profitPct.toStringAsFixed(1)}%',
                          Icons.percent_rounded,
                          profitPct >= 0 ? _green : _red,
                          profitPct >= 0 ? context.successBgColor : context.errorBgColor),
                    ]),
                    const SizedBox(height: 24),

                    // ── Chart ────────────────────────────────────────────
                    Text('INCOME vs EXPENSE TREND',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                            color: context.textSecondary, letterSpacing: 0.8)),
                    const SizedBox(height: 6),
                    Row(children: [
                      _legendDot(_green, 'Income'),
                      const SizedBox(width: 16),
                      _legendDot(_red, 'Expense'),
                    ]),
                    const SizedBox(height: 10),
                    Container(
                      height: 200,
                      padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                      decoration: BoxDecoration(
                          color: context.cardColor, borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10)]),
                      child: Builder(builder: (context) {
                          final chartBars = _buildChartBars();
                          if (chartBars.isEmpty) return _emptyChart();
                          final spotCount = chartBars.first.spots.length;
                          return LineChart(LineChartData(
                              minX: 0,
                              maxX: spotCount <= 1 ? 1.0 : (spotCount - 1).toDouble(),
                              minY: 0,
                              gridData: FlGridData(show: true, drawVerticalLine: false,
                                  getDrawingHorizontalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1)),
                              borderData: FlBorderData(show: false),
                              titlesData: FlTitlesData(show: false),
                              lineBarsData: chartBars,
                              lineTouchData: LineTouchData(
                                touchTooltipData: LineTouchTooltipData(
                                  getTooltipItems: (spots) => spots.map((s) {
                                    final isIncome = s.barIndex == 0;
                                    return LineTooltipItem(
                                      '${isIncome ? 'Income' : 'Expense'}: ${_fmtMoney(s.y)}',
                                      TextStyle(color: isIncome ? _green : _red, fontSize: 11, fontWeight: FontWeight.w600),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ));
                        }),
                    ),
                    const SizedBox(height: 24),

                    // ── Category Breakdown ───────────────────────────────
                    if (cats.isNotEmpty) ...[
                      Text('CATEGORY BREAKDOWN',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                              color: context.textSecondary, letterSpacing: 0.8)),
                      const SizedBox(height: 10),
                      ...cats.map((c) => _categoryRow(c)),
                      const SizedBox(height: 24),
                    ],

                    // ── Transaction List ──────────────────────────────────
                    Text('TRANSACTIONS',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                            color: context.textSecondary, letterSpacing: 0.8)),
                    const SizedBox(height: 10),
                    if (txList.isEmpty)
                      const EmptyStateWidget(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'No Financial Data',
                        subtitle: 'Financial records and analysis will appear here once transactions are added.',
                      )
                    else
                      ...txList.map((tx) => _txRow(tx)),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
        ],
        ),
      ),
    );
  }

  // ── Widget helpers ─────────────────────────────────────────────────────────

  Widget _kpiCard(String title, String value, IconData icon, Color color, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: context.cardColor, borderRadius: BorderRadius.circular(14),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))]),
        child: Row(children: [
          Container(width: 42, height: 42,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: color, size: 22)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
            Text(title, style: TextStyle(fontSize: 11, color: context.textSecondary)),
          ])),
        ]),
      ),
    );
  }

  Widget _legendDot(Color c, String label) => Row(children: [
    Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
    const SizedBox(width: 5),
    Text(label, style: TextStyle(fontSize: 12, color: context.textSecondary)),
  ]);

  Widget _categoryRow(Map c) {
    final isIncome = c['type'] == 'income';
    final color = isIncome ? _green : _red;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: context.cardColor, borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)]),
      child: Row(children: [
        Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
              color: isIncome ? context.successBgColor : context.errorBgColor,
              borderRadius: BorderRadius.circular(8)),
          child: Icon(isIncome ? Icons.add_circle_outline_rounded : Icons.remove_circle_outline_rounded,
              color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(c['category'] ?? '—',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: context.textPrimary))),
        Text(_fmtMoney(c['total']),
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: color)),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
              color: isIncome ? context.successBgColor : context.errorBgColor,
              borderRadius: BorderRadius.circular(6)),
          child: Text(isIncome ? 'IN' : 'OUT',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
        ),
      ]),
    );
  }

  Widget _txRow(Map tx) {
    final isIncome = tx['type'] == 'income';
    final color = isIncome ? _green : _red;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: context.cardColor, borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))]),
      child: Row(children: [
        Container(width: 40, height: 40,
            decoration: BoxDecoration(
                color: isIncome ? context.successBgColor : context.errorBgColor,
                borderRadius: BorderRadius.circular(10)),
            child: Icon(isIncome ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                color: color, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tx['category'] ?? 'Transaction',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: context.textPrimary)),
          const SizedBox(height: 2),
          Text('${tx['description'] ?? '—'} · ${_fmtDate(tx['transaction_date'])}',
              style: TextStyle(fontSize: 11, color: context.textSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
        ])),
        Text(_fmtMoney(tx['amount']),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: color)),
      ]),
    );
  }

  Widget _emptyChart() => const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    Icon(Icons.bar_chart_rounded, size: 40, color: Color(0xFFCBD5E1)),
    SizedBox(height: 8), Text('No chart data', style: TextStyle(color: Color(0xFF94A3B8))),
  ]));

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
