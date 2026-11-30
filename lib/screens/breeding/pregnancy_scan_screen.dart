import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:calviq/widgets/cow_tag_autocomplete.dart';
import 'package:calviq/widgets/staff_dropdown.dart';
import 'package:calviq/services/lookup_service.dart';
import '../../services/pregnancy_scan_service.dart';
import '../../services/paginated_list_controller.dart';
import '../../services/auth/api_client.dart';
import '../../widgets/animal_picker_scanner.dart';
import '../../services/ocr_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';
import 'package:dio/dio.dart';

class PregnancyScanScreen extends StatefulWidget {
  const PregnancyScanScreen({super.key});

  @override
  State<PregnancyScanScreen> createState() => _PregnancyScanScreenState();
}

class _PregnancyScanScreenState extends State<PregnancyScanScreen> {
  // Server-side pagination: scans are loaded 50 at a time as the user
  // scrolls; the result filter and the search are applied by the server.
  final _list = PaginatedListController(endpoint: '/pregnancy-scans');
  Timer? _searchDebounce;
  String _filter = 'all';
  final _searchCtrl = TextEditingController();

  static const _purple = Color(0xFF7C3AED);

  // Stats strip: exact totals from the server (COUNT with the same filters),
  // not from the loaded page — see _loadCounts.
  Map<String, int> _counts = const {'pregnant': 0, 'open': 0, 'repeat': 0};
  int _countsGen = 0;

  int get _pregnantCount => _counts['pregnant'] ?? 0;
  int get _openCount => _counts['open'] ?? 0;
  int get _repeatCount => _counts['repeat'] ?? 0;

