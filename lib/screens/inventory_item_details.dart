// //lib/screens/inventory_item_details.dart
// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:http/http.dart' as http;
// import 'package:intl/intl.dart';
// import '../models/inventory_models.dart';
// import '../services/inventory_service.dart';

// // Inventory Details Screen
// class InventoryDetailsScreen extends StatefulWidget {
//   final InventoryItem item;
//   final Function(InventoryItem) onItemUpdated;
//   final Function(String) onItemDeleted;

//   const InventoryDetailsScreen({
//     Key? key,
//     required this.item,
//     required this.onItemUpdated,
//     required this.onItemDeleted,
//   }) : super(key: key);

//   @override
//   State<InventoryDetailsScreen> createState() => _InventoryDetailsScreenState();
// }

// class _InventoryDetailsScreenState extends State<InventoryDetailsScreen> {
//   late InventoryItem _item;
//   bool _showEditForm = false;
//   bool _showTransactionForm = false;

//   // Form controllers for editing
//   final TextEditingController _nameController = TextEditingController();
//   final TextEditingController _currentStockController = TextEditingController();
//   final TextEditingController _minThresholdController = TextEditingController();
//   final TextEditingController _openingBalanceController = TextEditingController();
//   String _selectedCategory = 'Feed';
//   String _selectedUnit = 'kg';

//   // Transaction form controllers
//   final TextEditingController _transactionQuantityController = TextEditingController();
//   final TextEditingController _transactionReasonController = TextEditingController();
//   String _transactionType = 'In';

//   final List<String> _categories = ['Feed', 'Medicine', 'Supplement', 'Sanitation', 'Equipment'];
//   final List<String> _units = ['kg', 'L', 'units', 'doses', 'pairs', 'sets', 'boxes', 'bags'];
//   final List<String> _transactionTypes = ['In', 'Out'];

//   @override
//   void initState() {
//     super.initState();
//     _item = widget.item;
//     _initializeFormControllers();
//   }

//   void _initializeFormControllers() {
//     _nameController.text = _item.name;
//     _currentStockController.text = _item.currentStock.toString();
//     _minThresholdController.text = _item.minThreshold.toString();
//     _openingBalanceController.text = _item.openingBalance.toString();
//     _selectedCategory = _item.category;
//     _selectedUnit = _item.unit;
//   }

//   double _parseDouble(dynamic value) {
//     if (value == null) return 0.0;
//     if (value is num) return value.toDouble();
//     if (value is String) return double.tryParse(value) ?? 0.0;
//     return 0.0;
//   }

// Future<void> _updateItemInAPI() async {

//   if (_nameController.text.isEmpty ||
//       _currentStockController.text.isEmpty ||
//       _minThresholdController.text.isEmpty ||
//       _openingBalanceController.text.isEmpty) {

//     _showSnackBar('Please fill all fields');
//     return;
//   }

//   final double currentStock =
//       double.tryParse(_currentStockController.text) ?? 0;

//   final double minThreshold =
//       double.tryParse(_minThresholdController.text) ?? 0;

//   final double openingBalance =
//       double.tryParse(_openingBalanceController.text) ?? 0;

//   if (currentStock <= 0 || minThreshold <= 0 || openingBalance < 0) {
//     _showSnackBar(
//         'Stock, threshold, and opening balance must be valid numbers');
//     return;
//   }

//   try {

//     /// CALL SERVICE (Backend separated)
//     await InventoryService.updateItem(
//       _item.id,
//       {
//         'name': _nameController.text,
//         'category': _selectedCategory,
//         'current_stock': currentStock,
//         'min_threshold': minThreshold,
//         'unit': _selectedUnit,
//         'opening_balance': openingBalance,
//       },
//     );

//     /// UPDATE UI STATE
//     final updatedItem = InventoryItem(
//       id: _item.id,
//       name: _nameController.text,
//       category: _selectedCategory,
//       currentStock: currentStock,
//       unit: _selectedUnit,
//       minThreshold: minThreshold,
//       lastUpdated: DateTime.now(),
//       openingBalance: openingBalance,
//       transactions: _item.transactions,
//     );

//     setState(() {
//       _item = updatedItem;
//       _showEditForm = false;
//     });

//     widget.onItemUpdated(updatedItem);

//     _showSuccessDialog('Item updated successfully!');

//   } catch (e) {

//     print('Error updating item: $e');

//     _showSnackBar('Failed to update item. Please try again.');

//   }
// }
// Future<void> _addTransactionToAPI() async {

//   if (_transactionQuantityController.text.isEmpty ||
//       _transactionReasonController.text.isEmpty) {
//     _showSnackBar('Please fill all fields');
//     return;
//   }

//   final double quantity =
//       double.tryParse(_transactionQuantityController.text) ?? 0;

//   if (quantity <= 0) {
//     _showSnackBar('Quantity must be greater than 0');
//     return;
//   }

//   if (_transactionType == 'Out') {
//     if (quantity > _item.currentStock) {
//       _showSnackBar('Cannot issue more than available stock');
//       return;
//     }
//   }

//   try {

//     /// CALL SERVICE
//     await InventoryService.addTransaction(
//       _item.id,
//       {
//         'transaction_type': _transactionType,
//         'quantity': quantity,
//         'reason': _transactionReasonController.text,
//       },
//     );

//     final transaction = Transaction(
//       DateTime.now(),
//       _transactionType,
//       quantity,
//       _transactionReasonController.text,
//     );

//     final updatedItem = InventoryItem(
//       id: _item.id,
//       name: _item.name,
//       category: _item.category,
//       currentStock: _transactionType == 'In'
//           ? _item.currentStock + quantity
//           : _item.currentStock - quantity,
//       unit: _item.unit,
//       minThreshold: _item.minThreshold,
//       lastUpdated: DateTime.now(),
//       openingBalance: _item.openingBalance,
//       transactions: [..._item.transactions, transaction],
//     );

//     setState(() {
//       _item = updatedItem;
//       _showTransactionForm = false;
//       _transactionQuantityController.clear();
//       _transactionReasonController.clear();
//     });

//     widget.onItemUpdated(updatedItem);

//     _showSuccessDialog('Transaction added successfully!');

//   } catch (e) {

//     print('Error adding transaction: $e');

//     _showSnackBar('Failed to add transaction. Please try again.');
//   }
// }
//   void _showDeleteConfirmation() {
//     showDialog(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: const Text('Delete Item'),
//         content: Text('Are you sure you want to delete "${_item.name}"?'),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.pop(context),
//             child: const Text('Cancel'),
//           ),
//           TextButton(
//   onPressed: () async {

//     Navigator.pop(context);

//     try {

//       await InventoryService.deleteItem(_item.id);

//       widget.onItemDeleted(_item.id);

//       Navigator.pop(context);

//       _showSuccessDialog('Item deleted successfully!');

//     } catch (e) {

//       print('Error deleting item: $e');

//       _showSnackBar('Failed to delete item. Please try again.');
//     }

//   },
//   child: const Text(
//     'Delete',
//     style: TextStyle(color: Colors.red),
//   ),
// ),
//         ],
//       ),
//     );
//   }

