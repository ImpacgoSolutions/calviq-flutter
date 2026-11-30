import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../services/connectivity_service.dart';
import '../../services/sync_service.dart';

/// Everything saved on this device that the server has not accepted yet:
/// waiting (offline / temporary error / login expired) and failed (rejected by
/// the server, with its reason). Nothing here is removed unless the user taps
/// Discard. Texts: sync_* keys in assets/translations (16 languages).
class PendingSyncScreen extends StatefulWidget {
  const PendingSyncScreen({super.key});

  @override
  State<PendingSyncScreen> createState() => _PendingSyncScreenState();
}

String _t(String key, [List<Object>? args]) => key.tr(args: args?.map((a) => '$a').toList());

class _PendingSyncScreenState extends State<PendingSyncScreen> {
  List<Map<String, dynamic>> _ops = [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ops = await SyncService.store.allOps();
    if (!mounted) return;
    setState(() {
      _ops = ops;
      _loading = false;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      await _load();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendNow() => _run(() async {
        final r = await SyncService.flushQueue();
        if (!mounted) return;
        final msg = switch (r.stoppedBy) {
          SyncStop.offline => _t('sync_msg_offline'),
          SyncStop.loginRequired => _t('sync_msg_login'),
          SyncStop.temporaryError => _t('sync_msg_busy'),
          SyncStop.none => r.sent > 0 || r.failed > 0
              ? _t('sync_msg_sent', [r.sent, r.failed])
              : _t('sync_msg_nothing'),
        };
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      });

  Future<void> _discard(Map<String, dynamic> op) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('sync_discard_q')),
        content: Text(_t('sync_discard_body', [describeOp(op)])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_t('sync_keep'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(_t('sync_discard')),
          ),
        ],
      ),
    );
    if (ok == true) await _run(() => SyncService.discard(op['id'] as int));
  }

  @override
  Widget build(BuildContext context) {
    final failed = _ops.where((o) => o['status'] == 'failed').length;
    final waiting = _ops.length - failed;
    return Scaffold(
      appBar: AppBar(title: Text(_t('sync_title'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _Summary(waiting: waiting, failed: failed),
                  ValueListenableBuilder<bool>(
                    valueListenable: SyncService.needsLogin,
                    builder: (_, needsLogin, __) => needsLogin
                        ? _Note(icon: Icons.lock_clock, color: const Color(0xFFB45309), text: _t('sync_login_note'))
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy || waiting == 0 ? null : _sendNow,
                        icon: const Icon(Icons.sync),
                        label: Text(_t('sync_send_now'), overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    if (failed > 0) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : () => _run(SyncService.retryAllFailed),
                          icon: const Icon(Icons.replay),
                          label: Text(_t('sync_retry_failed', [failed]), overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 12),
                  if (_ops.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 48),
                      child: Center(child: Text(_t('sync_all_saved'), textAlign: TextAlign.center)),
                    ),
                  for (final op in _ops)
                    _OpTile(
                      op: op,
                      busy: _busy,
                      onRetry: () => _run(() => SyncService.retryFailed(op['id'] as int)),
                      onDiscard: () => _discard(op),
                    ),
                ],
              ),
            ),
    );
  }
}

/// "Milk entry · Save · <tag> · <date>" … from the queued request.
String describeOp(Map<String, dynamic> op) {
  final method = (op['method'] as String?) ?? '';
  final endpoint = ((op['endpoint'] as String?) ?? '').split('?').first;
  final first = endpoint.split('/').where((p) => p.isNotEmpty).firstOrNull ?? '';
  const names = {
    'milk': 'sync_rec_milk', 'cows': 'sync_rec_cow', 'calves': 'sync_rec_calf',
    'vaccinations': 'sync_rec_vaccination', 'treatments': 'sync_rec_treatment', 'tasks': 'sync_rec_task',
    'inventory': 'sync_rec_inventory', 'blocks': 'sync_rec_block', 'feed': 'sync_rec_feed',
    'healthissue': 'sync_rec_health', 'issues': 'sync_rec_health', 'mastitis': 'sync_rec_health',
    'scc': 'sync_rec_health', 'bcs': 'sync_rec_health', 'finance': 'sync_rec_finance',
  };
  final what = _t(names[first] ?? 'sync_rec_other');
  final verb = switch (method) {
    'POST' => _t('sync_verb_save'),
    'PUT' || 'PATCH' => _t('sync_verb_update'),
    'DELETE' => _t('sync_verb_delete'),
    _ => method,
  };
  String extra = '';
  try {
    final p = op['payload'] is String ? jsonDecode(op['payload'] as String) : null;
    if (p is Map) {
      final tag = p['cow_tag'] ?? p['tag_number'] ?? p['cowTag'] ?? p['title'] ?? p['name'] ?? p['vaccineName'];
      final date = p['date'] ?? p['entry_date'] ?? p['due_date'] ?? p['scheduledDate'];
      extra = [if (tag != null) '$tag', if (date != null) '$date'].join(' · ');
    }
  } catch (_) {}
  return extra.isEmpty ? '$what · $verb' : '$what · $verb · $extra';
}

class _OpTile extends StatelessWidget {
  const _OpTile({required this.op, required this.busy, required this.onRetry, required this.onDiscard});
  final Map<String, dynamic> op;
  final bool busy;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final failed = op['status'] == 'failed';
    final created = DateTime.fromMillisecondsSinceEpoch((op['created_at'] as int?) ?? 0);
    final err = op['last_error'] as String?;
    final retries = (op['retry_count'] as int?) ?? 0;
    final color = failed ? Colors.red.shade700 : Colors.amber.shade800;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(failed ? Icons.error_outline : Icons.schedule, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(describeOp(op), style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
          const SizedBox(height: 4),
          Text(
            [
              _t(failed ? 'sync_not_accepted' : 'sync_waiting'),
              _t('sync_saved_ago', [_ago(created)]),
              if (!failed && retries > 0) _t('sync_attempts', [retries]),
            ].join(' · '),
            style: TextStyle(fontSize: 12, color: color),
          ),
          if (err != null && err.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(err, style: const TextStyle(fontSize: 12)),
            ),
          Wrap(alignment: WrapAlignment.end, children: [
            if (failed)
              TextButton.icon(onPressed: busy ? null : onRetry, icon: const Icon(Icons.replay, size: 18), label: Text(_t('sync_retry'))),
            TextButton.icon(
              onPressed: busy ? null : onDiscard,
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(_t('sync_discard')),
              style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
            ),
          ]),
        ]),
      ),
    );
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return _t('sync_just_now');
    if (d.inHours < 1) return _t('sync_min_ago', [d.inMinutes]);
    if (d.inDays < 1) return _t('sync_h_ago', [d.inHours]);
    return _t('sync_d_ago', [d.inDays]);
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.waiting, required this.failed});
  final int waiting;
  final int failed;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: ConnectivityService.stream,
      initialData: ConnectivityService.isOnline,
      builder: (_, s) => _Note(
        icon: s.data == true ? Icons.cloud_done_outlined : Icons.wifi_off_rounded,
        color: failed > 0 ? Colors.red.shade700 : const Color(0xFF0F766E),
        text: '${_t('sync_summary', [waiting, failed])} '
            '${_t(s.data == true ? 'sync_online' : 'sync_offline_note')} '
            '${_t('sync_kept_note')}',
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ]),
    );
  }
}
