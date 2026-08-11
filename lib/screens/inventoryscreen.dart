//lib/screens/inventoryscreen.dart
import 'package:dfms/services/inventory_service.dart';
import 'package:flutter/material.dart';
import "../models/inventory_models.dart";
import '../services/cow_api_service.dart';
import '../models/cow_model.dart';
import 'inventory_item_details.dart';
import 'add_inventory_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({Key? key}) : super(key: key);

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<InventoryItem> _inventoryItems = [];
  List<CowData> _allCows = [];
  String _selectedCategory = 'All';
  String _transactionViewCategory = 'All';
  final List<String> _categories = [
    'All',
    'Feed',
    'Medicine',
    'Supplement',
    'Sanitation',
    'Equipment'
  ];
  bool _showLowStockOnly = false;
  bool _showTransactions = false;
  InventoryItem? _selectedItemForTransactions;
  List<Transaction> _selectedItemLoadedTxns = [];
  bool _txnsLoading = false;
  bool _isLoading = true;
  String? _errorMessage;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInventoryItems();
      _loadCows();
    });
  }

  // =============== HELPER METHODS ===============

  Widget _buildSummaryCard(
      String label, IconData icon, String value, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 8),
                Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: color)),
              ],
            ),
            const SizedBox(height: 8),
            Text(value,
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionSummaryCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Column(
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: color)),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700, color: color),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildFormField({
    required String label,
    required String hintText,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E293B))),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle:
                  const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
              border: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
            style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B)),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniSummaryItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w600, color: color)),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: color)),
      ],
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: const Color(0xFFDC2626),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    ));
  }

  void _showSuccessDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(30)),
                child:
                    const Icon(Icons.check, color: Color(0xFF16A34A), size: 30),
              ),
              const SizedBox(height: 16),
              const Text('Success!',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B))),
              const SizedBox(height: 8),
              Text(message,
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(fontSize: 14, color: Color(0xFF64748B))),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF166534),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8))),
                child: const Text('OK'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =============== API METHODS ===============

  Future<void> _loadCows() async {
    try {
      final cows = await CowApiService.getCows();
      if (mounted) setState(() => _allCows = cows);
    } catch (_) {}
  }

  Future<void> _loadInventoryItems() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final items = await InventoryService.fetchInventory();
      setState(() {
        _inventoryItems = items;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load inventory';
      });
    }
  }

  void _addNewItemFromScreen(InventoryItem newItem) {
    setState(() {
      _inventoryItems.insert(0, newItem);
    });
    _showSuccessDialog('Item added successfully!');
  }

  Future<void> _selectItemForTransactions(InventoryItem item) async {
    setState(() {
      _selectedItemForTransactions = item;
      _showTransactions = true;
      _selectedItemLoadedTxns = [];
      _txnsLoading = true;
    });
    final txns = await InventoryService.loadTransactions(item.id);
    if (!mounted) return;
    setState(() {
      _selectedItemLoadedTxns = txns;
      _txnsLoading = false;
    });
  }

  Future<void> _addTransactionToAPI() async {
    if (_selectedItemForTransactions == null) {
      _showSnackBar('No item selected');
      return;
    }

    // Controllers and state declared outside dialog so they can be cleared
    final transactionQuantityController = TextEditingController();
    final transactionReasonController = TextEditingController();
    String transactionType = 'In';
    CowData? selectedCow;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Add Transaction',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B))),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Transaction Type — uses StatefulBuilder setState so no re-open needed
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: transactionType,
                      isExpanded: true,
                      items: ['In', 'Out'].map((String type) {
                        return DropdownMenuItem<String>(
                          value: type,
                          child: Text(type,
                              style: TextStyle(
                                  color: type == 'In'
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFDC2626),
                                  fontWeight: FontWeight.w600)),
                        );
                      }).toList(),
                      onChanged: (String? newValue) {
                        // Use dialog's setState to update without closing
                        setDialogState(() => transactionType = newValue!);
                      },
                      icon: const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: Icon(Icons.arrow_drop_down,
                            color: Color(0xFF64748B)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _buildFormField(
                  label: 'Quantity',
                  hintText: 'e.g., 50',
                  controller: transactionQuantityController,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                _buildFormField(
                  label: 'Reason',
                  hintText: 'e.g., Delivery, Usage',
                  controller: transactionReasonController,
                ),
                // Cow selection — shown for Out transactions to track feed cost per cow
                if (transactionType == 'Out' && _allCows.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Assign to Cow (for feed cost tracking)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: selectedCow?.id,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'Select cow (optional)',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('— No specific cow —')),
                      ..._allCows.map((c) => DropdownMenuItem(
                        value: c.id,
                        child: Text('${c.tagNumber} (${c.breed})', style: const TextStyle(fontSize: 13)),
                      )),
                    ],
                    onChanged: (v) => setDialogState(() {
                      selectedCow = v == null ? null : _allCows.firstWhere((c) => c.id == v);
                    }),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel',
                  style: TextStyle(color: Color(0xFF64748B))),
            ),
            ElevatedButton(
              onPressed: () async {
                if (transactionQuantityController.text.isEmpty ||
                    transactionReasonController.text.isEmpty) {
                  _showSnackBar('Please fill all fields');
                  return;
                }
                final double quantity =
                    double.tryParse(transactionQuantityController.text) ?? 0;
                if (quantity <= 0) {
                  _showSnackBar('Quantity must be greater than 0');
                  return;
                }
                if (transactionType == 'Out') {
                  final item = _selectedItemForTransactions!;
                  if (quantity > item.currentStock) {
                    _showSnackBar('Cannot issue more than available stock');
                    return;
                  }
                }
                try {
                  final nav = Navigator.of(context);
                  final newStock = await InventoryService.addTransaction(
                    _selectedItemForTransactions!.id,
                    {
                      'transaction_type': transactionType,
                      'quantity': quantity,
                      'reason': transactionReasonController.text,
                      'cow_id': selectedCow?.id,
                    },
                  );
                  final newTxn = Transaction(
                    DateTime.now(),
                    transactionType,
                    quantity,
                    transactionReasonController.text,
                  );
                  setState(() {
                    _selectedItemLoadedTxns = [newTxn, ..._selectedItemLoadedTxns];
                    final index = _inventoryItems.indexWhere(
                        (item) => item.id == _selectedItemForTransactions!.id);
                    if (index != -1) {
                      final old = _inventoryItems[index];
                      final updatedItem = old.copyWith(
                        currentStock: newStock ?? (transactionType == 'In'
                            ? old.currentStock + quantity
                            : old.currentStock - quantity),
                        totalIn: transactionType == 'In' ? old.totalIn + quantity : old.totalIn,
                        totalOut: transactionType == 'Out' ? old.totalOut + quantity : old.totalOut,
                        lastUpdated: DateTime.now(),
                      );
                      _inventoryItems[index] = updatedItem;
                      _selectedItemForTransactions = updatedItem;
                    }
                  });

                  // Clear fields after success
                  transactionQuantityController.clear();
                  transactionReasonController.clear();
                  setDialogState(() => selectedCow = null);

                  nav.pop();
                  _showSuccessDialog('Transaction added successfully!');
                } catch (e) {
                  _showSnackBar('Failed to add transaction. Please try again.');
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: transactionType == 'In'
                    ? const Color(0xFF10B981)
                    : const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );

    // Dispose controllers after dialog closes
    transactionQuantityController.dispose();
    transactionReasonController.dispose();
  }

  // =============== GETTERS ===============

  List<InventoryItem> get _filteredItems {
    List<InventoryItem> items = _inventoryItems;
    if (_selectedCategory != 'All') {
      items =
          items.where((item) => item.category == _selectedCategory).toList();
    }
    if (_showLowStockOnly) {
      items =
          items.where((item) => item.currentStock < item.minThreshold).toList();
    }
    return items;
  }

  List<Transaction> get _categoryTransactions {
    List<Transaction> allTransactions = [];
    for (var item in _inventoryItems) {
      if (_transactionViewCategory == 'All' ||
          item.category == _transactionViewCategory) {
        allTransactions.addAll(item.transactions);
      }
    }
    allTransactions.sort((a, b) => b.date.compareTo(a.date));
    return allTransactions;
  }

  Map<String, dynamic> get _categorySummary {
    double totalIn = 0;
    double totalOut = 0;
    double totalOpening = 0;
    double totalClosing = 0;
    int itemCount = 0;

    List<InventoryItem> items = _transactionViewCategory == 'All'
        ? _inventoryItems
        : _inventoryItems
            .where((item) => item.category == _transactionViewCategory)
            .toList();

    for (var item in items) {
      totalOpening += item.openingBalance;
      totalClosing += item.currentStock;
      totalIn += item.totalIn;
      totalOut += item.totalOut;
      itemCount++;
    }

    return {
      'totalItems': itemCount,
      'totalOpening': totalOpening,
      'totalIn': totalIn,
      'totalOut': totalOut,
      'totalClosing': totalClosing,
    };
  }

  int get _totalItems => _inventoryItems.length;
  int get _lowStockItems => _inventoryItems
      .where((item) => item.currentStock < item.minThreshold)
      .length;

  // =============== UTILITY METHODS ===============

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'Feed':
        return const Color(0xFF3B82F6);
      case 'Medicine':
        return const Color(0xFFDC2626);
      case 'Supplement':
        return const Color(0xFF10B981);
      case 'Sanitation':
        return const Color(0xFF8B5CF6);
      case 'Equipment':
        return const Color(0xFFD97706);
      default:
        return const Color(0xFF64748B);
    }
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Feed':
        return Icons.grass;
      case 'Medicine':
        return Icons.medical_services;
      case 'Supplement':
        return Icons.spa;
      case 'Sanitation':
        return Icons.clean_hands;
      case 'Equipment':
        return Icons.build;
      default:
        return Icons.category;
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    if (difference.inDays == 0) return 'Today';
    if (difference.inDays == 1) return 'Yesterday';
    if (difference.inDays < 7) return '${difference.inDays} days ago';
    if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '$weeks ${weeks == 1 ? 'week' : 'weeks'} ago';
    }
    return '${date.day}/${date.month}/${date.year}';
  }

  // =============== UI BUILDERS ===============

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Inventory Management',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B))),
        centerTitle: true,
        actions: [
          if (_showTransactions) ...[
            IconButton(
              icon: const Icon(Icons.close, color: Color(0xFF1E293B)),
              onPressed: () {
                setState(() {
                  _showTransactions = false;
                  _selectedItemForTransactions = null;
                  _transactionViewCategory = 'All';
                });
              },
            ),
          ] else ...[
            IconButton(
              icon: const Icon(Icons.add, color: Color(0xFF1E293B)),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AddInventoryScreen(
                      onItemAdded: _addNewItemFromScreen,
                    ),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.refresh, color: Color(0xFF1E293B)),
              onPressed: _loadInventoryItems,
            ),
          ],
        ],
      ),
      body: _isLoading
          ? _buildLoadingState()
          : _errorMessage != null && _inventoryItems.isEmpty
              ? _buildErrorState()
              : SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_showTransactions &&
                            _selectedItemForTransactions != null) ...[
                          _buildItemTransactionForm(),
                          const SizedBox(height: 16),
                        ] else if (_showTransactions) ...[
                          _buildCategoryTransactionView(),
                          const SizedBox(height: 16),
                        ],

                        // Summary Cards
                        Container(
                          margin:
                              EdgeInsets.only(top: _showTransactions ? 0 : 16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2))
                            ],
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _buildSummaryCard(
                                    'Total Items',
                                    Icons.inventory,
                                    '$_totalItems',
                                    const Color(0xFF3B82F6)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildSummaryCard(
                                    'Low Stock',
                                    Icons.warning,
                                    '$_lowStockItems',
                                    const Color(0xFFD97706)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Filters
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.black.withOpacity(0.03),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2))
                            ],
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                        color: const Color(0xFFDBEAFE),
                                        borderRadius: BorderRadius.circular(8)),
                                    child: const Icon(Icons.category,
                                        color: Color(0xFF3B82F6), size: 16),
                                  ),
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Text('Category',
                                        style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF1E293B))),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: const Color(0xFFE2E8F0)),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 6),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String>(
                                          value: _selectedCategory,
                                          icon: const Icon(
                                              Icons.arrow_drop_down,
                                              color: Color(0xFF64748B),
                                              size: 20),
                                          style: const TextStyle(
                                              fontSize: 14,
                                              color: Color(0xFF1E293B),
                                              fontWeight: FontWeight.w500),
                                          onChanged: (String? newValue) {
                                            setState(() =>
                                                _selectedCategory = newValue!);
                                          },
                                          items: _categories
                                              .map((String category) =>
                                                  DropdownMenuItem<String>(
                                                    value: category,
                                                    child: Text(category),
                                                  ))
                                              .toList(),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _showLowStockOnly
                                      ? const Color(0xFFFEF3C7)
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: _showLowStockOnly
                                        ? const Color(0xFFFDE68A)
                                        : const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Checkbox(
                                      value: _showLowStockOnly,
                                      onChanged: (value) {
                                        setState(() =>
                                            _showLowStockOnly = value ?? false);
                                      },
                                      activeColor: const Color(0xFFD97706),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(4)),
                                    ),
                                    const SizedBox(width: 8),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text('Show Low Stock Only',
                                              style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600)),
                                          SizedBox(height: 2),
                                          Text('Items below minimum threshold',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color: Color(0xFF64748B))),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.filter_alt,
                                        color: Color(0xFFD97706), size: 20),
                                  ],
                                ),
                              ),
                              if (!_showTransactions) ...[
                                const SizedBox(height: 16),
                                SizedBox(
                                  height: 48,
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _showTransactions = true;
                                        _transactionViewCategory =
                                            _selectedCategory;
                                      });
                                    },
                                    icon: const Icon(Icons.history, size: 20),
                                    label: const Text(
                                        'View Category Transactions',
                                        style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF3B82F6),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Inventory Items List
                        if (_filteredItems.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(40),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              children: [
                                const Icon(Icons.inventory,
                                    size: 48, color: Color(0xFF94A3B8)),
                                const SizedBox(height: 16),
                                const Text('No items found',
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1E293B))),
                                const SizedBox(height: 8),
                                const Text(
                                    'Try changing your filters or add new items',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF64748B))),
                                const SizedBox(height: 20),
                                ElevatedButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            AddInventoryScreen(
                                          onItemAdded: _addNewItemFromScreen,
                                        ),
                                      ),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFD97706),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8)),
                                  ),
                                  child: const Text('Add New Item'),
                                ),
                              ],
                            ),
                          )
                        else
                          ..._filteredItems.map((item) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: const Color(0xFFE2E8F0)),
                                boxShadow: [
                                  BoxShadow(
                                      color: Colors.black.withOpacity(0.03),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2))
                                ],
                              ),
                              child: _buildInventoryItem(item),
                            );
                          }).toList(),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Color(0xFF3B82F6)),
          SizedBox(height: 16),
          Text('Loading inventory...',
              style: TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 14,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Color(0xFFDC2626)),
          const SizedBox(height: 16),
          Text(_errorMessage ?? 'Failed to load inventory',
              style: const TextStyle(
                  color: Color(0xFF1E293B),
                  fontSize: 16,
                  fontWeight: FontWeight.w500),
              textAlign: TextAlign.center),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadInventoryItems,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3B82F6),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: const Text('Try Again',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildItemTransactionForm() {
    final item = _selectedItemForTransactions!;
    final totalIn = item.totalIn;
    final totalOut = item.totalOut;

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                    color: const Color(0xFFDBEAFE),
                    borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.compare_arrows,
                    color: Color(0xFF3B82F6), size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B))),
                    Text('Item Transactions',
                        style:
                            TextStyle(fontSize: 12, color: Colors.grey[600])),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () {
                  setState(() {
                    _selectedItemForTransactions = null;
                    _showTransactions = false;
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                        child: _buildTransactionSummaryCard(
                            'Opening',
                            '${item.openingBalance} ${item.unit}',
                            const Color(0xFF3B82F6))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _buildTransactionSummaryCard(
                            'In',
                            '+${totalIn.toStringAsFixed(1)} ${item.unit}',
                            const Color(0xFF10B981))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _buildTransactionSummaryCard(
                            'Out',
                            '-${totalOut.toStringAsFixed(1)} ${item.unit}',
                            const Color(0xFFDC2626))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _buildTransactionSummaryCard(
                            'Closing',
                            '${item.currentStock} ${item.unit}',
                            const Color(0xFF8B5CF6))),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Closing = Opening + In - Out',
                    style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                        fontStyle: FontStyle.italic)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 40,
            child: ElevatedButton(
              onPressed: _addTransactionToAPI,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3B82F6),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add, size: 16),
                  SizedBox(width: 8),
                  Text('Add New Transaction',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_txnsLoading) ...[
            const Center(child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(color: Color(0xFF3B82F6), strokeWidth: 2),
            )),
          ] else if (_selectedItemLoadedTxns.isNotEmpty) ...[
            const Text('Transaction History',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B))),
            const SizedBox(height: 8),
            ..._selectedItemLoadedTxns.take(20).map((transaction) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: transaction.type == 'In'
                            ? const Color(0xFFD1FAE5)
                            : const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                          transaction.type == 'In' ? Icons.add : Icons.remove,
                          size: 16,
                          color: transaction.type == 'In'
                              ? const Color(0xFF10B981)
                              : const Color(0xFFDC2626)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(transaction.reason,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1E293B))),
                          const SizedBox(height: 2),
                          Text(_formatDate(transaction.date),
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFF64748B))),
                        ],
                      ),
                    ),
                    Text(
                      '${transaction.type == 'In' ? '+' : '-'}${transaction.quantity} ${item.unit}',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: transaction.type == 'In'
                              ? const Color(0xFF10B981)
                              : const Color(0xFFDC2626)),
                    ),
                  ],
                ),
              );
            }).toList(),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryTransactionView() {
    final summary = _categorySummary;
    final categoryColor = _transactionViewCategory == 'All'
        ? const Color(0xFF64748B)
        : _getCategoryColor(_transactionViewCategory);

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                    color: categoryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8)),
                child: Icon(
                    _transactionViewCategory == 'All'
                        ? Icons.category
                        : _getCategoryIcon(_transactionViewCategory),
                    color: categoryColor,
                    size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        _transactionViewCategory == 'All'
                            ? 'All Categories'
                            : '$_transactionViewCategory Category',
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B))),
                    Text('Transactions Summary',
                        style:
                            TextStyle(fontSize: 12, color: Colors.grey[600])),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _transactionViewCategory,
                      icon: const Icon(Icons.arrow_drop_down,
                          color: Color(0xFF64748B), size: 16),
                      style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF1E293B),
                          fontWeight: FontWeight.w500),
                      onChanged: (String? newValue) {
                        setState(() => _transactionViewCategory = newValue!);
                      },
                      items: _categories
                          .map((String category) => DropdownMenuItem<String>(
                              value: category, child: Text(category)))
                          .toList(),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                LayoutBuilder(builder: (context, constraints) {
                  double itemWidth = (constraints.maxWidth - 16) / 2;
                  return Wrap(spacing: 8, runSpacing: 8, children: [
                    SizedBox(
                        width: itemWidth,
                        child: _buildTransactionSummaryCard(
                            'Total Items',
                            '${summary['totalItems']}',
                            const Color(0xFF3B82F6))),
                    SizedBox(
                        width: itemWidth,
                        child: _buildTransactionSummaryCard(
                            'Opening',
                            '${summary['totalOpening'].toStringAsFixed(1)}',
                            const Color(0xFF8B5CF6))),
                    SizedBox(
                        width: itemWidth,
                        child: _buildTransactionSummaryCard(
                            'In',
                            '+${summary['totalIn'].toStringAsFixed(1)}',
                            const Color(0xFF10B981))),
                    SizedBox(
                        width: itemWidth,
                        child: _buildTransactionSummaryCard(
                            'Out',
                            '-${summary['totalOut'].toStringAsFixed(1)}',
                            const Color(0xFFDC2626))),
                    SizedBox(
                        width: itemWidth,
                        child: _buildTransactionSummaryCard(
                            'Closing',
                            '${summary['totalClosing'].toStringAsFixed(1)}',
                            const Color(0xFFD97706))),
                  ]);
                }),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Net Change',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B))),
                      Text(
                        '${(summary['totalIn'] - summary['totalOut']).toStringAsFixed(1)}',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color:
                                (summary['totalIn'] - summary['totalOut']) >= 0
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFDC2626)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_categoryTransactions.isNotEmpty) ...[
            const Text('Recent Transactions',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B))),
            const SizedBox(height: 8),
            ..._categoryTransactions.take(10).map((transaction) {
              InventoryItem? item;
              for (var invItem in _inventoryItems) {
                if (invItem.transactions.contains(transaction)) {
                  item = invItem;
                  break;
                }
              }
              return Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: transaction.type == 'In'
                              ? const Color(0xFFD1FAE5)
                              : const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                            transaction.type == 'In' ? Icons.add : Icons.remove,
                            size: 16,
                            color: transaction.type == 'In'
                                ? const Color(0xFF10B981)
                                : const Color(0xFFDC2626)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(item?.name ?? 'Unknown Item',
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1E293B))),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _getCategoryColor(
                                            item?.category ?? 'All')
                                        .withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(item?.category ?? '',
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: _getCategoryColor(
                                              item?.category ?? 'All'))),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(transaction.reason,
                                style: const TextStyle(
                                    fontSize: 12, color: Color(0xFF64748B))),
                            const SizedBox(height: 2),
                            Text(_formatDate(transaction.date),
                                style: const TextStyle(
                                    fontSize: 10, color: Color(0xFF94A3B8))),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: transaction.type == 'In'
                              ? const Color(0xFFD1FAE5)
                              : const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Icon(
                                transaction.type == 'In'
                                    ? Icons.add
                                    : Icons.remove,
                                size: 14,
                                color: transaction.type == 'In'
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFDC2626)),
                            const SizedBox(width: 4),
                            Text('${transaction.quantity} ${item?.unit ?? ''}',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: transaction.type == 'In'
                                        ? const Color(0xFF10B981)
                                        : const Color(0xFFDC2626))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  const Icon(Icons.history, size: 48, color: Color(0xFF94A3B8)),
                  const SizedBox(height: 12),
                  const Text('No Transactions Found',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B))),
                  const SizedBox(height: 4),
                  Text('No transactions for $_transactionViewCategory category',
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF94A3B8))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInventoryItem(InventoryItem item) {
    final bool isLowStock = item.currentStock < item.minThreshold;
    final Color categoryColor = _getCategoryColor(item.category);
    final double stockPercentage = item.minThreshold > 0
        ? (item.currentStock / item.minThreshold) * 100
        : 100.0;
    final totalIn = item.totalIn;
    final totalOut = item.totalOut;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => InventoryDetailsScreen(
                item: item,
                onItemUpdated: (updatedItem) {
                  setState(() {
                    final index = _inventoryItems
                        .indexWhere((i) => i.id == updatedItem.id);
                    if (index != -1) {
                      _inventoryItems[index] = updatedItem;
                    }
                  });
                },
                onItemDeleted: (itemId) {
                  setState(() {
                    _inventoryItems.removeWhere((item) => item.id == itemId);
                  });
                },
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: categoryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8)),
                    child: Icon(_getCategoryIcon(item.category),
                        color: categoryColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name,
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B))),
                        const SizedBox(height: 2),
                        Text(item.category,
                            style: TextStyle(
                                fontSize: 12,
                                color: categoryColor,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isLowStock
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(isLowStock ? 'Low Stock' : 'Good',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isLowStock
                                ? const Color(0xFF92400E)
                                : const Color(0xFF166534))),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildMiniSummaryItem('Opening',
                            '${item.openingBalance}', const Color(0xFF3B82F6)),
                        _buildMiniSummaryItem(
                            'In',
                            '+${totalIn.toStringAsFixed(1)}',
                            const Color(0xFF10B981)),
                        _buildMiniSummaryItem(
                            'Out',
                            '-${totalOut.toStringAsFixed(1)}',
                            const Color(0xFFDC2626)),
                        _buildMiniSummaryItem('Closing', '${item.currentStock}',
                            const Color(0xFF8B5CF6)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Current Stock',
                            style: TextStyle(
                                fontSize: 12, color: Color(0xFF64748B))),
                        Text('${item.currentStock} ${item.unit}',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isLowStock
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF1E293B))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Minimum Required',
                            style: TextStyle(
                                fontSize: 12, color: Color(0xFF64748B))),
                        Text('${item.minThreshold} ${item.unit}',
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      height: 6,
                      decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(3)),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor:
                            stockPercentage > 100 ? 1.0 : stockPercentage / 100,
                        child: Container(
                          decoration: BoxDecoration(
                              color: isLowStock
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFF10B981),
                              borderRadius: BorderRadius.circular(3)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Last updated: ${_formatDate(item.lastUpdated)}',
                            style: const TextStyle(
                                fontSize: 10, color: Color(0xFF94A3B8))),
                        GestureDetector(
                          onTap: () => _selectItemForTransactions(item),
                          child: const Row(
                            children: [
                              Text('Quick Transactions',
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF3B82F6),
                                      fontWeight: FontWeight.w600)),
                              SizedBox(width: 4),
                              Icon(Icons.arrow_forward,
                                  size: 12, color: Color(0xFF3B82F6)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