//   void _showSnackBar(String message) {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text(message),
//         backgroundColor: const Color(0xFFDC2626),
//         behavior: SnackBarBehavior.floating,
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
//         margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
//       ),
//     );
//   }

//   void _showSuccessDialog(String message) {
//     showDialog(
//       context: context,
//       builder: (context) => Dialog(
//         backgroundColor: Colors.white,
//         shape: RoundedRectangleBorder(
//           borderRadius: BorderRadius.circular(16),
//         ),
//         child: Padding(
//           padding: const EdgeInsets.all(20),
//           child: Column(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               Container(
//                 width: 60,
//                 height: 60,
//                 decoration: BoxDecoration(
//                   color: context.successBorderColor,
//                   borderRadius: BorderRadius.circular(30),
//                 ),
//                 child: const Icon(
//                   Icons.check,
//                   color: Color(0xFF16A34A),
//                   size: 30,
//                 ),
//               ),
//               const SizedBox(height: 16),
//               const Text(
//                 'Success!',
//                 style: TextStyle(
//                   fontSize: 18,
//                   fontWeight: FontWeight.w700,
//                   color: Color(0xFF1E293B),
//                 ),
//               ),
//               const SizedBox(height: 8),
//               Text(
//                 message,
//                 textAlign: TextAlign.center,
//                 style: const TextStyle(
//                   fontSize: 14,
//                   color: Color(0xFF64748B),
//                 ),
//               ),
//               const SizedBox(height: 20),
//               ElevatedButton(
//                 onPressed: () => Navigator.pop(context),
//                 style: ElevatedButton.styleFrom(
//                   backgroundColor: const Color(0xFF166534),
//                   foregroundColor: Colors.white,
//                   shape: RoundedRectangleBorder(
//                     borderRadius: BorderRadius.circular(8),
//                   ),
//                 ),
//                 child: const Text('OK'),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildFormField({
//     required String label,
//     required String hintText,
//     required TextEditingController controller,
//     TextInputType keyboardType = TextInputType.text,
//   }) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           label,
//           style: const TextStyle(
//             fontSize: 14,
//             fontWeight: FontWeight.w600,
//             color: Color(0xFF1E293B),
//           ),
//         ),
//         const SizedBox(height: 6),
//         Container(
//           decoration: BoxDecoration(
//             color: const Color(0xFFF8FAFC),
//             borderRadius: BorderRadius.circular(8),
//             border: Border.all(color: const Color(0xFFE2E8F0)),
//           ),
//           child: TextField(
//             controller: controller,
//             keyboardType: keyboardType,
//             decoration: InputDecoration(
//               hintText: hintText,
//               hintStyle: const TextStyle(
//                 color: Color(0xFF94A3B8),
//                 fontSize: 14,
//               ),
//               border: InputBorder.none,
//               contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
//             ),
//             style: const TextStyle(
//               fontSize: 14,
//               color: Color(0xFF1E293B),
//             ),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildDropdownForm({
//     required String label,
//     required String value,
//     required List<String> items,
//     required Function(String?) onChanged,
//   }) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           label,
//           style: const TextStyle(
//             fontSize: 14,
//             fontWeight: FontWeight.w600,
//             color: Color(0xFF1E293B),
//           ),
//         ),
//         const SizedBox(height: 6),
//         Container(
//           decoration: BoxDecoration(
//             color: const Color(0xFFF8FAFC),
//             borderRadius: BorderRadius.circular(8),
//             border: Border.all(color: const Color(0xFFE2E8F0)),
//           ),
//           child: DropdownButtonHideUnderline(
//             child: DropdownButton<String>(
//               value: value,
//               isExpanded: true,
//               items: items.map((String item) {
//                 return DropdownMenuItem<String>(
//                   value: item,
//                   child: Padding(
//                     padding: const EdgeInsets.symmetric(horizontal: 12),
//                     child: Text(
//                       item,
//                       style: const TextStyle(
//                         color: Color(0xFF1E293B),
//                         fontSize: 14,
//                       ),
//                     ),
//                   ),
//                 );
//               }).toList(),
//               onChanged: onChanged,
//               icon: const Padding(
//                 padding: EdgeInsets.only(right: 12),
//                 child: Icon(Icons.arrow_drop_down, color: Color(0xFF64748B)),
//               ),
//               dropdownColor: Colors.white,
//               borderRadius: BorderRadius.circular(8),
//             ),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildTransactionRow(Transaction transaction) {
//     return Container(
//       margin: const EdgeInsets.only(bottom: 8),
//       padding: const EdgeInsets.all(12),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(8),
//         border: Border.all(color: const Color(0xFFE2E8F0)),
//       ),
//       child: Row(
//         children: [
//           Container(
//             width: 32,
//             height: 32,
//             decoration: BoxDecoration(
//               color: transaction.type == 'In'
//                   ? const Color(0xFFD1FAE5)
//                   : context.errorBgColor,
//               borderRadius: BorderRadius.circular(8),
//             ),
//             child: Icon(
//               transaction.type == 'In' ? Icons.add : Icons.remove,
//               size: 16,
//               color: transaction.type == 'In'
//                   ? const Color(0xFF10B981)
//                   : const Color(0xFFDC2626),
//             ),
//           ),
//           const SizedBox(width: 12),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   transaction.reason,
//                   style: const TextStyle(
//                     fontSize: 14,
//                     fontWeight: FontWeight.w600,
//                     color: Color(0xFF1E293B),
//                   ),
//                 ),
//                 const SizedBox(height: 2),
//                 Text(
//                   _formatDate(transaction.date),
//                   style: const TextStyle(
//                     fontSize: 12,
//                     color: Color(0xFF64748B),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           Text(
//             '${transaction.type == 'In' ? '+' : '-'}${transaction.quantity} ${_item.unit}',
//             style: TextStyle(
//               fontSize: 14,
//               fontWeight: FontWeight.w700,
//               color: transaction.type == 'In'
//                   ? const Color(0xFF10B981)
//                   : const Color(0xFFDC2626),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   String _formatDate(DateTime date) {
//     final now = DateTime.now();
//     final difference = now.difference(date);

//     if (difference.inDays == 0) {
//       return 'Today';
//     } else if (difference.inDays == 1) {
//       return 'Yesterday';
//     } else if (difference.inDays < 7) {
//       return '${difference.inDays} days ago';
//     } else if (difference.inDays < 30) {
//       final weeks = (difference.inDays / 7).floor();
//       return '$weeks ${weeks == 1 ? 'week' : 'weeks'} ago';
//     } else {
//       return '${date.day}/${date.month}/${date.year}';
//     }
//   }

//   Color _getCategoryColor(String category) {
//     switch (category) {
//       case 'Feed':
//         return const Color(0xFF3B82F6);
//       case 'Medicine':
//         return const Color(0xFFDC2626);
//       case 'Supplement':
//         return const Color(0xFF10B981);
//       case 'Sanitation':
//         return const Color(0xFF8B5CF6);
//       case 'Equipment':
//         return const Color(0xFFD97706);
//       default:
//         return const Color(0xFF64748B);
//     }
//   }

