// lib/screens/herd/event_timeline_widget.dart
//
// DAIRYPRO V2 — Herd Event Timeline (Slide 4)
// Reusable: pass cowId OR calfId.
// Uses: GET /herd-events/cow/:id | /herd-events/calf/:id, paged 20 at a time
//       (PaginatedListController) with a "Load more" button — the widget is
//       embedded in profile scroll views, so no infinite scroll here.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/cow_model.dart';
import '../../services/cow_api_service.dart';
import '../../services/paginated_list_controller.dart';
import 'package:calviq/utils/app_theme.dart';

class EventTimelineWidget extends StatefulWidget {
  final String? cowId;
  final String? calfId;
  const EventTimelineWidget({super.key, this.cowId, this.calfId})
      : assert(cowId != null || calfId != null);
  @override
  State<EventTimelineWidget> createState() => _EventTimelineWidgetState();
}

class _EventTimelineWidgetState extends State<EventTimelineWidget> {
  late PaginatedListController _list;
  List<HerdEvent> _events = [];

  @override
  void initState() { super.initState(); _createList(); }

  @override
  void didUpdateWidget(covariant EventTimelineWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cowId != widget.cowId || oldWidget.calfId != widget.calfId) {
      _list.removeListener(_onListChanged);
      _list.dispose();
      _events = [];
      _createList();
    }
  }

  @override
  void dispose() {
    _list.removeListener(_onListChanged);
    _list.dispose();
    super.dispose();
  }

  void _createList() {
    _list = PaginatedListController(
      endpoint: widget.cowId != null
          ? CowApiService.cowEventsEndpoint(widget.cowId!)
          : CowApiService.calfEventsEndpoint(widget.calfId!),
      pageSize: 20,
      includeTotal: true,
    )..addListener(_onListChanged);
    // Start after the current build/initState so the listener's setState is safe.
    final list = _list;
    Future.microtask(() { if (mounted && identical(list, _list)) list.refresh(); });
  }

  void _onListChanged() {
    if (!mounted) return;
    setState(() => _events = _list.items.map(HerdEvent.fromJson).toList());
  }

  Future<void> _load() => _list.refresh();

  bool get _loading => _list.isLoading || !_list.hasStarted;
  // A failed "load more" keeps the loaded events and shows a retry button
  // in the footer; only a failed first page shows the error card.
  String? get _error => _list.hasError && _events.isEmpty ? _list.error.toString() : null;

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: Color(0xFF166534))));
    if (_error != null) return _card(Column(children: [
      Text('Failed to load timeline', style: TextStyle(color: context.textSecondary)),
      const SizedBox(height: 8), TextButton(onPressed: _load, child: const Text('Retry'))]));
    if (_events.isEmpty) return _card(Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.timeline, size: 40, color: context.textSecondary.withOpacity(0.3)),
      const SizedBox(height: 8),
      Text('No events recorded yet', style: TextStyle(color: context.textSecondary, fontSize: 14))])));

    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Flexible(child: Text('Event Timeline (${_list.total})',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimary))),
      ]),
      const SizedBox(height: 16),
      ..._events.asMap().entries.map((e) => _item(e.value, e.key == _events.length - 1 && !_list.hasNext)),
      if (_list.isLoadingMore)
        const Padding(padding: EdgeInsets.symmetric(vertical: 8),
          child: Center(child: SizedBox(width: 22, height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF166534)))))
      else if (_list.hasError)
        Center(child: TextButton(onPressed: _list.retry, child: const Text('Retry')))
      else if (_list.hasNext)
        Center(child: TextButton(onPressed: _list.loadMore, child: const Text('Load more'))),
    ]));
  }

  Widget _card(Widget child) => Container(padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE7E5E4))), child: child);

  Widget _item(HerdEvent e, bool isLast) {
    final c = _color(e.eventType);
    return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 40, child: Column(children: [
        Container(width: 28, height: 28, decoration: BoxDecoration(color: c.withOpacity(0.15), borderRadius: BorderRadius.circular(14)),
          child: Icon(_icon(e.eventType), size: 14, color: c)),
        if (!isLast) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 2), color: context.borderColor)),
      ])),
      const SizedBox(width: 8),
      Expanded(child: Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: context.bgColor, borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.neutralBgColor)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
              child: Text(e.typeLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c))),
            const Spacer(),
            Flexible(child: Text(DateFormat('dd MMM yy, HH:mm').format(e.eventDate),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)))),
          ]),
          if (e.payload.isNotEmpty) ...[const SizedBox(height: 6), Wrap(spacing: 8, runSpacing: 4,
            children: _payloadItems(e).map((t) => Text(t, style: TextStyle(fontSize: 12, color: context.textSecondary))).toList())],
          if (e.notes != null && e.notes!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4),
            child: Text(e.notes!, style: TextStyle(fontSize: 12, color: context.textSecondary, fontStyle: FontStyle.italic))),
          if (e.recordedByName != null) Padding(padding: const EdgeInsets.only(top: 4),
            child: Text('by ${e.recordedByName}', style: const TextStyle(fontSize: 10, color: Color(0xFF9CA3AF)))),
        ]))),
    ]));
  }

  List<String> _payloadItems(HerdEvent e) {
    final p = e.payload;
    final items = <String>[];
    if (p['calving_ease'] != null) items.add('Ease: ${p['calving_ease']}/5');
    if (p['calf_tag'] != null) items.add('Calf: ${p['calf_tag']}');
    if (p['reason'] != null) items.add('Reason: ${p['reason']}');
    if (p['buyer'] != null) items.add('Buyer: ${p['buyer']}');
    if (p['price'] != null) items.add('Price: ₹${p['price']}');
    if (p['intensity'] != null) items.add('Intensity: ${p['intensity']}/3');
    if (p['signs'] is List) items.add('Signs: ${(p['signs'] as List).join(', ')}');
    if (p['service_type'] != null) items.add('Type: ${p['service_type']}');
    if (p['bull_code'] != null) items.add('Bull: ${p['bull_code']}');
    if (p['technician'] != null) items.add('Tech: ${p['technician']}');
    if (p['result'] != null) items.add('Result: ${p['result']}');
    if (p['method'] != null) items.add('Method: ${p['method']}');
    if (p['bcs_score'] != null) items.add('BCS: ${p['bcs_score']}');
    if (p['lameness_score'] != null) items.add('Lameness: ${p['lameness_score']}');
    if (p['weight_kg'] != null) items.add('Weight: ${p['weight_kg']}kg');
    if (p['volume_l'] != null) items.add('Volume: ${p['volume_l']}L');
    if (p['to_paddock'] != null) items.add('To: ${p['to_paddock']}');
    if (p['from_paddock'] != null) items.add('From: ${p['from_paddock']}');
    if (p['from_status'] != null && p['to_status'] != null) items.add('${p['from_status']} → ${p['to_status']}');
    return items;
  }

  Color _color(String t) => {
    'birth': Color(0xFFEC4899), 'calving': Color(0xFF059669), 'dry_off': Color(0xFFF59E0B),
    'culling': Color(0xFFDC2626), 'sale': Color(0xFF3B82F6), 'death': context.textPrimary,
    'heat_detected': Color(0xFFEF4444), 'ai_service': Color(0xFF6366F1), 'natural_service': Color(0xFF6366F1),
    'pregnancy_check_positive': Color(0xFF7C3AED), 'pregnancy_check_negative': Color(0xFFDC2626),
    'bcs_scored': Color(0xFF0EA5E9), 'weight_recorded': Color(0xFF3B82F6), 'movement': Color(0xFF14B8A6),
    'colostrum_given': Color(0xFFF59E0B), 'weaning': Color(0xFF8B5CF6),
  }[t] ?? context.textSecondary;

  IconData _icon(String t) => const {
    'birth': Icons.child_care, 'calving': Icons.child_friendly, 'dry_off': Icons.wb_sunny,
    'culling': Icons.remove_circle, 'sale': Icons.sell, 'death': Icons.dangerous,
    'heat_detected': Icons.whatshot, 'ai_service': Icons.science, 'natural_service': Icons.pets,
    'pregnancy_check_positive': Icons.check_circle, 'pregnancy_check_negative': Icons.cancel,
    'bcs_scored': Icons.analytics, 'weight_recorded': Icons.monitor_weight, 'movement': Icons.swap_horiz,
    'colostrum_given': Icons.local_drink, 'weaning': Icons.no_food,
  }[t] ?? Icons.circle;
}
