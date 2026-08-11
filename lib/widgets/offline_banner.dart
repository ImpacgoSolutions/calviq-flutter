import 'package:flutter/material.dart';
import '../services/connectivity_service.dart';
import '../services/sync_service.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: ConnectivityService.stream,
      initialData: ConnectivityService.isOnline,
      builder: (context, snapshot) {
        final online = snapshot.data ?? true;
        return ValueListenableBuilder<int>(
          valueListenable: SyncService.pendingCount,
          builder: (context, pending, _) {
            // Nothing to show: online and no pending
            if (online && pending == 0) return const SizedBox.shrink();

            final isAmber = online && pending > 0;
            final bgColor =
                isAmber ? const Color(0xFFF59E0B) : const Color(0xFFDC2626);

            final message = online
                ? 'Syncing $pending record${pending == 1 ? '' : 's'}...'
                : pending > 0
                    ? 'Offline · $pending record${pending == 1 ? '' : 's'} queued'
                    : 'You are offline — data will sync when reconnected';

            return Material(
              color: bgColor,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        online ? Icons.sync_rounded : Icons.wifi_off_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          message,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (!online || pending > 0)
                        GestureDetector(
                          onTap: online ? SyncService.flushQueue : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              online ? 'Sync Now' : 'Offline',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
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
