import "package:calviq/models/inventory_item.dart";
import "package:calviq/services/inventory_service.dart";
import 'package:flutter/material.dart';

class AddInventoryScreen extends StatefulWidget {
  final Function(InventoryItem) onItemAdded;

  const AddInventoryScreen({super.key, required this.onItemAdded});

  @override
  State<AddInventoryScreen> createState() => _AddInventoryScreenState();
}

class _AddInventoryScreenState extends State<AddInventoryScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _currentStockController = TextEditingController();
  final TextEditingController _minThresholdController = TextEditingController();
  final TextEditingController _openingBalanceController =
      TextEditingController();

  String _selectedFormCategory = 'Feed';
  String _selectedUnit = 'kg';
  bool _isLoading = false;

  final List<String> _units = [
    'kg',
    'L',
    'units',
    'doses',
    'pairs',
    'sets',
    'boxes',
    'bags'
  ];

  double get _horizontalPadding {
    final width = MediaQuery.of(context).size.width;
    return width > 800 ? 32.0 : 16.0;
  }

  double _responsiveFontSize(double baseSize) {
    final width = MediaQuery.of(context).size.width;
    if (width > 800) return baseSize * 1.1;
    return baseSize;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currentStockController.dispose();
    _minThresholdController.dispose();
    _openingBalanceController.dispose();
    super.dispose();
  }

  // ================================
  // CLEAR FORM — resets ALL fields
  // ================================
  void _clearForm() {
    setState(() {
      _selectedFormCategory = 'Feed';
      _selectedUnit = 'kg';
    });
    _nameController.clear();
    _currentStockController.clear();
    _minThresholdController.clear();
    _openingBalanceController.clear();
  }

  Future<void> _addNewItemToAPI() async {
    if (_nameController.text.isEmpty ||
        _currentStockController.text.isEmpty ||
        _minThresholdController.text.isEmpty ||
        _openingBalanceController.text.isEmpty) {
      _showSnackBar("Please fill all fields");
      return;
    }

    final double currentStock =
        double.tryParse(_currentStockController.text) ?? 0;
    final double minThreshold =
        double.tryParse(_minThresholdController.text) ?? 0;
    final double openingBalance =
        double.tryParse(_openingBalanceController.text) ?? 0;

    if (currentStock < 0 || minThreshold < 0 || openingBalance < 0) {
      _showSnackBar("Values cannot be negative");
      return;
    }

    setState(() => _isLoading = true);

    try {
      final newItem = await InventoryService.addItem({
        "name": _nameController.text,
        "category": _selectedFormCategory,
        "opening_balance": openingBalance,
        "current_stock": currentStock,
        "min_threshold": minThreshold,
        "unit": _selectedUnit,
      });

      widget.onItemAdded(newItem as InventoryItem);

      if (mounted) {
        _clearForm(); // ← Clear immediately on success
        _showSnackBar("Item added successfully");
        Navigator.pop(context);
      }
    } catch (e) {
      print('Error adding item: $e');
      if (mounted) _showSnackBar("Failed to add item: ${e.toString()}");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildField(String label, TextEditingController controller,
      {TextInputType type = TextInputType.text}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: _responsiveFontSize(14))),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: type,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          style: TextStyle(fontSize: _responsiveFontSize(16)),
        ),
      ],
    );
  }

  Widget _buildDropdown(String label, String value, List<String> items,
      Function(String?) onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: _responsiveFontSize(14))),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: value,
          items: items
              .map((e) => DropdownMenuItem(
                  value: e,
                  child: Text(e,
                      style: TextStyle(fontSize: _responsiveFontSize(14)))))
              .toList(),
          onChanged: onChanged,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text("Add Inventory Item",
              style: TextStyle(fontSize: _responsiveFontSize(20)))),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Padding(
                  padding: EdgeInsets.all(_horizontalPadding),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        _buildField("Item Name", _nameController),
                        const SizedBox(height: 12),
                        _buildDropdown(
                            "Category",
                            _selectedFormCategory,
                            [
                              'Feed',
                              'Medicine',
                              'Supplement',
                              'Sanitation',
                              'Equipment'
                            ],
                            (v) => setState(() => _selectedFormCategory = v!)),
                        const SizedBox(height: 12),
                        _buildField(
                            "Opening Balance", _openingBalanceController,
                            type: TextInputType.number),
                        const SizedBox(height: 12),
                        _buildField("Current Stock", _currentStockController,
                            type: TextInputType.number),
                        const SizedBox(height: 12),
                        _buildField("Min Threshold", _minThresholdController,
                            type: TextInputType.number),
                        const SizedBox(height: 12),
                        _buildDropdown("Unit", _selectedUnit, _units,
                            (v) => setState(() => _selectedUnit = v!)),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _addNewItemToAPI,
                            style: ElevatedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14)),
                            child: Text("Add Item",
                                style: TextStyle(
                                    fontSize: _responsiveFontSize(16),
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
