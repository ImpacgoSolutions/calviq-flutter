import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/feed_nutrition_service.dart';

class FeedInventoryScreen extends StatefulWidget {
  const FeedInventoryScreen({super.key});

  @override
  State<FeedInventoryScreen> createState() => _FeedInventoryScreenState();
}

class _FeedInventoryScreenState extends State<FeedInventoryScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _search = '';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await FeedNutritionService.getFeedInventory();
    if (!mounted) return;
    setState(() {
      _items = r;
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _filtered {
    if (_search.isEmpty) return _items;
    final q = _search.toLowerCase();
    return _items.where((i) => (i['item_name'] ?? '').toString().toLowerCase().contains(q)).toList();
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final totalItems = _items.length;
    final lowStock = _items.where((i) => _n(i['current_stock']) <= _n(i['reorder_point']) && _n(i['reorder_point']) > 0).length;
    final outOfStock = _items.where((i) => _n(i['current_stock']) <= 0).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Feed Inventory & Stock',
            style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        centerTitle: true,
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: Color(0xFF166534)), onPressed: _load),
        ],
      ),
      body: Column(
        children: [
          // Source info banner
          Container(
            color: const Color(0xFFFFFBEB),
            padding: EdgeInsets.symmetric(horizontal: hp, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Color(0xFFD97706), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Stock data comes from your Inventory & Stock. To add new feed items or record stock in/out, go to:',
                    style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF92400E)),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => context.push('/inventory'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('Open Inventory',
                        style: TextStyle(fontSize: _rfs(11), color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),

          // Summary strip
          Container(
            color: Colors.white,
            padding: EdgeInsets.symmetric(horizontal: hp, vertical: 12),
            child: Row(children: [
              _summaryChip('Total Items', '$totalItems', const Color(0xFF166534), const Color(0xFFDCFCE7)),
              const SizedBox(width: 8),
              _summaryChip('Low Stock', '$lowStock', const Color(0xFFD97706), const Color(0xFFFEF3C7)),
              const SizedBox(width: 8),
              _summaryChip('Out of Stock', '$outOfStock', const Color(0xFFDC2626), const Color(0xFFFEE2E2)),
            ]),
          ),

          // Search
          Padding(
            padding: EdgeInsets.symmetric(horizontal: hp, vertical: 10),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search feed items...',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF94A3B8)),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),

          // List
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF166534)))
                : _items.isEmpty
                    ? _emptyState()
                    : _filtered.isEmpty
                        ? Center(child: Text('No items match "$_search"',
                            style: TextStyle(fontSize: _rfs(14), color: const Color(0xFF64748B))))
                        : ListView.builder(
                            padding: EdgeInsets.fromLTRB(hp, 0, hp, 16),
                            itemCount: _filtered.length,
                            itemBuilder: (_, i) => _itemCard(_filtered[i]),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72, height: 72,
              decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(36)),
              child: const Icon(Icons.inventory_2_outlined, size: 36, color: Color(0xFFD97706)),
            ),
            const SizedBox(height: 16),
            Text('No inventory items yet',
                style: TextStyle(fontSize: _rfs(17), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
            const SizedBox(height: 8),
            Text('Add your feed items (silage, hay, grain, minerals) in Inventory & Stock first. They will automatically appear here with stock tracking.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: _rfs(13), color: const Color(0xFF64748B), height: 1.5)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => context.push('/inventory'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.inventory_2),
              label: Text('Go to Inventory & Stock', style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryChip(String label, String value, Color color, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Column(children: [
          Text(value, style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: color)),
          Text(label, style: TextStyle(fontSize: _rfs(11), color: color.withValues(alpha: 0.8))),
        ]),
      ),
    );
  }

  Widget _itemCard(Map<String, dynamic> item) {
    final current = _n(item['current_stock']);
    final reorder = _n(item['reorder_point']);
    final capacity = _n(item['quantity']);
    final costPer = _n(item['cost_per_unit']);
    final used7d = _n(item['used_last_7d']);

    final isLow = current <= reorder && reorder > 0;
    final isOut = current <= 0;
    final stockColor = isOut ? const Color(0xFFDC2626) : isLow ? const Color(0xFFD97706) : const Color(0xFF166534);
    final stockBg = isOut ? const Color(0xFFFEE2E2) : isLow ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7);
    final pct = capacity > 0 ? (current / capacity).clamp(0.0, 1.0) : 0.0;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: isLow || isOut ? stockColor.withValues(alpha: 0.3) : const Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(item['item_name'] ?? '',
                style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: stockBg, borderRadius: BorderRadius.circular(20)),
              child: Text(
                isOut ? 'Out of Stock' : isLow ? 'Low Stock' : 'In Stock',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: stockColor),
              ),
            ),
          ]),
          if (item['category'] != null && item['category'].toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(item['category'], style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            ),
          const SizedBox(height: 10),
          // Stock bar
          Row(children: [
            const SizedBox(width: 56, child: Text('Stock:', style: TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 8,
                  backgroundColor: const Color(0xFFE2E8F0),
                  valueColor: AlwaysStoppedAnimation(stockColor),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text('${current.toStringAsFixed(1)} ${item['unit'] ?? 'kg'}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: stockColor)),
          ]),
          if (isOut || isLow) ...[
            const SizedBox(height: 6),
            Row(children: [
              Icon(isOut ? Icons.error_outline : Icons.warning_amber_outlined, size: 14, color: stockColor),
              const SizedBox(width: 4),
              Text(
                isOut ? 'Stock empty — reorder immediately' : 'Getting low — consider reordering soon',
                style: TextStyle(fontSize: 11, color: stockColor, fontWeight: FontWeight.w500),
              ),
            ]),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 6, children: [
            if (reorder > 0) _tag('Reorder at: ${reorder.toStringAsFixed(0)} ${item['unit'] ?? ''}', const Color(0xFFFEF3C7), const Color(0xFFD97706)),
            if (costPer > 0) _tag('₹${costPer.toStringAsFixed(2)} / ${item['unit'] ?? 'unit'}', const Color(0xFFDCFCE7), const Color(0xFF166534)),
            if (used7d > 0) _tag('Used last 7 days: ${used7d.toStringAsFixed(1)} ${item['unit'] ?? ''}', const Color(0xFFE0E7FF), const Color(0xFF4F46E5)),
          ]),
        ]),
      ),
    );
  }

  Widget _tag(String t, Color bg, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(t, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w500)));
}
