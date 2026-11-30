import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'auth/api_client.dart';

class PdfReportService {
  static final _dateFormatter = DateFormat('dd MMM yyyy');
  static final _headerStyle = pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold);
  static final _subStyle = pw.TextStyle(fontSize: 12, color: PdfColors.grey700);
  static final _labelStyle = pw.TextStyle(fontSize: 10, color: PdfColors.grey600);
  static final _valueStyle = pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold);

  static pw.Widget _sectionHeader(String title) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 16, bottom: 8),
        padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 10),
        decoration: pw.BoxDecoration(
          color: PdfColors.green900,
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Text(
          title,
          style: pw.TextStyle(
            color: PdfColors.white,
            fontSize: 13,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      );

  static pw.Widget _kpiRow(List<Map<String, String>> kpis) => pw.Row(
        children: kpis
            .map((k) => pw.Expanded(
                  child: pw.Container(
                    margin: const pw.EdgeInsets.symmetric(horizontal: 4),
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey300),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(k['label']!, style: _labelStyle),
                        pw.SizedBox(height: 4),
                        pw.Text(k['value']!, style: _valueStyle),
                      ],
                    ),
                  ),
                ))
            .toList(),
      );

  static pw.Widget _tableRow(List<String> cells, {bool header = false}) {
    final style = header
        ? pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          )
        : pw.TextStyle(fontSize: 10);
    final bg = header ? PdfColors.green800 : PdfColors.white;
    return pw.Container(
      color: bg,
      child: pw.Row(
        children: cells
            .map((c) => pw.Expanded(
                  child: pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(
                        horizontal: 6, vertical: 4),
                    child: pw.Text(c, style: style),
                  ),
                ))
            .toList(),
      ),
    );
  }

  static pw.Widget _divider() =>
      pw.Divider(color: PdfColors.grey300, thickness: 0.5);

  static String _fmtDate(dynamic d) {
    if (d == null) return '—';
    try {
      return _dateFormatter.format(DateTime.parse(d.toString()));
    } catch (_) {
      return d.toString();
    }
  }

  // ── HERD SUMMARY ──
  static Future<void> generateHerdReport() async {
    // Counts from the server (limit=1&include_total=true) and only the 100
    // animals the PDF lists (newest first, as before) — instead of
    // downloading the whole herd.
    Future<int> count([String status = '']) async {
      try {
        final body = await ApiClient.getRaw(
            '/cows?limit=1&include_total=true${status.isEmpty ? '' : '&status=$status'}');
        final t = body is Map && body['pagination'] is Map ? body['pagination']['total_records'] : null;
        return t is num ? t.toInt() : 0;
      } catch (_) {
        return 0;
      }
    }
    final results = await Future.wait<Object>([
      ApiClient.get('/cows?limit=100&sort_by=created_at&sort_order=desc')
          .then((r) => (r is List ? r : (r is Map ? (r['data'] as List? ?? const []) : const []))
              .whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList())
          .catchError((_) => <Map<String, dynamic>>[]),
      count(), count('Lactating'), count('Pregnant'), count('Dry'),
    ]);
    final cows = results[0] as List<Map<String, dynamic>>;
    final doc = pw.Document();
    final total = results[1] as int;
    final lactating = results[2] as int;
    final pregnant = results[3] as int;
    final dry = results[4] as int;

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (ctx) => [
        pw.Text('Herd Summary Report', style: _headerStyle),
        pw.Text(
          'Generated: ${_dateFormatter.format(DateTime.now())}',
          style: _subStyle,
        ),
        pw.SizedBox(height: 16),
        _sectionHeader('Overview'),
        pw.SizedBox(height: 8),
        _kpiRow([
          {'label': 'Total Animals', 'value': '$total'},
          {'label': 'Lactating', 'value': '$lactating'},
          {'label': 'Pregnant', 'value': '$pregnant'},
          {'label': 'Dry', 'value': '$dry'},
        ]),
        pw.SizedBox(height: 16),
        _sectionHeader('Animal List'),
        pw.SizedBox(height: 4),
        _tableRow(['Tag', 'Breed', 'Status', 'Age'], header: true),
        _divider(),
        ...cows.take(100).map((c) => pw.Column(children: [
              _tableRow([
                c['tag_number']?.toString() ?? '—',
                c['breed']?.toString() ?? '—',
                c['status']?.toString() ?? '—',
                c['age']?.toString() ?? '—',
              ]),
              _divider(),
            ])),
      ],
    ));
    await Printing.sharePdf(
      bytes: await doc.save(),
      filename:
          'herd_summary_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
    );
  }

  // ── HEALTH REPORT ──
  static const _healthLimit = 200;

  static Future<void> generateHealthReport() async {
    final treatments = await ApiClient.get('/treatments?limit=$_healthLimit')
        .then((r) => (r as List? ?? []).cast<Map<String, dynamic>>())
        .catchError((_) => <Map<String, dynamic>>[]);
    final vaccinations = await ApiClient.get('/vaccinations?limit=$_healthLimit')
        .then((r) => (r as List? ?? []).cast<Map<String, dynamic>>())
        .catchError((_) => <Map<String, dynamic>>[]);
    final doc = pw.Document();

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (ctx) => [
        pw.Text('Health Records Report', style: _headerStyle),
        pw.Text(
          'Generated: ${_dateFormatter.format(DateTime.now())}',
          style: _subStyle,
        ),
        // The PDF uses the most recent records only (one page of 200 each);
        // the full history is available as an Excel / CSV export.
        pw.Text(
          'Latest $_healthLimit treatments / vaccinations — use Reports › Exports for the full history',
          style: _labelStyle,
        ),
        pw.SizedBox(height: 16),
        _kpiRow([
          {'label': 'Recent Treatments', 'value': '${treatments.length}'},
          {'label': 'Recent Vaccinations', 'value': '${vaccinations.length}'},
        ]),
        pw.SizedBox(height: 16),
        _sectionHeader('Treatments'),
        _tableRow(['Date', 'Cow Tag', 'Drug', 'Vet'], header: true),
        _divider(),
        ...treatments.take(80).map((t) => pw.Column(children: [
              _tableRow([
                _fmtDate(t['treatment_date']),
                t['cow_tag']?.toString() ?? '—',
                t['drug_name']?.toString() ?? '—',
                t['vet_name']?.toString() ?? '—',
              ]),
              _divider(),
            ])),
        pw.SizedBox(height: 16),
        _sectionHeader('Vaccinations'),
        _tableRow(['Date', 'Cow Tag', 'Vaccine', 'Next Due'], header: true),
        _divider(),
        ...vaccinations.take(80).map((v) => pw.Column(children: [
              _tableRow([
                _fmtDate(v['vaccination_date']),
                v['cow_tag']?.toString() ?? '—',
                v['vaccine_name']?.toString() ?? '—',
                _fmtDate(v['next_due_date']),
              ]),
              _divider(),
            ])),
      ],
    ));
    await Printing.sharePdf(
      bytes: await doc.save(),
      filename:
          'health_report_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
    );
  }

  // ── FINANCE REPORT ──
  static Future<void> generateFinanceReport() async {
    // The 120 transactions the PDF lists (newest first) plus the server's
    // period totals (same default 30 days) — instead of every transaction.
    final body = await ApiClient.getRaw('/finance/transactions?limit=120&sort_by=transaction_date&sort_order=desc')
        .catchError((_) => null);
    final txns = ((body is Map ? body['data'] : null) as List? ?? const [])
        .whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    final summary = body is Map && body['summary'] is Map ? body['summary'] as Map : const {};
    final income = (summary['total_income'] as num?)?.toDouble() ?? 0;
    final expense = (summary['total_expense'] as num?)?.toDouble() ?? 0;
    final doc = pw.Document();
    final fmt = NumberFormat('#,##0.00');

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (ctx) => [
        pw.Text('Finance Report', style: _headerStyle),
        pw.Text(
          'Generated: ${_dateFormatter.format(DateTime.now())}',
          style: _subStyle,
        ),
        pw.SizedBox(height: 16),
        _kpiRow([
          {'label': 'Total Income', 'value': '₹${fmt.format(income)}'},
          {'label': 'Total Expense', 'value': '₹${fmt.format(expense)}'},
          {'label': 'Net Profit', 'value': '₹${fmt.format(income - expense)}'},
        ]),
        pw.SizedBox(height: 16),
        _sectionHeader('Transactions'),
        _tableRow(['Date', 'Type', 'Category', 'Amount'], header: true),
        _divider(),
        ...txns.take(120).map((t) => pw.Column(children: [
              _tableRow([
                _fmtDate(t['transaction_date']),
                t['type']?.toString().toUpperCase() ?? '—',
                t['category']?.toString() ?? '—',
                '₹${fmt.format(double.tryParse(t['amount']?.toString() ?? '0') ?? 0)}',
              ]),
              _divider(),
            ])),
      ],
    ));
    await Printing.sharePdf(
      bytes: await doc.save(),
      filename:
          'finance_report_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
    );
  }

  // ── MILK REPORT ──
  static Future<void> generateMilkReport() async {
    // The endpoint answers {success, weeks: [...]} (no `data` key): read `weeks`
    // (the old `as List` cast always failed, so this report was always empty).
    final milkData = await ApiClient.get('/milk/weekly-summary?weeks=8')
        .then((r) => ((r is Map ? r['weeks'] : r) as List? ?? const [])
            .whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList())
        .catchError((_) => <Map<String, dynamic>>[]);
    final doc = pw.Document();
    final fmt = NumberFormat('#,##0.0');

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (ctx) => [
        pw.Text('Milk Production Report', style: _headerStyle),
        pw.Text(
          'Generated: ${_dateFormatter.format(DateTime.now())}',
          style: _subStyle,
        ),
        pw.SizedBox(height: 16),
        _sectionHeader('Weekly Milk Summary'),
        _tableRow(
            ['Week', 'Total (L)', 'Morning (L)', 'Evening (L)'],
            header: true),
        _divider(),
        ...milkData.map((w) => pw.Column(children: [
              _tableRow([
                w['week_label']?.toString() ?? _fmtDate(w['week_start']),
                fmt.format(
                    double.tryParse((w['total_milk'] ?? w['total_litres'])?.toString() ?? '0') ?? 0),
                fmt.format(double.tryParse(
                        w['morning_total']?.toString() ?? '0') ??
                    0),
                fmt.format(double.tryParse(
                        w['evening_total']?.toString() ?? '0') ??
                    0),
              ]),
              _divider(),
            ])),
      ],
    ));
    await Printing.sharePdf(
      bytes: await doc.save(),
      filename:
          'milk_report_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
    );
  }
}
