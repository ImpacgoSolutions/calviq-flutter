// lib/services/export_service.dart
//
// Asynchronous report exports (REPORT_EXPORT_AUDIT.md §3.7).
// The server builds the Excel / CSV file in the background:
//   POST   /api/exports                 → create a job (202, or 200 duplicate)
//   GET    /api/exports?limit=&cursor=  → history (standard pagination)
//   GET    /api/exports/:id             → status / progress
//   GET    /api/exports/:id/download    → the file
//   DELETE /api/exports/:id             → cancel
//
// [ExportService] wraps the endpoints, [ExportRequestGuard] blocks duplicate
// submissions while a request is in flight and [ExportsController] drives the
// Exports screen (history + polling of running jobs). The controller takes
// injectable functions so its logic is unit-testable without a server.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'auth/api_client.dart';
import 'paginated_list_controller.dart';

/// Job status values sent by the server.
class ExportStatus {
  static const queued = 'queued';
  static const processing = 'processing';
  static const completed = 'completed';
  static const failed = 'failed';
  static const cancelled = 'cancelled';
  static const expired = 'expired';

  /// The server is still working on the job (poll it).
  static bool isActive(Map job) =>
      job['status'] == queued || job['status'] == processing;

  /// The job can be created again with the same parameters.
  static bool isRetryable(Map job) =>
      job['status'] == failed || job['status'] == cancelled || job['status'] == expired;
}

class ExportService {
  ExportService._();

  /// Fallback titles (the server catalogue `/exports/types` is authoritative).
  static const Map<String, String> titles = {
    'herd_cows': 'Herd – Cows',
    'herd_calves': 'Herd – Calves',
    'heat_detection': 'Heat Detection',
    'inseminations': 'Inseminations',
    'pregnancy_scans': 'Pregnancy Scans',
    'calving_records': 'Calving Records',
    'dry_cows': 'Dry Cows',
    'milk_entries': 'Milk Entries',
    'bulk_tank': 'Bulk Tank',
    'cow_scc': 'Cow SCC',
    'treatments': 'Treatments',
    'vaccinations': 'Vaccinations',
    'vet_visits': 'Vet Visits',
    'health_issues': 'Health Issues',
    'mastitis': 'Mastitis',
    'feed_consumption': 'Feed Consumption',
    'supplements': 'Supplements',
    'inventory_movements': 'Inventory Movements',
    'animal_timeline': 'Animal Timeline',
    'tasks': 'Tasks',
    'finance': 'Finance Transactions',
    'movement_register': 'Movement Register',
  };

  static final _ymd = DateFormat('yyyy-MM-dd');
  static List<Map<String, dynamic>>? _typesCache;

  /// Export catalogue (cached for the app session).
  static Future<List<Map<String, dynamic>>> types() async {
    if (_typesCache != null) return _typesCache!;
    final body = await ApiClient.request('GET', '/exports/types');
    final data = body['data'];
    _typesCache = data is List
        ? data.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
        : <Map<String, dynamic>>[];
    return _typesCache!;
  }

  static String titleFor(String reportType) =>
      titles[reportType] ?? reportType.replaceAll('_', ' ');

  /// Builds the POST body. Only filters the report supports are sent (the
  /// server rejects unknown ones with INVALID_FILTER); [supportedFilters]
  /// null = unknown catalogue → send as given.
  static Map<String, dynamic> buildBody({
    required String reportType,
    required String format,
    DateTime? start,
    DateTime? end,
    Map<String, String>? filters,
    Set<String>? supportedFilters,
  }) {
    final body = <String, dynamic>{'report_type': reportType, 'format': format};
    if (start != null) body['start_date'] = _ymd.format(start);
    if (end != null) body['end_date'] = _ymd.format(end);
    final f = <String, String>{};
    (filters ?? const {}).forEach((k, v) {
      if (v.trim().isEmpty) return;
      if (supportedFilters != null && !supportedFilters.contains(k)) return;
      f[k] = v.trim();
    });
    if (f.isNotEmpty) body['filters'] = f;
    return body;
  }

