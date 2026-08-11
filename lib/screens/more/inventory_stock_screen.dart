//lib/screens/more/inventory_stock_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../utils/constants.dart';
import '../../models/inventory_models.dart';
import '../../controllers/inventory_controller.dart';

class InventoryStockScreen extends StatefulWidget {
  const InventoryStockScreen({super.key});

  @override
  State<InventoryStockScreen> createState() => _InventoryStockScreenState();
}

class _InventoryStockScreenState extends State<InventoryStockScreen> {

  List<InventoryItem> _items = [];

  @override
  void initState() {
    super.initState();
    _loadInventory();
  }

  Future<void> _loadInventory() async {
    final items = await InventoryController.getInventoryItems();

    setState(() {
      _items = items;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,

        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => context.pop(),
        ),

        title: const Text(
          'Inventory & Stock',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),

        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Color(0xFF1E293B)),
            onPressed: () => context.push('/more/inventory-add'),
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [

            _buildOverview(),

            const SizedBox(height: 20),

            _buildInventoryList(),

            const SizedBox(height: 24),

            _buildReorderButton(),

          ],
        ),
      ),
    );
  }

  Widget _buildOverview() {

final lowStock =
    _items.where((i) => i.currentStock <= i.minThreshold).length;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF3F4F6)),
      ),

      child: Column(
        children: [
          const Row(
            children: [
              Icon(Icons.analytics, color: Color(0xFFD97706)),
              SizedBox(width: 12),
              Text(
                'Stock Overview',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            children: [

              Expanded(
                child: _StatItem(
                    'Low Stock',
                    '$lowStock items',
                    const Color(0xFFEF4444)),
              ),

              Expanded(
                child: _StatItem(
                    'In Stock',
                    '${_items.length} items',
                    const Color(0xFF10B981)),
              ),

              const Expanded(
                child: _StatItem(
                    'To Order',
                    '—',
                    Color(0xFFF59E0B)),
              ),
            ],
          ),
        ],
      ),
    );
  }
  Widget _buildInventoryList() {

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [

        const Text(
          'INVENTORY ITEMS',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700),
        ),

        const SizedBox(height: 12),

        if (_items.isEmpty)
          const Center(child: Text('No inventory items'))

        else
          ..._items.map(_buildItem).toList(),
      ],
    );
  }

Widget _buildItem(InventoryItem item) {

  final bool isLowStock = item.currentStock <= item.minThreshold;

  final Color color = isLowStock
      ? const Color(0xFFEF4444)
      : const Color(0xFF10B981);

  final String status = isLowStock ? "Low" : "Good";

  final String quantity =
      "${item.currentStock.toStringAsFixed(1)} ${item.unit}";

  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),

    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFF3F4F6)),
    ),

    child: Row(
      children: [

        const Icon(Icons.inventory, color: Color(0xFFD97706)),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              Text(
                item.name,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),

              Text(
                '${item.category} • $quantity',
                style: const TextStyle(fontSize: 12),
              ),

            ],
          ),
        ),

        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: 12, vertical: 6),

          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color),
          ),

          child: Text(
            status,
            style: TextStyle(color: color),
          ),
        ),
      ],
    ),
  );
}
  Widget _buildReorderButton() {

    return ElevatedButton(
      onPressed: () {},

      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFD97706),

        padding:
            const EdgeInsets.symmetric(vertical: 16),

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      child: const Text(
        'Place Reorder',
        style: TextStyle(color: Colors.white),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {

  final String label;
  final String value;
  final Color color;

  const _StatItem(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {

    return Column(
      children: [

        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 4),

        Text(label,
            style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}