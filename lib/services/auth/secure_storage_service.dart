import 'package:flutter_secure_storage/flutter_secure_storage.dart';
 
class SecureStorageService {
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
 
  // Save any data securely
  Future<void> saveData(String key, String value) async {
    await _storage.write(key: key, value: value);
  }
 
  // Read any data
  Future<String?> getData(String key) async {
    return await _storage.read(key: key);
  }
 
  // Delete specific data
  Future<void> deleteData(String key) async {
    await _storage.delete(key: key);
  }
 
  // Save user session
  Future<void> saveUserSession({
    required String userId,
    required String email,
    required String username,
    required String role,
  }) async {
    await _storage.write(key: 'user_id', value: userId);
    await _storage.write(key: 'user_email', value: email);
    await _storage.write(key: 'user_name', value: username);
    await _storage.write(key: 'user_role', value: role);
    await _storage.write(key: 'is_logged_in', value: 'true');
  }
 
  // Check if user is logged in
  Future<bool> isLoggedIn() async {
    final value = await _storage.read(key: 'is_logged_in');
    return value == 'true';
  }
 
  // Get current user ID
  Future<String?> getUserId() async {
    return await _storage.read(key: 'user_id');
  }
 
  // Get current user email
  Future<String?> getUserEmail() async {
    return await _storage.read(key: 'user_email');
  }
 
  // Get current user role
  Future<String?> getUserRole() async {
    return await _storage.read(key: 'user_role');
  }
 
  // Get all user data
  Future<Map<String, String?>> getUserData() async {
    return {
      'userId': await _storage.read(key: 'user_id'),
      'email': await _storage.read(key: 'user_email'),
      'username': await _storage.read(key: 'user_name'),
      'role': await _storage.read(key: 'user_role'),
    };
  }
 
  // Clear all data on logout
  Future<void> clearSession() async {
    await _storage.deleteAll();
  }
}