//   IconData _getCategoryIcon(String category) {
//     switch (category) {
//       case 'Feed':
//         return Icons.grass;
//       case 'Medicine':
//         return Icons.medical_services;
//       case 'Supplement':
//         return Icons.spa;
//       case 'Sanitation':
//         return Icons.clean_hands;
//       case 'Equipment':
//         return Icons.build;
//       default:
//         return Icons.category;
//     }
//   }

//   Widget _buildSummaryCard(String label, String value, Color color) {
//     return Container(
//       padding: const EdgeInsets.all(8),
//       decoration: BoxDecoration(
//         color: color.withOpacity(0.1),
//         borderRadius: BorderRadius.circular(8),
//         border: Border.all(
//           color: color.withOpacity(0.3),
//           width: 1,
//         ),
//       ),
//       child: Column(
//         children: [
//           Text(
//             label,
//             style: TextStyle(
//               fontSize: 12,
//               fontWeight: FontWeight.w600,
//               color: color,
//             ),
//           ),
//           const SizedBox(height: 4),
//           Text(
//             value,
//             style: TextStyle(
//               fontSize: 14,
//               fontWeight: FontWeight.w700,
//               color: color,
//             ),
//             textAlign: TextAlign.center,
//           ),
//         ],
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     final bool isLowStock = _item.currentStock < _item.minThreshold;
//     final Color categoryColor = _getCategoryColor(_item.category);
//     final double stockPercentage = (_item.currentStock / _item.minThreshold) * 100;

//     // Calculate In and Out totals
//     final totalIn = _item.transactions
//         .where((t) => t.type == 'In')
//         .fold<double>(0, (sum, transaction) => sum + transaction.quantity);
//     final totalOut = _item.transactions
//         .where((t) => t.type == 'Out')
//         .fold<double>(0, (sum, transaction) => sum + transaction.quantity);

//     return Scaffold(
//       backgroundColor: const Color(0xFFF8FAFC),
//       appBar: AppBar(
//         backgroundColor: Colors.white,
//         elevation: 0,
//         leading: IconButton(
//           icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
//           onPressed: () => Navigator.pop(context),
//         ),
//         title: Text(
//           _item.name,
//           style: const TextStyle(
//             fontSize: 18,
//             fontWeight: FontWeight.w700,
//             color: Color(0xFF1E293B),
//           ),
//         ),
//         centerTitle: true,
//         actions: [
//           if (_showEditForm) ...[
//             IconButton(
//               icon: const Icon(Icons.close, color: Color(0xFF1E293B)),
//               onPressed: () {
//                 setState(() {
//                   _showEditForm = false;
//                   _initializeFormControllers();
//                 });
//               },
//             ),
//           ] else if (_showTransactionForm) ...[
//             IconButton(
//               icon: const Icon(Icons.close, color: Color(0xFF1E293B)),
//               onPressed: () {
//                 setState(() {
//                   _showTransactionForm = false;
//                   _transactionQuantityController.clear();
//                   _transactionReasonController.clear();
//                 });
//               },
//             ),
//           ] else ...[
//             PopupMenuButton<String>(
//               icon: const Icon(Icons.more_vert, color: Color(0xFF1E293B)),
//               onSelected: (value) {
//                 if (value == 'edit') {
//                   setState(() {
//                     _showEditForm = true;
//                     _showTransactionForm = false;
//                   });
//                 } else if (value == 'add_transaction') {
//                   setState(() {
//                     _showTransactionForm = true;
//                     _showEditForm = false;
//                   });
//                 } else if (value == 'delete') {
//                   _showDeleteConfirmation();
//                 }
//               },
//               itemBuilder: (context) => [
//                 const PopupMenuItem(
//                   value: 'edit',
//                   child: Row(
//                     children: [
//                       Icon(Icons.edit, size: 16),
//                       SizedBox(width: 8),
//                       Text('Edit Item'),
//                     ],
//                   ),
//                 ),
//                 const PopupMenuItem(
//                   value: 'add_transaction',
//                   child: Row(
//                     children: [
//                       Icon(Icons.add, size: 16),
//                       SizedBox(width: 8),
//                       Text('Add Transaction'),
//                     ],
//                   ),
//                 ),
//                 const PopupMenuItem(
//                   value: 'delete',
//                   child: Row(
//                     children: [
//                       Icon(Icons.delete, color: Colors.red, size: 16),
//                       SizedBox(width: 8),
//                       Text('Delete Item'),
//                     ],
//                   ),
//                 ),
//               ],
//             ),
//           ],
//         ],
//       ),
//       body: SingleChildScrollView(
//         physics: const ClampingScrollPhysics(),
//         child: Padding(
//           padding: const EdgeInsets.symmetric(horizontal: 16),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.stretch,
//             children: [
//               // Edit Form
//               if (_showEditForm) ...[
//                 _buildEditForm(),
//                 const SizedBox(height: 16),
//               ],

//               // Transaction Form
//               if (_showTransactionForm) ...[
//                 _buildTransactionForm(),
//                 const SizedBox(height: 16),
//               ],

//               // Item Details
//               Container(
//                 margin: const EdgeInsets.only(top: 16),
//                 padding: const EdgeInsets.all(16),
//                 decoration: BoxDecoration(
//                   color: Colors.white,
//                   borderRadius: BorderRadius.circular(12),
//                   border: Border.all(color: const Color(0xFFE2E8F0)),
//                   boxShadow: [
//                     BoxShadow(
//                       color: Colors.black.withOpacity(0.05),
//                       blurRadius: 8,
//                       offset: const Offset(0, 2),
//                     ),
//                   ],
//                 ),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     // Header
//                     Row(
//                       children: [
//                         Container(
//                           width: 48,
//                           height: 48,
//                           decoration: BoxDecoration(
//                             color: categoryColor.withOpacity(0.1),
//                             borderRadius: BorderRadius.circular(12),
//                           ),
//                           child: Icon(
//                             _getCategoryIcon(_item.category),
//                             color: categoryColor,
//                             size: 24,
//                           ),
//                         ),
//                         const SizedBox(width: 12),
//                         Expanded(
//                           child: Column(
//                             crossAxisAlignment: CrossAxisAlignment.start,
//                             children: [
//                               Text(
//                                 _item.name,
//                                 style: const TextStyle(
//                                   fontSize: 18,
//                                   fontWeight: FontWeight.w700,
//                                   color: Color(0xFF1E293B),
//                                 ),
//                               ),
//                               const SizedBox(height: 4),
//                               Row(
//                                 children: [
//                                   Container(
//                                     padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
//                                     decoration: BoxDecoration(
//                                       color: categoryColor.withOpacity(0.1),
//                                       borderRadius: BorderRadius.circular(4),
//                                     ),
//                                     child: Text(
//                                       _item.category,
//                                       style: TextStyle(
//                                         fontSize: 12,
//                                         fontWeight: FontWeight.w600,
//                                         color: categoryColor,
//                                       ),
//                                     ),
//                                   ),
//                                   const SizedBox(width: 8),
//                                   Container(
//                                     padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
//                                     decoration: BoxDecoration(
//                                       color: isLowStock ? context.warningBgColor : context.successBorderColor,
//                                       borderRadius: BorderRadius.circular(4),
//                                     ),
//                                     child: Text(
//                                       isLowStock ? 'Low Stock' : 'Good Stock',
//                                       style: TextStyle(
//                                         fontSize: 12,
//                                         fontWeight: FontWeight.w600,
//                                         color: isLowStock ? const Color(0xFF92400E) : const Color(0xFF166534),
//                                       ),
//                                     ),
//                                   ),
//                                 ],
//                               ),
//                             ],
//                           ),
//                         ),
//                       ],
//                     ),
//                     const SizedBox(height: 16),

