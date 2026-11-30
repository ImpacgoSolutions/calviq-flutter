import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'herd_snapshot_service.dart';
import 'sync_service.dart';

class ConnectivityService {
  static final _connectivity = Connectivity();
  static final _controller = StreamController<bool>.broadcast();
  static StreamSubscription<List<ConnectivityResult>>? _subscription;
  static bool _isOnline = true;

  static Stream<bool> get stream => _controller.stream;
  static bool get isOnline => _isOnline;

  static Future<void> init() async {
    final results = await _connectivity.checkConnectivity();
    _isOnline = _resultsToOnline(results);

    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      final online = _resultsToOnline(results);
      if (online == _isOnline) return;
      _isOnline = online;
      _controller.add(online);
      if (online) {
        // Back online — flush any queued writes, then refresh the offline herd
        // snapshot if it is older than 6 h (pickers search it when offline)
        SyncService.flushQueue();
        HerdSnapshotService.refreshIfStale();
      }
    });

    // Attempt flush on startup in case there are pending ops from last session
    if (_isOnline) {
      SyncService.flushQueue();
      HerdSnapshotService.refreshIfStale();
    }
  }

  static Future<bool> checkNow() async {
    final results = await _connectivity.checkConnectivity();
    _isOnline = _resultsToOnline(results);
    return _isOnline;
  }

  static bool _resultsToOnline(List<ConnectivityResult> results) {
    return results.isNotEmpty &&
        results.any((r) => r != ConnectivityResult.none);
  }

  static void dispose() {
    _subscription?.cancel();
    _controller.close();
  }
}