  @override
  void initState() {
    super.initState();
    _list.addListener(_onListChanged);
    _applyFilters(); // first page + counts
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _list.removeListener(_onListChanged);
    _list.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  /// Reloads page 1 (keeping the current search/filter) and the stats counts.
  /// Used on pull-to-refresh and after add / delete.
  Future<void> _load() => Future.wait([_list.refresh(), _loadCounts()]);

  // `result` = legacy exact filter (as PregnancyScanService.getScans sent);
  // `search` = server contains-search on cow_tag / scanned_by (the legacy
  // `cow_tag` param is an exact match, so it can't reproduce the old
  // "tag contains" search).
  Map<String, String?> _serverFilters() => {
        'result': _filter == 'all' ? null : _filter,
        'search': _searchCtrl.text.trim(),
      };

  void _applyFilters() {
    _list.setFilters(_serverFilters());
    _loadCounts();
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), _applyFilters);
  }

  /// Per-result totals via `?limit=1&result=X` -> pagination.total_records.
  /// Same semantics as before (counts over the scans matching the current
  /// filter + search): a result other than the selected filter counts 0.
  Future<void> _loadCounts() async {
    final gen = ++_countsGen;
    final search = _searchCtrl.text.trim();
    Future<int> count(String result) async {
      if (_filter != 'all' && _filter != result) return 0;
      try {
        final q = StringBuffer('/pregnancy-scans?limit=1&include_total=true&result=$result');
        if (search.isNotEmpty) q.write('&search=${Uri.encodeQueryComponent(search)}');
        final r = await ApiClient.getRaw(q.toString());
        if (r is Map && r['pagination'] is Map) {
          return ((r['pagination'] as Map)['total_records'] as num?)?.toInt() ?? 0;
        }
      } catch (_) {}
      return 0;
    }
    final res = await Future.wait([count('pregnant'), count('open'), count('repeat')]);
    if (!mounted || gen != _countsGen) return;
    setState(() => _counts = {'pregnant': res[0], 'open': res[1], 'repeat': res[2]});
  }

  // Search + filter now happen on the server (applied before paging).
  List<Map<String, dynamic>> get _filtered => _list.items;

  _ResultStyle _styleFor(String? result) {
    switch (result) {
      case 'pregnant':
        return _ResultStyle(
          iconColor: const Color(0xFF16A34A),
          bgColor: context.successBorderColor,
          icon: Icons.pregnant_woman,
          chipColor: const Color(0xFF16A34A),
        );
      case 'open':
        return _ResultStyle(
          iconColor: const Color(0xFFDC2626),
          bgColor: context.errorBgColor,
          icon: Icons.cancel_outlined,
          chipColor: const Color(0xFFDC2626),
        );
      case 'repeat':
        return _ResultStyle(
          iconColor: const Color(0xFFD97706),
          bgColor: context.warningBgColor,
          icon: Icons.repeat,
          chipColor: const Color(0xFFD97706),
        );
      default:
        return _ResultStyle(
          iconColor: const Color(0xFF64748B),
          bgColor: context.neutralBgColor,
          icon: Icons.help_outline,
          chipColor: const Color(0xFF64748B),
        );
    }
  }

  Future<void> _showRecordDialog() async {
    String cowTag = '';
    String scannerName = '';
    String? lastAiDate;
    bool loadingLastAi = false;
    bool ocrBusy = false;
    final gestationCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    DateTime scanDate = DateTime.now();
    String result = 'pregnant';
    String method = 'rectal';
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> runOcr() async {
            setDialogState(() => ocrBusy = true);
            try {
              final file = await OcrService.pickFile();
              if (file == null) { setDialogState(() => ocrBusy = false); return; }
              final ocrResult = await OcrService.extract(file, type: 'pregnancy_scan');
              final f = ocrResult.fields;
              setDialogState(() {
                ocrBusy = false;
                if (f['result'] != null) {
                  const valid = ['pregnant', 'open', 'repeat', 'uncertain'];
                  if (valid.contains(f['result'])) result = f['result']!;
                }
                if (f['method'] != null) {
                  const valid = ['rectal', 'ultrasound', 'blood_test'];
                  if (valid.contains(f['method'])) method = f['method']!;
                }
                if (f['gestation_weeks'] != null) gestationCtrl.text = f['gestation_weeks']!;
                if (f['scan_date'] != null) {
                  try {
                    final p = f['scan_date']!.split('/');
                    if (p.length == 3) {
                      final yr = p[2].length == 2 ? '20${p[2]}' : p[2];
                      scanDate = DateTime(int.parse(yr), int.parse(p[1]), int.parse(p[0]));
                    }
                  } catch (_) {}
                }
              });
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Scanned ${ocrResult.foundCount} field(s) from scan report'),
                      backgroundColor: const Color(0xFF16A34A)));
              }
            } on OcrException catch (e) {
              setDialogState(() => ocrBusy = false);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(e.message), backgroundColor: const Color(0xFFDC2626)));
            } on DioException catch (e) {
              setDialogState(() => ocrBusy = false);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Network error: ${e.message ?? 'Unknown'}'), backgroundColor: const Color(0xFFDC2626)));
            }
          }

          return AlertDialog(
            backgroundColor: context.cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              'breeding_pregnancy_scan'.tr(),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // OCR scan button
                    GestureDetector(
                      onTap: ocrBusy ? null : runOcr,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFF9F67FA)]),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ocrBusy
                            ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                                SizedBox(width: 8),
                                Text('Scanning...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                              ])
                            : const Row(children: [
                                Icon(Icons.document_scanner_outlined, color: Colors.white, size: 18),
                                SizedBox(width: 8),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('Scan Ultrasound / Scan Report', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                                  Text('Auto-fills: result, method, gestation, date', style: TextStyle(color: Colors.white70, fontSize: 11)),
                                ])),
                                Icon(Icons.chevron_right, color: Colors.white70, size: 16),
                              ]),
                      ),
                    ),
                    const SizedBox(height: 14),
                    CowTagAutocomplete(
                      onQrScan: () async {
                        final result = await Navigator.of(context).push<Map<String, dynamic>>(
                          MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
                        if (result != null) {
                          final tag = result['tag_number']?.toString() ?? '';
                          setDialogState(() { cowTag = tag; });
                          return tag;
                        }
                        return null;
                      },
                      onSelected: (tag) {
                        cowTag = tag;
                        setDialogState(() {
                          loadingLastAi = true;
                          lastAiDate = null;
                        });
                        LookupService.getLastInseminationForCow(tag).then((res) {
                          if (res != null && res['insemination_date'] != null) {
                            final inseminationDate = res['insemination_date'].toString();
                            try {
                              final aiDate = DateTime.parse(inseminationDate);
                              final gestationWeeks =
                                  DateTime.now().difference(aiDate).inDays ~/ 7;
                              setDialogState(() {
                                lastAiDate = inseminationDate;
                                gestationCtrl.text = gestationWeeks.toString();
                                loadingLastAi = false;
                              });
                            } catch (_) {
                              setDialogState(() => loadingLastAi = false);
                            }
                          } else {
                            setDialogState(() => loadingLastAi = false);
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: scanDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                          builder: (context, child) => Theme(
                            data: Theme.of(context).copyWith(
                              colorScheme: const ColorScheme.light(
                                primary: _purple,
                              ),
                            ),
                            child: child!,
                          ),
                        );
                        if (picked != null) {
                          setDialogState(() => scanDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: _inputDecoration('Scan Date *'),
                        child: Text(
                          DateFormat('dd MMM yyyy').format(scanDate),
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: result,
                      decoration: _inputDecoration('Result *'),
                      items: [
                        DropdownMenuItem(value: 'pregnant', child: Text('herd_pregnant'.tr())),
                        DropdownMenuItem(value: 'open', child: Text('herd_open'.tr())),
                        DropdownMenuItem(value: 'repeat', child: Text('Repeat Breeding')),
                        DropdownMenuItem(value: 'uncertain', child: Text('Uncertain')),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => result = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: method,
                      decoration: _inputDecoration('Method'),
                      items: const [
                        DropdownMenuItem(value: 'rectal', child: Text('Rectal Palpation')),
                        DropdownMenuItem(value: 'ultrasound', child: Text('Ultrasound')),
                        DropdownMenuItem(value: 'blood_test', child: Text('Blood Test')),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => method = v);
                      },
                    ),
                    if (result == 'pregnant') ...[
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: gestationCtrl,
                        decoration: _inputDecoration('Gestation Weeks'),
                        keyboardType: TextInputType.number,
                      ),
                      if (loadingLastAi) ...[
                        const SizedBox(height: 6),
                        const Row(
                          children: [
                            SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.5,
                                color: _purple,
                              ),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Looking up last AI date…',
                              style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                            ),
                          ],
                        ),
                      ] else if (lastAiDate != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: context.purpleBgColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.auto_awesome, size: 13, color: _purple),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Auto-calculated from last AI on ${_fmtDate(lastAiDate!)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: _purple,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 14),
                    StaffDropdown(
                      label: 'Scanned By',
                      onChanged: (name) => scannerName = name,
                      includeNoneOption: true,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: notesCtrl,
                      decoration: InputDecoration(
                        labelText: 'health_notes'.tr(),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      ),
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('common_cancel'.tr(), style: TextStyle(color: context.textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _purple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () async {
                  if (cowTag.isEmpty) return;
                  final payload = <String, dynamic>{
                    'cow_tag': cowTag,
                    'scan_date': DateFormat('yyyy-MM-dd').format(scanDate),
                    'result': result,
                    'scan_method': method,
                    if (gestationCtrl.text.trim().isNotEmpty)
                      'gestation_weeks': int.tryParse(gestationCtrl.text.trim()),
                    if (scannerName.isNotEmpty) 'scanned_by': scannerName,
                    if (notesCtrl.text.trim().isNotEmpty)
                      'notes': notesCtrl.text.trim(),
                  };
                  Navigator.pop(ctx);
                  await PregnancyScanService.addScan(payload);
                  if (!mounted) return;
                  _load();
                },
                child: Text('common_save'.tr()),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(Map<String, dynamic> scan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('common_delete'.tr(), style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          'Delete scan record for cow ${scan['cow_tag'] ?? ''}? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('common_cancel'.tr(), style: TextStyle(color: context.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('common_delete'.tr()),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await PregnancyScanService.deleteScan(scan['id'].toString());
      if (!mounted) return;
      _load();
    }
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }

  String _fmtDate(String d) {
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(d));
    } catch (_) {
      return d;
    }
  }

  Widget _buildFilterChips() {
    final filters = [
      ('all', 'cow_list_filter_all'.tr()),
      ('pregnant', 'herd_pregnant'.tr()),
      ('open', 'herd_open'.tr()),
      ('repeat', 'Repeat'),
      ('uncertain', 'Uncertain'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: filters.map((f) {
          final selected = _filter == f.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(
                f.$2,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF475569),
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
              selected: selected,
              onSelected: (_) {
                setState(() => _filter = f.$1);
                _applyFilters(); // resets to page 1 on the server
              },
              selectedColor: _purple,
              backgroundColor: context.cardColor,
              checkmarkColor: Colors.white,
              side: BorderSide(
                color: selected ? _purple : context.borderColor,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              showCheckmark: false,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStatsStrip() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statChip('${'herd_pregnant'.tr()}: $_pregnantCount', const Color(0xFF16A34A), context.successBorderColor),
          _statChip('${'herd_open'.tr()}: $_openCount', const Color(0xFFDC2626), context.errorBgColor),
          _statChip('Repeat: $_repeatCount', const Color(0xFFD97706), context.warningBgColor),
        ],
      ),
    );
  }

  Widget _statChip(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _buildScanCard(Map<String, dynamic> scan) {
    final result = scan['result'] as String?;
    final style = _styleFor(result);
    final scanDate = scan['scan_date'] as String?;
    final formattedDate = scanDate != null
        ? (() {
            try {
              return DateFormat('dd MMM yyyy').format(DateTime.parse(scanDate));
            } catch (_) {
              return scanDate;
            }
          })()
        : '';
    final gestation = scan['gestation_weeks'];
    final scannerName = scan['scanned_by'] as String?;
    final daysSinceAi = scan['days_since_ai'];
    final method = (scan['scan_method'] ?? scan['method']) as String?;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: style.bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(style.icon, color: style.iconColor, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        scan['cow_tag']?.toString() ?? '',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: context.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        padding: EdgeInsets.zero,
                        onPressed: () => _confirmDelete(scan),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formattedDate,
                    style: TextStyle(fontSize: 12, color: context.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _resultChip(PregnancyScanService.resultLabel(result), style.chipColor),
                      _methodChip(PregnancyScanService.methodLabel(method)),
                      if (gestation != null)
                        _infoChip('$gestation weeks gestation', const Color(0xFF7C3AED), const Color(0xFFF3E8FF)),
                      if (daysSinceAi != null)
                        _infoChip('$daysSinceAi days since AI', const Color(0xFF0369A1), context.skyBgColor),
                    ],
                  ),
                  if (scannerName != null && scannerName.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.person_outline, size: 13, color: Color(0xFF94A3B8)),
                        const SizedBox(width: 4),
                        Text(
                          scannerName,
                          style: TextStyle(fontSize: 12, color: context.textSecondary),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _methodChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: context.neutralBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Color(0xFF475569), fontSize: 11, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _infoChip(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.w500),
      ),
    );
  }

  // ─── Pagination footer / error ──────────────────────────────────────────────

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildListFooter() {
    if (_list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: _list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: _purple),
            label: Text('common_failed'.tr(), style: const TextStyle(color: _purple)),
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
            child: CircularProgressIndicator(strokeWidth: 2.5, color: _purple)),
      ),
    );
  }

  Widget _buildError() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 8),
          Text('common_failed'.tr(), style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: _list.retry, child: const Text('Retry')),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    final loading = !_list.hasStarted || (_list.isLoading && items.isEmpty);

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'breeding_pregnancy_scan'.tr(),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: context.textPrimary,
          ),
        ),
        iconTheme: IconThemeData(color: context.textPrimary),
        actions: const [],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showRecordDialog,
        backgroundColor: _purple,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text('common_record'.tr(), style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'cow_list_search'.tr(),
                hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                prefixIcon: const Icon(Icons.search, color: Color(0xFF94A3B8), size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Color(0xFF94A3B8), size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          _searchDebounce?.cancel();
                          setState(() {});
                          _applyFilters();
                        },
                      )
                    : null,
                filled: true,
                fillColor: context.inputFillColor,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: context.borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: context.borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _purple, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _buildFilterChips(),
          const SizedBox(height: 10),
          if (!loading) ...[
            _buildStatsStrip(),
            const SizedBox(height: 10),
          ],
          Expanded(
            child: loading
                ? const Center(
                    child: CircularProgressIndicator(color: _purple),
                  )
                : items.isEmpty
                    ? (_list.hasError
                        ? _buildError()
                        : const EmptyStateWidget(
                            icon: Icons.pregnant_woman_outlined,
                            title: 'No Pregnancy Scans',
                            subtitle: 'Pregnancy confirmation and scan results will appear here.',
                          ))
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: const Color(0xFF166634),
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _list.onScroll,
                          child: ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.only(bottom: 100),
                            itemCount: items.length + (_list.hasNext || _list.hasError ? 1 : 0),
                            itemBuilder: (_, i) => i < items.length
                                ? _buildScanCard(items[i])
                                : _buildListFooter(),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _ResultStyle {
  final Color iconColor;
  final Color bgColor;
  final IconData icon;
  final Color chipColor;

  const _ResultStyle({
    required this.iconColor,
    required this.bgColor,
    required this.icon,
    required this.chipColor,
  });
}
