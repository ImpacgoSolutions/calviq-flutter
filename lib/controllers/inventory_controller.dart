// lib/controllers/inventory_controller.dart

import '../models/inventory_models.dart';
import '../services/inventory_service.dart';

class InventoryController {

  /// =============================
  /// GET INVENTORY ITEMS
  /// =============================
  static Future<List<InventoryItem>> getInventoryItems() async {

    try {

      final items = await InventoryService.fetchInventory();

      return items;

    } catch (e) {

      throw Exception("Failed to load inventory: $e");

    }

  }

  /// =============================
  /// UPDATE ITEM
  /// =============================
  static Future<void> updateItem(
      String id,
      Map<String, dynamic> data,
      ) async {

    try {

      await InventoryService.updateItem(id, data);

    } catch (e) {

      throw Exception("Failed to update inventory item");

    }

  }

  /// =============================
  /// ADD TRANSACTION
  /// =============================
  static Future<void> addTransaction(
      String id,
      Map<String, dynamic> data,
      ) async {

    try {

      await InventoryService.addTransaction(id, data);

    } catch (e) {

      throw Exception("Failed to add transaction");

    }

  }

  /// =============================
  /// DELETE ITEM
  /// =============================
  static Future<void> deleteItem(String id) async {

    try {

      await InventoryService.deleteItem(id);

    } catch (e) {

      throw Exception("Failed to delete inventory item");

    }

  }

}