  /// Body that re-creates [job] with the same report type, format and params.
  static Map<String, dynamic> retryBody(Map job) {
    final params = job['params'] is Map ? Map<String, dynamic>.from(job['params'] as Map) : <String, dynamic>{};
    return {
      'report_type': job['report_type'],
      'format': job['format'] ?? 'xlsx',
      if (params['start_date'] != null) 'start_date': params['start_date'],
      if (params['end_date'] != null) 'end_date': params['end_date'],
      if (params['filters'] is Map && (params['filters'] as Map).isNotEmpty) 'filters': params['filters'],
    };
  }

  /// Creates an export. Returns the job (`message` says whether it is new or
  /// an identical export already running).
  static Future<Map<String, dynamic>> create({
    required String reportType,
    required String format,
    DateTime? start,
    DateTime? end,
    Map<String, String>? filters,
  }) async {
    Set<String>? supported;
    if (filters != null && filters.isNotEmpty) {
      try {
        final t = (await types()).firstWhere((e) => e['report_type'] == reportType, orElse: () => {});
        if (t['filters'] is Map) supported = (t['filters'] as Map).keys.map((k) => k.toString()).toSet();
      } catch (_) {/* catalogue unavailable: let the server validate */}
    }
    return createRaw(buildBody(
      reportType: reportType, format: format, start: start, end: end,
      filters: filters, supportedFilters: supported,
    ));
  }

  static Future<Map<String, dynamic>> createRaw(Map<String, dynamic> body) async {
    final res = await ApiClient.request('POST', '/exports', body: body);
    return _job(res);
  }

  static Future<Map<String, dynamic>> get(String jobId) async =>
      _job(await ApiClient.request('GET', '/exports/$jobId'));

  static Future<Map<String, dynamic>> cancel(String jobId) async =>
      _job(await ApiClient.request('DELETE', '/exports/$jobId'));

  /// Downloads the file into <documents>/exports/<file_name> and opens the
  /// share sheet.
  static Future<File> downloadAndShare(Map job) async {
    if (kIsWeb) throw Exception('Downloads are available in the mobile app.');
    final id = job['job_id']?.toString() ?? '';
    final ext = job['format'] == 'csv' ? 'csv' : 'xlsx';
    var name = (job['file_name']?.toString() ?? '').replaceAll(RegExp(r'[^\w.\-]'), '_');
    if (name.isEmpty) name = '${job['report_type'] ?? 'export'}_$id.$ext';
    final dir = await getApplicationDocumentsDirectory();
    final path = '${dir.path}${Platform.pathSeparator}exports${Platform.pathSeparator}$name';
    final file = await ApiClient.download('/exports/$id/download', path);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: ext == 'csv' ? 'text/csv' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],
      subject: job['report_title']?.toString() ?? titleFor(job['report_type']?.toString() ?? ''),
    );
    return file;
  }

  /// User-facing message for an export error.
  static String friendlyError(Object e) {
    if (e is ApiException) {
      switch (e.code) {
        case 'TOO_MANY_EXPORTS':
          return e.message.isNotEmpty ? e.message : 'Too many exports are running. Please wait for one to finish.';
        case 'INVALID_EXPORT':
        case 'INVALID_FILTER':
          return e.message;
        case 'NOT_READY':
          return e.message.isNotEmpty ? e.message : 'The export is not ready yet.';
        case 'GONE':
          return 'The export file is no longer available. Please export again.';
        case 'NOT_CANCELLABLE':
          return e.message;
      }
      return e.message;
    }
    if (e is SocketException || e is TimeoutException) {
      return 'No connection. Exports need an internet connection.';
    }
    final s = e.toString();
    return s.startsWith('Exception: ') ? s.substring(11) : s;
  }

  static Map<String, dynamic> _job(Map<String, dynamic> body) {
    final d = body['data'];
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }
}

/// Runs one request at a time: a second call while the first is in flight
/// returns null immediately (prevents duplicate export submissions).
class ExportRequestGuard {
  bool _busy = false;
  bool get busy => _busy;

  Future<T?> run<T>(Future<T> Function() fn) async {
    if (_busy) return null;
    _busy = true;
    try {
      return await fn();
    } finally {
      _busy = false;
    }
  }
}

