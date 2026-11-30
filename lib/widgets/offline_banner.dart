import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../router.dart' show rootNavigatorKey;
import '../screens/sync/pending_sync_screen.dart';
import '../services/connectivity_service.dart';
import '../services/sync_service.dart';

/// Connection + offline-queue status. Tapping it opens "Unsent saves".
/// Priority: login expired > saves rejected by the server > offline > sending.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  static void openPendingScreen() {
    rootNavigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => const PendingSyncScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return const SizedBox.shrink(); // no offline queue on web
    return StreamBuilder<bool>(
      stream: ConnectivityService.stream,
      initialData: ConnectivityService.isOnline,
      builder: (context, snapshot) {
        final online = snapshot.data ?? true;
        return ListenableBuilder(
          listenable: Listenable.merge(
              [SyncService.pendingCount, SyncService.failedCount, SyncService.needsLogin]),
          builder: (context, _) {
            final pending = SyncService.pendingCount.value;
            final failed = SyncService.failedCount.value;
            final needsLogin = SyncService.needsLogin.value && pending > 0;
            if (online && pending == 0 && failed == 0) return const SizedBox.shrink();

            String t(String k, [int? n]) => k.tr(args: n == null ? null : ['$n']);
            // action: 'view' / 'review' open "Unsent saves", 'sync' sends now
            final (Color bg, IconData icon, String message, String action) = needsLogin
                ? (const Color(0xFFB45309), Icons.lock_clock, t('sync_banner_login', pending), 'view')
                : failed > 0
                    ? (const Color(0xFFDC2626), Icons.error_outline,
                        '${t('sync_banner_failed', failed)}${pending > 0 ? ' · ${t('sync_banner_waiting', pending)}' : ''}',
                        'review')
                    : !online
                        ? (const Color(0xFFDC2626), Icons.wifi_off_rounded,
                            pending > 0 ? t('sync_banner_offline_queued', pending) : t('sync_banner_offline'),
                            pending > 0 ? 'view' : '')
                        : (const Color(0xFFF59E0B), Icons.sync_rounded, t('sync_banner_syncing', pending), 'sync');
            final actionLabel = switch (action) {
              'view' => t('sync_view'),
              'review' => t('sync_review'),
              'sync' => t('sync_now'),
              _ => '',
            };

            return Material(
              color: bg,
              child: InkWell(
                onTap: (pending > 0 || failed > 0) ? openPendingScreen : null,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: Row(
                      children: [
                        Icon(icon, color: Colors.white, size: 15),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            message,
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (action.isNotEmpty)
                          GestureDetector(
                            onTap: action == 'sync' ? SyncService.flushQueue : openPendingScreen,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                actionLabel,
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
