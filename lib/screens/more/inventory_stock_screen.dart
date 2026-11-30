//lib/screens/more/inventory_stock_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../utils/app_theme.dart';
import '../../models/inventory_models.dart';
import '../../controllers/inventory_controller.dart';
import '../../services/inventory_service.dart';
import '../../widgets/empty_state.dart';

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
    if (!mounted) return;
    setState(() {
      _items = items;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,

      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,

        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => context.pop(),
        ),

        title: Text(
          'Inventory & Stock',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),

        actions: [
          IconButton(
            icon: Icon(Icons.add, color: context.textPrimary),
            onPressed: () => context.push('/more/inventory-add'),
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _loadInventory,
        color: const Color(0xFF166634),
        child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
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
      ),
    );
  }

  Widget _buildOverview() {

final lowStock =
    _items.where((i) => i.currentStock <= i.minThreshold).length;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.neutralBgColor),
      ),

      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.analytics, color: Color(0xFFD97706)),
              const SizedBox(width: 12),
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

              Expanded(
                child: _StatItem(
                    'To Order',
                    '$lowStock items',
                    const Color(0xFFF59E0B)),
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
          const EmptyStateWidget(
            icon: Icons.inventory_2_outlined,
            title: 'No Stock Records',
            subtitle: 'Inventory stock levels and transaction history will appear here.',
          )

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
      color: context.cardColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: context.neutralBgColor),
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
    final lowStockItems =
        _items.where((i) => i.currentStock <= i.minThreshold).toList();

    return ElevatedButton.icon(
      onPressed: () => _showReorderSheet(lowStockItems),
      icon: const Icon(Icons.shopping_cart_outlined, color: Colors.white, size: 18),
      label: Text(
        lowStockItems.isEmpty
            ? 'Place Reorder'
            : 'Place Reorder (${lowStockItems.length} items)',
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFD97706),
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _showReorderSheet(List<InventoryItem> lowStockItems) async {
    if (lowStockItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('All items are sufficiently stocked'),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
      return;
    }

    // Build initial quantity map: suggest enough to reach 2× threshold
    final Map<String, TextEditingController> controllers = {
      for (final item in lowStockItems)
        item.id: TextEditingController(
          text: ((item.minThreshold * 2) - item.currentStock)
              .ceil()
              .clamp(1, 9999)
              .toString(),
        ),
    };

    bool submitting = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Container(
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              left: 16,
              right: 16,
              top: 8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: context.borderColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.shopping_cart_outlined,
                          color: Color(0xFFD97706), size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Place Reorder',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary,
                            ),
                          ),
                          Text(
                            '${lowStockItems.length} item${lowStockItems.length == 1 ? '' : 's'} below threshold',
                            style: TextStyle(
                                fontSize: 12, color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: context.textSecondary),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Item list
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.45,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: lowStockItems.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final item = lowStockItems[i];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.bgColor,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Stock: ${item.currentStock.toStringAsFixed(1)} ${item.unit}  •  Min: ${item.minThreshold.toStringAsFixed(1)}',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: const Color(0xFFEF4444)),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Quantity stepper
                            Row(
                              children: [
                                _stepperButton(
                                  icon: Icons.remove,
                                  onTap: () {
                                    final val =
                                        int.tryParse(controllers[item.id]!.text) ?? 1;
                                    if (val > 1) {
                                      setSheetState(() =>
                                          controllers[item.id]!.text =
                                              (val - 1).toString());
                                    }
                                  },
                                ),
                                SizedBox(
                                  width: 52,
                                  child: TextField(
                                    controller: controllers[item.id],
                                    textAlign: TextAlign.center,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly
                                    ],
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: context.textPrimary),
                                    decoration: InputDecoration(
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(6),
                                        borderSide:
                                            BorderSide(color: context.borderColor),
                                      ),
                                      contentPadding:
                                          const EdgeInsets.symmetric(vertical: 8),
                                      isDense: true,
                                    ),
                                    onChanged: (_) => setSheetState(() {}),
                                  ),
                                ),
                                _stepperButton(
                                  icon: Icons.add,
                                  onTap: () {
                                    final val =
                                        int.tryParse(controllers[item.id]!.text) ?? 1;
                                    setSheetState(() =>
                                        controllers[item.id]!.text =
                                            (val + 1).toString());
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(width: 4),
                            Text(
                              item.unit,
                              style: TextStyle(
                                  fontSize: 11, color: context.textSecondary),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),

                // Confirm button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            setSheetState(() => submitting = true);
                            try {
                              for (final item in lowStockItems) {
                                final qty =
                                    int.tryParse(controllers[item.id]!.text) ?? 1;
                                await InventoryService.addTransaction(item.id, {
                                  'transaction_type': 'Reorder',
                                  'quantity': qty,
                                  'reason':
                                      'Reorder placed: $qty ${item.unit} of ${item.name}',
                                });
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        'Reorder placed for ${lowStockItems.length} item${lowStockItems.length == 1 ? '' : 's'}'),
                                    backgroundColor: const Color(0xFF10B981),
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8)),
                                  ),
                                );
                              }
                            } catch (_) {
                              setSheetState(() => submitting = false);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content:
                                        const Text('Failed to place reorder'),
                                    backgroundColor: const Color(0xFFEF4444),
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8)),
                                  ),
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Text(
                            'Confirm Reorder',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    for (final c in controllers.values) {
      c.dispose();
    }
  }

  Widget _stepperButton({required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: context.borderColor.withOpacity(0.4),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 16, color: context.textPrimary),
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