/// State for the Exports screen: paged history, in-place status updates of
/// running jobs (polled every [pollInterval] only while one is queued /
/// processing), cancel and retry.
class ExportsController extends ChangeNotifier {
  ExportsController({
    PaginatedListController? list,
    Future<Map<String, dynamic>> Function(String jobId)? fetchJob,
    Future<Map<String, dynamic>> Function(Map<String, dynamic> body)? createJob,
    Future<Map<String, dynamic>> Function(String jobId)? cancelJob,
    this.pollInterval = const Duration(seconds: 3),
  })  : list = list ?? PaginatedListController(endpoint: '/exports', pageSize: 20),
        _fetchJob = fetchJob ?? ExportService.get,
        _createJob = createJob ?? ExportService.createRaw,
        _cancelJob = cancelJob ?? ExportService.cancel {
    this.list.addListener(_onListChanged);
  }

  final PaginatedListController list;
  final Duration pollInterval;
  final Future<Map<String, dynamic>> Function(String) _fetchJob;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) _createJob;
  final Future<Map<String, dynamic>> Function(String) _cancelJob;

  final Map<String, Map<String, dynamic>> _overrides = {}; // job_id → latest
  final List<Map<String, dynamic>> _created = []; // jobs created here (retry)
  final Set<String> _busy = {};
  Timer? _timer;
  bool _pollInFlight = false;
  bool _disposed = false;

  /// Jobs newest first, with the latest polled status applied in place.
  List<Map<String, dynamic>> get items {
    final out = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final j in [..._created, ...list.items]) {
      final id = j['job_id']?.toString();
      if (id != null && !seen.add(id)) continue;
      out.add(id != null && _overrides.containsKey(id) ? _overrides[id]! : j);
    }
    return out;
  }

  bool get hasActive => items.any(ExportStatus.isActive);
  bool get isPolling => _timer != null;
  bool isBusy(String jobId) => _busy.contains(jobId);

  Future<void> refresh() async {
    _overrides.clear();
    _created.clear();
    await list.refresh();
  }

  Future<void> loadMore() => list.loadMore();

  /// Re-fetches only the queued / processing jobs and replaces them in place.
  Future<void> pollOnce() async {
    if (_pollInFlight || _disposed) return;
    final active = items.where(ExportStatus.isActive).map((j) => j['job_id']?.toString()).whereType<String>().toList();
    if (active.isEmpty) {
      _syncPolling();
      return;
    }
    _pollInFlight = true;
    try {
      for (final id in active) {
        try {
          final j = await _fetchJob(id);
          if (_disposed) return;
          if (j.isNotEmpty) _overrides[id] = j;
        } catch (_) {/* transient: try again on the next tick */}
      }
    } finally {
      _pollInFlight = false;
    }
    if (_disposed) return;
    notifyListeners();
    _syncPolling();
  }

  /// Creates the same export again (same report type, format and params).
  /// Returns null if a request for this job is already in flight.
  Future<Map<String, dynamic>?> retry(Map<String, dynamic> job) async {
    final id = job['job_id']?.toString() ?? '';
    if (!_busy.add(id)) return null;
    _notify();
    try {
      final created = await _createJob(ExportService.retryBody(job));
      if (_disposed) return created;
      final newId = created['job_id']?.toString();
      if (newId != null && items.any((j) => j['job_id']?.toString() == newId)) {
        _overrides[newId] = created; // duplicate of a job already listed
      } else {
        _created.insert(0, created);
      }
      return created;
    } finally {
      _busy.remove(id);
      _notify();
      _syncPolling();
    }
  }

  /// Cancels a queued / processing job. Returns null if already in flight.
  Future<Map<String, dynamic>?> cancel(Map<String, dynamic> job) async {
    final id = job['job_id']?.toString() ?? '';
    if (!_busy.add(id)) return null;
    _notify();
    try {
      final updated = await _cancelJob(id);
      if (!_disposed && updated.isNotEmpty) _overrides[id] = updated;
      return updated;
    } finally {
      _busy.remove(id);
      _notify();
      _syncPolling();
    }
  }

  /// Marks a job as being worked on locally (e.g. while downloading).
  Future<T?> runBusy<T>(String jobId, Future<T> Function() fn) async {
    if (!_busy.add(jobId)) return null;
    _notify();
    try {
      return await fn();
    } finally {
      _busy.remove(jobId);
      _notify();
    }
  }

  void _onListChanged() {
    _notify();
    _syncPolling();
  }

  void _syncPolling() {
    if (_disposed) return;
    if (hasActive) {
      _timer ??= Timer.periodic(pollInterval, (_) => pollOnce());
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    list.removeListener(_onListChanged);
    list.dispose();
    super.dispose();
  }
}