//                     // Warehouse Summary
//                     Container(
//                       padding: const EdgeInsets.all(16),
//                       decoration: BoxDecoration(
//                         color: const Color(0xFFF8FAFC),
//                         borderRadius: BorderRadius.circular(12),
//                         border: Border.all(color: const Color(0xFFE2E8F0)),
//                       ),
//                       child: Column(
//                         children: [
//                           // Summary Cards
//                           Row(
//                             children: [
//                               Expanded(
//                                 child: _buildSummaryCard(
//                                   'Opening',
//                                   '${_item.openingBalance} ${_item.unit}',
//                                   const Color(0xFF3B82F6),
//                                 ),
//                               ),
//                               const SizedBox(width: 8),
//                               Expanded(
//                                 child: _buildSummaryCard(
//                                   'In',
//                                   '+${totalIn.toStringAsFixed(1)} ${_item.unit}',
//                                   const Color(0xFF10B981),
//                                 ),
//                               ),
//                               const SizedBox(width: 8),
//                               Expanded(
//                                 child: _buildSummaryCard(
//                                   'Out',
//                                   '-${totalOut.toStringAsFixed(1)} ${_item.unit}',
//                                   const Color(0xFFDC2626),
//                                 ),
//                               ),
//                               const SizedBox(width: 8),
//                               Expanded(
//                                 child: _buildSummaryCard(
//                                   'Closing',
//                                   '${_item.currentStock} ${_item.unit}',
//                                   const Color(0xFF8B5CF6),
//                                 ),
//                               ),
//                             ],
//                           ),
//                           const SizedBox(height: 12),

//                           // Stock Details
//                           Container(
//                             padding: const EdgeInsets.all(12),
//                             decoration: BoxDecoration(
//                               color: Colors.white,
//                               borderRadius: BorderRadius.circular(8),
//                               border: Border.all(color: const Color(0xFFE2E8F0)),
//                             ),
//                             child: Column(
//                               children: [
//                                 Row(
//                                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                                   children: [
//                                     const Text(
//                                       'Current Stock:',
//                                       style: TextStyle(
//                                         fontSize: 14,
//                                         fontWeight: FontWeight.w600,
//                                         color: Color(0xFF1E293B),
//                                       ),
//                                     ),
//                                     Text(
//                                       '${_item.currentStock} ${_item.unit}',
//                                       style: TextStyle(
//                                         fontSize: 16,
//                                         fontWeight: FontWeight.w700,
//                                         color: isLowStock ? const Color(0xFFDC2626) : const Color(0xFF10B981),
//                                       ),
//                                     ),
//                                   ],
//                                 ),
//                                 const SizedBox(height: 8),
//                                 Row(
//                                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                                   children: [
//                                     const Text(
//                                       'Minimum Required:',
//                                       style: TextStyle(
//                                         fontSize: 14,
//                                         color: Color(0xFF64748B),
//                                       ),
//                                     ),
//                                     Text(
//                                       '${_item.minThreshold} ${_item.unit}',
//                                       style: const TextStyle(
//                                         fontSize: 14,
//                                         fontWeight: FontWeight.w600,
//                                         color: Color(0xFF1E293B),
//                                       ),
//                                     ),
//                                   ],
//                                 ),
//                                 const SizedBox(height: 12),

//                                 // Progress Bar
//                                 Container(
//                                   height: 8,
//                                   decoration: BoxDecoration(
//                                     color: const Color(0xFFE2E8F0),
//                                     borderRadius: BorderRadius.circular(4),
//                                   ),
//                                   child: FractionallySizedBox(
//                                     alignment: Alignment.centerLeft,
//                                     widthFactor: stockPercentage > 100 ? 1.0 : stockPercentage / 100,
//                                     child: Container(
//                                       decoration: BoxDecoration(
//                                         color: isLowStock ? const Color(0xFFDC2626) : const Color(0xFF10B981),
//                                         borderRadius: BorderRadius.circular(4),
//                                       ),
//                                     ),
//                                   ),
//                                 ),
//                                 const SizedBox(height: 4),
//                                 Row(
//                                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                                   children: [
//                                     Text(
//                                       '${stockPercentage.toStringAsFixed(1)}% of minimum required',
//                                       style: const TextStyle(
//                                         fontSize: 12,
//                                         color: Color(0xFF64748B),
//                                       ),
//                                     ),
//                                     Text(
//                                       isLowStock ? 'Need ${(_item.minThreshold - _item.currentStock).toStringAsFixed(1)} more' : 'Sufficient',
//                                       style: TextStyle(
//                                         fontSize: 12,
//                                         fontWeight: FontWeight.w600,
//                                         color: isLowStock ? const Color(0xFFDC2626) : const Color(0xFF10B981),
//                                       ),
//                                     ),
//                                   ],
//                                 ),
//                               ],
//                             ),
//                           ),
//                           const SizedBox(height: 8),
//                           Text(
//                             'Last updated: ${_formatDate(_item.lastUpdated)}',
//                             style: const TextStyle(
//                               fontSize: 12,
//                               color: Color(0xFF94A3B8),
//                             ),
//                           ),
//                         ],
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//               const SizedBox(height: 16),

//               // Transaction History
//               Container(
//                 padding: const EdgeInsets.all(16),
//                 decoration: BoxDecoration(
//                   color: Colors.white,
//                   borderRadius: BorderRadius.circular(12),
//                   border: Border.all(color: const Color(0xFFE2E8F0)),
//                   boxShadow: [
//                     BoxShadow(
//                       color: Colors.black.withOpacity(0.05),
//                       blurRadius: 8,
//                       offset: const Offset(0, 2),
//                     ),
//                   ],
//                 ),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Row(
//                       children: [
//                         Container(
//                           width: 32,
//                           height: 32,
//                           decoration: BoxDecoration(
//                             color: context.infoBgColor,
//                             borderRadius: BorderRadius.circular(8),
//                           ),
//                           child: const Icon(
//                             Icons.history,
//                             color: Color(0xFF3B82F6),
//                             size: 16,
//                           ),
//                         ),
//                         const SizedBox(width: 12),
//                         const Expanded(
//                           child: Text(
//                             'Transaction History',
//                             style: TextStyle(
//                               fontSize: 16,
//                               fontWeight: FontWeight.w700,
//                               color: Color(0xFF1E293B),
//                             ),
//                           ),
//                         ),
//                         IconButton(
//                           icon: const Icon(Icons.add, size: 20),
//                           onPressed: () {
//                             setState(() {
//                               _showTransactionForm = true;
//                               _showEditForm = false;
//                             });
//                           },
//                         ),
//                       ],
//                     ),
//                     const SizedBox(height: 12),

//                     if (_item.transactions.isEmpty)
//                       Container(
//                         padding: const EdgeInsets.all(24),
//                         decoration: BoxDecoration(
//                           color: const Color(0xFFF8FAFC),
//                           borderRadius: BorderRadius.circular(8),
//                           border: Border.all(color: const Color(0xFFE2E8F0)),
//                         ),
//                         child: Column(
//                           children: [
//                             const Icon(
//                               Icons.history,
//                               size: 48,
//                               color: Color(0xFF94A3B8),
//                             ),
//                             const SizedBox(height: 12),
//                             const Text(
//                               'No Transactions Found',
//                               style: TextStyle(
//                                 fontSize: 14,
//                                 fontWeight: FontWeight.w600,
//                                 color: Color(0xFF64748B),
//                               ),
//                             ),
//                             const SizedBox(height: 8),
//                             const Text(
//                               'Add your first transaction to track inventory movements',
//                               textAlign: TextAlign.center,
//                               style: TextStyle(
//                                 fontSize: 12,
//                                 color: Color(0xFF94A3B8),
//                               ),
//                             ),
//                             const SizedBox(height: 16),
//                             ElevatedButton(
//                               onPressed: () {
//                                 setState(() {
//                                   _showTransactionForm = true;
//                                   _showEditForm = false;
//                                 });
//                               },
//                               style: ElevatedButton.styleFrom(
//                                 backgroundColor: const Color(0xFF3B82F6),
//                                 foregroundColor: Colors.white,
//                                 shape: RoundedRectangleBorder(
//                                   borderRadius: BorderRadius.circular(8),
//                                 ),
//                               ),
//                               child: const Text('Add First Transaction'),
//                             ),
//                           ],
//                         ),
//                       )
//                     else
//                       ..._item.transactions.map((transaction) => _buildTransactionRow(transaction)).toList(),
//                   ],
//                 ),
//               ),
//               const SizedBox(height: 24),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildEditForm() {
//     return Container(
//       padding: const EdgeInsets.all(16),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: const Color(0xFFE2E8F0)),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.05),
//             blurRadius: 8,
//             offset: const Offset(0, 2),
//           ),
//         ],
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           const Text(
//             'Edit Item Details',
//             style: TextStyle(
//               fontSize: 16,
//               fontWeight: FontWeight.w700,
//               color: Color(0xFF1E293B),
//             ),
//           ),
//           const SizedBox(height: 16),

//           // Item Name
//           _buildFormField(
//             label: 'Item Name',
//             hintText: 'e.g., Maize Concentrate',
//             controller: _nameController,
//           ),
//           const SizedBox(height: 12),

//           // Category Dropdown
//           _buildDropdownForm(
//             label: 'Category',
//             value: _selectedCategory,
//             items: _categories,
//             onChanged: (value) {
//               setState(() {
//                 _selectedCategory = value!;
//               });
//             },
//           ),
//           const SizedBox(height: 12),

//           // Opening Balance
//           _buildFormField(
//             label: 'Opening Balance',
//             hintText: 'e.g., 100',
//             controller: _openingBalanceController,
//             keyboardType: TextInputType.number,
//           ),
//           const SizedBox(height: 12),

//           // Current Stock
//           _buildFormField(
//             label: 'Current Stock',
//             hintText: 'e.g., 850',
//             controller: _currentStockController,
//             keyboardType: TextInputType.number,
//           ),
//           const SizedBox(height: 12),

//           // Min Threshold
//           _buildFormField(
//             label: 'Minimum Threshold',
//             hintText: 'e.g., 1000',
//             controller: _minThresholdController,
//             keyboardType: TextInputType.number,
//           ),
//           const SizedBox(height: 12),

//           // Unit Dropdown
//           _buildDropdownForm(
//             label: 'Unit',
//             value: _selectedUnit,
//             items: _units,
//             onChanged: (value) {
//               setState(() {
//                 _selectedUnit = value!;
//               });
//             },
//           ),
//           const SizedBox(height: 16),

//           // Update Button
//           SizedBox(
//             height: 48,
//             child: ElevatedButton(
//               onPressed: _updateItemInAPI,
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: const Color(0xFF3B82F6),
//                 foregroundColor: Colors.white,
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//                 elevation: 0,
//               ),
//               child: const Text(
//                 'Update Item',
//                 style: TextStyle(
//                   fontSize: 16,
//                   fontWeight: FontWeight.w600,
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildTransactionForm() {
//     return Container(
//       padding: const EdgeInsets.all(16),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: const Color(0xFFE2E8F0)),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.05),
//             blurRadius: 8,
//             offset: const Offset(0, 2),
//           ),
//         ],
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           const Text(
//             'Add New Transaction',
//             style: TextStyle(
//               fontSize: 16,
//               fontWeight: FontWeight.w700,
//               color: Color(0xFF1E293B),
//             ),
//           ),
//           const SizedBox(height: 16),

//           // Transaction Type
//           Row(
//             children: [
//               Container(
//                 width: 32,
//                 height: 32,
//                 decoration: BoxDecoration(
//                   color: context.infoBgColor,
//                   borderRadius: BorderRadius.circular(8),
//                 ),
//                 child: const Icon(
//                   Icons.swap_horiz,
//                   color: Color(0xFF3B82F6),
//                   size: 16,
//                 ),
//               ),
//               const SizedBox(width: 12),
//               const Expanded(
//                 child: Text(
//                   'Transaction Type',
//                   style: TextStyle(
//                     fontSize: 14,
//                     fontWeight: FontWeight.w600,
//                     color: Color(0xFF1E293B),
//                   ),
//                 ),
//               ),
//               Container(
//                 decoration: BoxDecoration(
//                   color: Colors.white,
//                   borderRadius: BorderRadius.circular(8),
//                   border: Border.all(color: const Color(0xFFE2E8F0)),
//                 ),
//                 child: Padding(
//                   padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
//                   child: DropdownButtonHideUnderline(
//                     child: DropdownButton<String>(
//                       value: _transactionType,
//                       icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF64748B), size: 20),
//                       style: const TextStyle(
//                         fontSize: 14,
//                         color: Color(0xFF1E293B),
//                         fontWeight: FontWeight.w500,
//                       ),
//                       onChanged: (String? newValue) {
//                         setState(() {
//                           _transactionType = newValue!;
//                         });
//                       },
//                       items: _transactionTypes.map((String type) {
//                         return DropdownMenuItem<String>(
//                           value: type,
//                           child: Text(
//                             type,
//                             style: TextStyle(
//                               color: type == 'In' ? const Color(0xFF10B981) : const Color(0xFFDC2626),
//                               fontWeight: FontWeight.w600,
//                             ),
//                           ),
//                         );
//                       }).toList(),
//                     ),
//                   ),
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 16),

//           // Quantity and Reason
//           Row(
//             children: [
//               Expanded(
//                 child: _buildFormField(
//                   label: 'Quantity',
//                   hintText: 'e.g., 50',
//                   controller: _transactionQuantityController,
//                   keyboardType: TextInputType.number,
//                 ),
//               ),
//               const SizedBox(width: 12),
//               Expanded(
//                 child: _buildFormField(
//                   label: 'Reason',
//                   hintText: 'e.g., Delivery, Usage',
//                   controller: _transactionReasonController,
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 16),

//           // Add Transaction Button
//           SizedBox(
//             height: 48,
//             child: ElevatedButton(
//               onPressed: _addTransactionToAPI,
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: _transactionType == 'In'
//                     ? const Color(0xFF10B981)
//                     : const Color(0xFFDC2626),
//                 foregroundColor: Colors.white,
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//               ),
//               child: Row(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   Icon(
//                     _transactionType == 'In' ? Icons.add : Icons.remove,
//                     size: 20,
//                   ),
//                   const SizedBox(width: 8),
//                   Text(
//                     'Add ${_transactionType} Transaction',
//                     style: const TextStyle(
//                       fontSize: 16,
//                       fontWeight: FontWeight.w600,
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
import 'package:flutter/material.dart';
import '../models/inventory_models.dart';
import '../services/inventory_service.dart';
import '../services/cow_api_service.dart';
import '../models/cow_model.dart';
import '../services/paginated_list_controller.dart';
import '../widgets/animal_search_sheet.dart';
import 'package:calviq/utils/app_theme.dart';

// Inventory Details Screen
class InventoryDetailsScreen extends StatefulWidget {
  final InventoryItem item;
  final Function(InventoryItem) onItemUpdated;
  final Function(String) onItemDeleted;

  const InventoryDetailsScreen({
    Key? key,
    required this.item,
    required this.onItemUpdated,
    required this.onItemDeleted,
  }) : super(key: key);

  @override
  State<InventoryDetailsScreen> createState() => _InventoryDetailsScreenState();
}

class _InventoryDetailsScreenState extends State<InventoryDetailsScreen> {
  late InventoryItem _item;
  bool _showEditForm = false;
  bool _showTransactionForm = false;

  // Form controllers for editing
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _currentStockController = TextEditingController();
  final TextEditingController _minThresholdController = TextEditingController();
  final TextEditingController _openingBalanceController = TextEditingController();
  final TextEditingController _costPerUnitController = TextEditingController();
  String _selectedCategory = 'Feed';
  String _selectedUnit = 'kg';

  // Transaction form controllers
  final TextEditingController _transactionQuantityController =
      TextEditingController();
  final TextEditingController _transactionReasonController =
      TextEditingController();
  String _transactionType = 'In';
  CowData? _selectedTransactionCow;

  // Cow selection for edit
  CowData? _selectedCowForEdit;
  CowData? _itemCow; // the cow the item is associated with (fetched by id)
  bool _loadingCows = true;

  // Transaction history, loaded 50 rows at a time.
  late final PaginatedListController _txnCtrl;

  final List<String> _categories = [
    'Feed',
    'Medicine',
    'Supplement',
    'Sanitation',
    'Equipment'
  ];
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
  final List<String> _transactionTypes = ['In', 'Out'];

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _txnCtrl = PaginatedListController(
      endpoint: '/inventory/${_item.id}/transactions',
      pageSize: 50,
    )..addListener(_onTxnsChanged);
    _txnCtrl.refresh();
    _loadItemCow();
  }

  @override
  void dispose() {
    _txnCtrl.removeListener(_onTxnsChanged);
    _txnCtrl.dispose();
    _nameController.dispose();
    _currentStockController.dispose();
    _minThresholdController.dispose();
    _openingBalanceController.dispose();
    _costPerUnitController.dispose();
    _transactionQuantityController.dispose();
    _transactionReasonController.dispose();
    super.dispose();
  }

  void _onTxnsChanged() {
    if (mounted) setState(() {});
  }

  /// Fetches only the item's associated cow (not the whole herd) so the
  /// edit form can show it pre-selected.
  Future<void> _loadItemCow() async {
    final cowId = _item.cowId;
    if (cowId == null || cowId.isEmpty) {
      _loadingCows = false;
      return;
    }
    try {
      final cow = await CowApiService.getCowById(cowId);
      if (mounted) {
        setState(() {
          _itemCow = cow;
          if (_showEditForm) _selectedCowForEdit ??= cow;
          _loadingCows = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadingCows = false);
    }
  }

  // Cow picker: searches the herd on the server (30 rows per page) instead
  // of downloading every cow for a dropdown.
  static Map<String, dynamic> _mapCowRow(Map<String, dynamic> c) => {
        ...c,
        'id': c['id']?.toString() ?? '',
        'tag_number': c['tag_number']?.toString() ?? 'N/A',
        'breed': c['breed']?.toString() ?? '',
      };

  static String _cowRowLabel(Map<String, dynamic> c) {
    final breed = (c['breed'] ?? '').toString();
    return breed.isEmpty ? '${c['tag_number']}' : '${c['tag_number']} — $breed';
  }

  Future<void> _pickCow(CowData? current, ValueChanged<CowData> onPicked) async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => AnimalSearchSheet(
        includeCalves: false,
        selectedId: current?.id ?? '',
        mapCow: _mapCowRow,
        mapCalf: _mapCowRow,
        displayName: _cowRowLabel,
      ),
    );
    if (!mounted || picked == null) return;
    if ((picked['id']?.toString() ?? '').isEmpty) return;
    onPicked(CowData.fromJson(picked));
  }

  /// Looks like the former cow DropdownButtonFormField; opens the search
  /// sheet on tap. The close icon clears the selection ("None").
  Widget _buildCowPickerField({
    required CowData? value,
    required bool loading,
    required ValueChanged<CowData?> onChanged,
  }) {
    return InkWell(
      onTap: () => _pickCow(value, (c) => onChanged(c)),
      child: InputDecorator(
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          suffixIcon: value == null
              ? const Icon(Icons.arrow_drop_down)
              : IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'None',
                  onPressed: () => onChanged(null),
                ),
        ),
        child: Text(
          value != null ? value.tagNumber : (loading ? 'Loading...' : 'None'),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  void _initializeFormControllers() {
    _nameController.text = _item.name;
    _currentStockController.text = _item.currentStock.toString();
    _minThresholdController.text = _item.minThreshold.toString();
    _openingBalanceController.text = _item.openingBalance.toString();
    _costPerUnitController.text = _item.costPerUnit > 0 ? _item.costPerUnit.toString() : '';
    _selectedCategory = _item.category;
    _selectedUnit = _item.unit;
    _selectedCowForEdit = _itemCow;
  }


  Future<void> _updateItemInAPI() async {
    if (_nameController.text.isEmpty ||
        _currentStockController.text.isEmpty ||
        _minThresholdController.text.isEmpty ||
        _openingBalanceController.text.isEmpty) {
      _showSnackBar('Please fill all fields');
      return;
    }

    final double currentStock =
        double.tryParse(_currentStockController.text) ?? 0;
    final double minThreshold =
        double.tryParse(_minThresholdController.text) ?? 0;
    final double openingBalance =
        double.tryParse(_openingBalanceController.text) ?? 0;

    if (currentStock <= 0 || minThreshold <= 0 || openingBalance < 0) {
      _showSnackBar(
          'Stock, threshold, and opening balance must be valid numbers');
      return;
    }

    final double costPerUnit = double.tryParse(_costPerUnitController.text) ?? 0;

    try {
      await InventoryService.updateItem(
        _item.id,
        {
          'name': _nameController.text,
          'category': _selectedCategory,
          'current_stock': currentStock,
          'min_threshold': minThreshold,
          'unit': _selectedUnit,
          'opening_balance': openingBalance,
          'cost_per_unit': costPerUnit,
          'cow_id': _selectedCowForEdit?.id,
        },
      );

      final updatedItem = _item.copyWith(
        currentStock: currentStock,
        costPerUnit: costPerUnit,
        lastUpdated: DateTime.now(),
      );

      setState(() {
        _item = updatedItem;
        _showEditForm = false;
      });

      widget.onItemUpdated(updatedItem);
      _showSuccessDialog('Item updated successfully!');
    } catch (e) {
      print('Error updating item: $e');
      _showSnackBar('Failed to update item. Please try again.');
    }
  }

  Future<void> _addTransactionToAPI() async {
    if (_transactionQuantityController.text.isEmpty ||
        _transactionReasonController.text.isEmpty) {
      _showSnackBar('Please fill all fields');
      return;
    }

    final double quantity =
        double.tryParse(_transactionQuantityController.text) ?? 0;

    if (quantity <= 0) {
      _showSnackBar('Quantity must be greater than 0');
      return;
    }

    if (_transactionType == 'Out') {
      if (quantity > _item.currentStock) {
        _showSnackBar('Cannot issue more than available stock');
        return;
      }
    }

    try {
      final newStock = await InventoryService.addTransaction(
        _item.id,
        {
          'transaction_type': _transactionType,
          'quantity': quantity,
          'reason': _transactionReasonController.text,
          'cow_id': _selectedTransactionCow?.id,
        },
      );

      final updatedItem = _item.copyWith(
        currentStock: newStock ?? (_transactionType == 'In'
            ? _item.currentStock + quantity
            : _item.currentStock - quantity),
        totalIn: _transactionType == 'In' ? _item.totalIn + quantity : _item.totalIn,
        totalOut: _transactionType == 'Out' ? _item.totalOut + quantity : _item.totalOut,
        lastUpdated: DateTime.now(),
      );

      setState(() {
        _item = updatedItem;
        _showTransactionForm = false;
        _transactionQuantityController.clear();
        _transactionReasonController.clear();
        _selectedTransactionCow = null;
      });

      _txnCtrl.refresh(); // reload history so the new row appears
      widget.onItemUpdated(updatedItem);
      _showSuccessDialog('Transaction added successfully!');
    } catch (e) {
      print('Error adding transaction: $e');
      _showSnackBar('Failed to add transaction. Please try again.');
    }
  }

  void _showDeleteConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Item'),
        content: Text('Are you sure you want to delete "${_item.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await InventoryService.deleteItem(_item.id);
                if (!mounted) return;
                widget.onItemDeleted(_item.id);
                Navigator.pop(context);
                _showSuccessDialog('Item deleted successfully!');
              } catch (e) {
                if (!mounted) return;
                _showSnackBar('Failed to delete item. Please try again.');
              }
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    );
  }

  void _showSuccessDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: context.cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: context.successBorderColor,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Icon(
                  Icons.check,
                  color: Color(0xFF16A34A),
                  size: 30,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Success!',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: context.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('OK'),
              ),
            ],
          ),
        ),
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
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: context.bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: context.borderColor),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 14,
              ),
              border: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
            style: TextStyle(
              fontSize: 14,
              color: context.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownForm({
    required String label,
    required String value,
    required List<String> items,
    required Function(String?) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: context.bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: context.borderColor),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              items: items.map((String item) {
                return DropdownMenuItem<String>(
                  value: item,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      item,
                      style: TextStyle(
                        color: context.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                  ),
                );
              }).toList(),
              onChanged: onChanged,
              icon: const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Icon(Icons.arrow_drop_down, color: Color(0xFF64748B)),
              ),
              dropdownColor: context.cardColor,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionRow(Transaction transaction) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: transaction.type == 'In'
                  ? const Color(0xFFD1FAE5)
                  : context.errorBgColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              transaction.type == 'In' ? Icons.add : Icons.remove,
              size: 16,
              color: transaction.type == 'In'
                  ? const Color(0xFF10B981)
                  : const Color(0xFFDC2626),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.reason,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatDate(transaction.date),
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${transaction.type == 'In' ? '+' : '-'}${transaction.quantity} ${_item.unit}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: transaction.type == 'In'
                  ? const Color(0xFF10B981)
                  : const Color(0xFFDC2626),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '$weeks ${weeks == 1 ? 'week' : 'weeks'} ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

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

  Widget _buildSummaryCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLowStock = _item.currentStock < _item.minThreshold;
    final Color categoryColor = _getCategoryColor(_item.category);
    final double stockPercentage =
        (_item.currentStock / _item.minThreshold) * 100;

    final totalIn = _item.totalIn;
    final totalOut = _item.totalOut;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _item.name,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
        centerTitle: true,
        actions: [
          if (_showEditForm) ...[
            IconButton(
              icon: Icon(Icons.close, color: context.textPrimary),
              onPressed: () {
                setState(() {
                  _showEditForm = false;
                  _initializeFormControllers();
                });
              },
            ),
          ] else if (_showTransactionForm) ...[
            IconButton(
              icon: Icon(Icons.close, color: context.textPrimary),
              onPressed: () {
                setState(() {
                  _showTransactionForm = false;
                  _transactionQuantityController.clear();
                  _transactionReasonController.clear();
                  _selectedTransactionCow = null;
                });
              },
            ),
          ] else ...[
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: context.textPrimary),
              onSelected: (value) {
                if (value == 'edit') {
                  _initializeFormControllers();
                  setState(() {
                    _showEditForm = true;
                    _showTransactionForm = false;
                  });
                } else if (value == 'add_transaction') {
                  setState(() {
                    _showTransactionForm = true;
                    _showEditForm = false;
                  });
                } else if (value == 'delete') {
                  _showDeleteConfirmation();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit, size: 16),
                      SizedBox(width: 8),
                      Text('Edit Item'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'add_transaction',
                  child: Row(
                    children: [
                      Icon(Icons.add, size: 16),
                      SizedBox(width: 8),
                      Text('Add Transaction'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete, color: Colors.red, size: 16),
                      SizedBox(width: 8),
                      Text('Delete Item'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Edit Form
              if (_showEditForm) ...[
                _buildEditForm(),
                const SizedBox(height: 16),
              ],

              // Transaction Form
              if (_showTransactionForm) ...[
                _buildTransactionForm(),
                const SizedBox(height: 16),
              ],

              // Item Details
              Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: categoryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            _getCategoryIcon(_item.category),
                            color: categoryColor,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _item.name,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: context.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: categoryColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      _item.category,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: categoryColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isLowStock
                                          ? context.warningBgColor
                                          : context.successBorderColor,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      isLowStock ? 'Low Stock' : 'Good Stock',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isLowStock
                                            ? const Color(0xFF92400E)
                                            : const Color(0xFF166534),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Display cow if assigned
                    if (_item.cowTag != null) ...[
                      Row(
                        children: [
                          Icon(Icons.pets,
                              size: 16, color: context.textSecondary),
                          const SizedBox(width: 8),
                          Text(
                            'Assigned to: ${_item.cowTag}',
                            style: TextStyle(
                              fontSize: 14,
                              color: context.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Warehouse Summary
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.bgColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.borderColor),
                      ),
                      child: Column(
                        children: [
                          // Summary Cards
                          Row(
                            children: [
                              Expanded(
                                child: _buildSummaryCard(
                                  'Opening',
                                  '${_item.openingBalance} ${_item.unit}',
                                  const Color(0xFF3B82F6),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildSummaryCard(
                                  'In',
                                  '+${totalIn.toStringAsFixed(1)} ${_item.unit}',
                                  const Color(0xFF10B981),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildSummaryCard(
                                  'Out',
                                  '-${totalOut.toStringAsFixed(1)} ${_item.unit}',
                                  const Color(0xFFDC2626),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildSummaryCard(
                                  'Closing',
                                  '${_item.currentStock} ${_item.unit}',
                                  const Color(0xFF8B5CF6),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Stock Details
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: context.cardColor,
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: context.borderColor),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Current Stock:',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: context.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${_item.currentStock} ${_item.unit}',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: isLowStock
                                            ? const Color(0xFFDC2626)
                                            : const Color(0xFF10B981),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Minimum Required:',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      '${_item.minThreshold} ${_item.unit}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: context.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),

                                // Progress Bar
                                Container(
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: context.borderColor,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: stockPercentage > 100
                                        ? 1.0
                                        : stockPercentage / 100,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: isLowStock
                                            ? const Color(0xFFDC2626)
                                            : const Color(0xFF10B981),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${stockPercentage.toStringAsFixed(1)}% of minimum required',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      isLowStock
                                          ? 'Need ${(_item.minThreshold - _item.currentStock).toStringAsFixed(1)} more'
                                          : 'Sufficient',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isLowStock
                                            ? const Color(0xFFDC2626)
                                            : const Color(0xFF10B981),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Last updated: ${_formatDate(_item.lastUpdated)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Transaction History
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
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
                            color: context.infoBgColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.history,
                            color: Color(0xFF3B82F6),
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Transaction History',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add, size: 20),
                          onPressed: () {
                            setState(() {
                              _showTransactionForm = true;
                              _showEditForm = false;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_txnCtrl.isLoading || !_txnCtrl.hasStarted)
                      const Center(child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(color: Color(0xFF3B82F6), strokeWidth: 2),
                      ))
                    else if (_txnCtrl.items.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: context.bgColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.history, size: 48, color: Color(0xFF94A3B8)),
                            const SizedBox(height: 12),
                            Text('No Transactions Yet',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.textSecondary)),
                            const SizedBox(height: 8),
                            const Text('Add your first transaction to track inventory movements',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () => setState(() { _showTransactionForm = true; _showEditForm = false; }),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF3B82F6), foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                              child: const Text('Add First Transaction'),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      // Only the loaded pages are built; more rows are
                      // fetched on demand with "Load more".
                      for (final row in _txnCtrl.items)
                        _buildTransactionRow(InventoryService.transactionFromJson(row)),
                      if (_txnCtrl.isLoadingMore)
                        const Center(child: Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(width: 20, height: 20,
                            child: CircularProgressIndicator(color: Color(0xFF3B82F6), strokeWidth: 2)),
                        ))
                      else if (_txnCtrl.hasError)
                        Center(
                          child: TextButton(
                            onPressed: _txnCtrl.retry,
                            child: const Text('Retry'),
                          ),
                        )
                      else if (_txnCtrl.hasNext)
                        Center(
                          child: TextButton(
                            onPressed: _txnCtrl.loadMore,
                            child: const Text('Load more'),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditForm() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Edit Item Details',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 16),

          // Item Name
          _buildFormField(
            label: 'Item Name',
            hintText: 'e.g., Maize Concentrate',
            controller: _nameController,
          ),
          const SizedBox(height: 12),

          // Category Dropdown
          _buildDropdownForm(
            label: 'Category',
            value: _selectedCategory,
            items: _categories,
            onChanged: (value) {
              setState(() {
                _selectedCategory = value!;
              });
            },
          ),
          const SizedBox(height: 12),

          // Opening Balance
          _buildFormField(
            label: 'Opening Balance',
            hintText: 'e.g., 100',
            controller: _openingBalanceController,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),

          // Current Stock
          _buildFormField(
            label: 'Current Stock',
            hintText: 'e.g., 850',
            controller: _currentStockController,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),

          // Min Threshold
          _buildFormField(
            label: 'Minimum Threshold',
            hintText: 'e.g., 1000',
            controller: _minThresholdController,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),

          // Unit Dropdown
          _buildDropdownForm(
            label: 'Unit',
            value: _selectedUnit,
            items: _units,
            onChanged: (value) {
              setState(() {
                _selectedUnit = value!;
              });
            },
          ),
          const SizedBox(height: 12),

          // Cost per unit
          _buildFormField(
            label: 'Cost per Unit (₹)',
            hintText: 'e.g., 45.00 per kg — used for feed cost tracking',
            controller: _costPerUnitController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 12),

          // Cow dropdown
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Associate with Cow (Optional)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              _buildCowPickerField(
                value: _selectedCowForEdit,
                loading: _loadingCows,
                onChanged: (cow) => setState(() => _selectedCowForEdit = cow),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Update Button
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _updateItemInAPI,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3B82F6),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Update Item',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionForm() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Add New Transaction',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 16),

          // Transaction Type
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: context.infoBgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.swap_horiz,
                  color: Color(0xFF3B82F6),
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Transaction Type',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: context.borderColor),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _transactionType,
                      icon: const Icon(Icons.arrow_drop_down,
                          color: Color(0xFF64748B), size: 20),
                      style: TextStyle(
                        fontSize: 14,
                        color: context.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                      onChanged: (String? newValue) {
                        setState(() {
                          _transactionType = newValue!;
                        });
                      },
                      items: _transactionTypes.map((String type) {
                        return DropdownMenuItem<String>(
                          value: type,
                          child: Text(
                            type,
                            style: TextStyle(
                              color: type == 'In'
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFDC2626),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Quantity and Reason
          Row(
            children: [
              Expanded(
                child: _buildFormField(
                  label: 'Quantity',
                  hintText: 'e.g., 50',
                  controller: _transactionQuantityController,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildFormField(
                  label: 'Reason',
                  hintText: 'e.g., Delivery, Usage',
                  controller: _transactionReasonController,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Cow dropdown
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Associate with Cow (Optional)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              _buildCowPickerField(
                value: _selectedTransactionCow,
                loading: false,
                onChanged: (cow) => setState(() => _selectedTransactionCow = cow),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Add Transaction Button
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _addTransactionToAPI,
              style: ElevatedButton.styleFrom(
                backgroundColor: _transactionType == 'In'
                    ? const Color(0xFF10B981)
                    : const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _transactionType == 'In' ? Icons.add : Icons.remove,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Add ${_transactionType} Transaction',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
