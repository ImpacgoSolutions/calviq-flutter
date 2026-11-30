// import 'dart:convert';
// import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// import 'package:http/http.dart' as http;
 
// class AuthService {
//   static final FlutterSecureStorage _storage = const FlutterSecureStorage();
//   static const String baseUrl = 'http://18.60.232.178:3000';
 
//   static bool _isLoggedIn = false;
//   static Map<String, dynamic>? _userData;
 
//   /// ================================
//   /// LOGIN REQUEST
//   /// ================================
//   static Future<Map<String, dynamic>> loginRequest(
//       String email, String password) async {
//     final response = await http.post(
//       Uri.parse("$baseUrl/api/login"),
//       headers: {'Content-Type': 'application/json'},
//       body: jsonEncode({"email": email, "password": password}),
//     );
 
//     print("LOGIN STATUS: ${response.statusCode}");
//     print("LOGIN BODY: ${response.body}");
 
//     if (response.statusCode == 200) {
//       return jsonDecode(response.body);
//     }
//     throw Exception("Login failed");
//   }
 
//   /// ================================
//   /// SAVE LOGIN DATA
//   /// ================================
//   static Future<void> login(Map<String, dynamic> responseData) async {
//     try {
//       _isLoggedIn = true;
 
//       final token = responseData['token'];
//       final user = responseData['user'];
 
//       if (user == null) {
//         print("❌ USER IS NULL → CHECK API RESPONSE");
//         return;
//       }
 
//       _userData = user;
 
//       /// ✅ SAVE TOKEN
//       if (token != null) {
//         await _storage.write(key: 'auth_token', value: token);
//         print(
//             '✅ Token saved: ${token.substring(0, token.length > 20 ? 20 : token.length)}...');
//       } else {
//         print("❌ TOKEN IS NULL");
//       }
 
//       /// ✅ SAVE USER DATA
//       await _storage.write(key: 'isLoggedIn', value: 'true');
//       await _storage.write(key: 'userData', value: jsonEncode(user));
 
//       /// ✅ SAVE EXTRA FIELDS SAFELY
//       if (user['id'] != null) {
//         await _storage.write(key: 'user_id', value: user['id'].toString());
//       }
 
//       if (user['admin_id'] != null) {
//         await _storage.write(
//           key: 'admin_id',
//           value: user['admin_id'].toString(),
//         );
//       }
 
//       if (user['role'] != null) {
//         await _storage.write(
//           key: 'user_role',
//           value: user['role'].toString(),
//         );
//       }
 
//       print('✅ User logged in, token saved');
//       print('👤 Role: ${user['role']}');
//       print('👤 Admin ID: ${user['admin_id']}');
//     } catch (e) {
//       print('❌ Error saving login state: $e');
//     }
//   }
 
//   /// ================================
//   /// 🔥 GET TOKEN (MAIN FIX)
//   /// ================================
//   static Future<String?> getAuthToken() async {
//   try {
//     final token = await _storage.read(key: 'auth_token');
 
//     if (token == null || token.isEmpty) {
//       print("❌ TOKEN NOT FOUND");
//       return null;
//     }
 
//     print("✅ TOKEN FOUND: ${token.substring(0, 20)}...");
//     return token;
 
//   } catch (e) {
//     print("❌ Error getting token: $e");
//     return null;
//   }
// }
//   /// ================================
//   /// ROLE HELPERS
//   /// ================================
//   static Future<String?> getUserRole() async {
//     try {
//       final role = await _storage.read(key: 'user_role');
//       print("👤 USER ROLE: $role");
//       return role;
//     } catch (e) {
//       print("❌ Error getting user role: $e");
//       return null;
//     }
//   }
 
//   static Future<bool> isAdmin() async {
//     final role = await getUserRole();
//     return role == 'admin';
//   }
 
//   static Future<bool> isStaff() async {
//     final role = await getUserRole();
//     return role == 'staff';
//   }
 
//   /// ================================
//   /// LOGOUT
//   /// ================================
//   static Future<void> logout() async {
//     _isLoggedIn = false;
//     _userData = null;
//     await _storage.deleteAll();
//     print('✅ User logged out');
//   }
 
//   /// ================================
//   /// CHECK LOGIN STATUS
//   /// ================================
//   static Future<bool> checkLoginStatus() async {
//     try {
//       if (_isLoggedIn) return true;
 
//       final token = await _storage.read(key: 'auth_token');
//       final isLoggedIn = token != null;
 
//       if (isLoggedIn) {
//         _isLoggedIn = true;
 
//         final userDataString = await _storage.read(key: 'userData');
//         if (userDataString != null) {
//           _userData = Map<String, dynamic>.from(json.decode(userDataString));
//         }
//       }
 
//       return isLoggedIn;
//     } catch (e) {
//       print('❌ checkLoginStatus error: $e');
//       return false;
//     }
//   }
 
//   /// ================================
//   /// GETTERS
//   /// ================================
//   static bool get isLoggedIn => _isLoggedIn;
//   static Map<String, dynamic>? get userData => _userData;
// }
// import 'dart:convert';
// import 'package:calviq/services/subscription_service.dart';
// import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// import 'package:http/http.dart' as http;
// import 'package:shared_preferences/shared_preferences.dart';
 
// class AuthService {
//   static final FlutterSecureStorage _storage = const FlutterSecureStorage();
//   static const String baseUrl = 'https://dfms.impacgo.com';
 
//   static bool _isLoggedIn = false;
//   static Map<String, dynamic>? _userData;
 
//   /// ================================
//   /// LOGIN REQUEST
//   /// ================================
//   static Future<Map<String, dynamic>> loginRequest(
//       String email, String password) async {
//     final response = await http.post(
//       Uri.parse("$baseUrl/api/login"),
//       headers: {'Content-Type': 'application/json'},
//       body: jsonEncode({"email": email, "password": password}),
//     );
 
//     print("LOGIN STATUS: ${response.statusCode}");
//     print("LOGIN BODY: ${response.body}");
 
//     if (response.statusCode == 200) {
//       return jsonDecode(response.body);
//     }
//     throw Exception("Login failed");
//   }
 
//   /// ================================
//   /// SAVE LOGIN DATA
//   /// ================================
//   static Future<void> login(Map<String, dynamic> responseData) async {
//     try {
//       _isLoggedIn = true;
 
//       final token = responseData['token'];
//       final user = responseData['user'];
 
//       if (user == null) {
//         print("❌ USER IS NULL → CHECK API RESPONSE");
//         return;
//       }
 
//       _userData = user;
 
//       /// ✅ SAVE TOKEN
//       if (token != null) {
//         await _storage.write(key: 'auth_token', value: token);
//         print(
//             '✅ Token saved: ${token.substring(0, token.length > 20 ? 20 : token.length)}...');
//       } else {
//         print("❌ TOKEN IS NULL");
//       }
 
//       /// ✅ SAVE USER DATA
//       await _storage.write(key: 'isLoggedIn', value: 'true');
//       await _storage.write(key: 'userData', value: jsonEncode(user));
 
//       /// ✅ SAVE EXTRA FIELDS SAFELY
//       if (user['id'] != null) {
//         await _storage.write(key: 'user_id', value: user['id'].toString());
//       }
 
//       if (user['admin_id'] != null) {
//         await _storage.write(
//           key: 'admin_id',
//           value: user['admin_id'].toString(),
//         );
//       }
 
//       if (user['role'] != null) {
//         await _storage.write(
//           key: 'user_role',
//           value: user['role'].toString(),
//         );
//       }
 
//       // ========== NEW: SAVE SUBSCRIPTION DATA ==========
//       await SubscriptionService.save(
//         planType: user['plan_type'] ?? 'trial',
//         trialExpiry: user['trial_expiry'] ?? '',
//         isExpired: user['is_trial_expired'] ?? false,
//       );
 
//       print('✅ User logged in, token saved');
//       print('👤 Role: ${user['role']}');
//       print('👤 Admin ID: ${user['admin_id']}');
//       print(
//           '📅 Plan: ${user['plan_type']}, Expired: ${user['is_trial_expired']}');
//     } catch (e) {
//       print('❌ Error saving login state: $e');
//     }
//   }
 
//   /// ================================
//   /// 🔥 GET TOKEN (MAIN FIX)
//   /// ================================
//   static Future<String?> getAuthToken() async {
//     try {
//       final token = await _storage.read(key: 'auth_token');
 
//       if (token == null || token.isEmpty) {
//         print("❌ TOKEN NOT FOUND");
//         return null;
//       }
 
//       print("✅ TOKEN FOUND: ${token.substring(0, 20)}...");
//       return token;
//     } catch (e) {
//       print("❌ Error getting token: $e");
//       return null;
//     }
//   }
 
//   /// ================================
//   /// ROLE HELPERS
//   /// ================================
//   static Future<String?> getUserRole() async {
//     try {
//       final role = await _storage.read(key: 'user_role');
//       print("👤 USER ROLE: $role");
//       return role;
//     } catch (e) {
//       print("❌ Error getting user role: $e");
//       return null;
//     }
//   }
 
//   static Future<bool> isAdmin() async {
//     final role = await getUserRole();
//     return role == 'admin';
//   }
 
//   static Future<bool> isStaff() async {
//     final role = await getUserRole();
//     return role == 'staff';
//   }
 
//   /// ================================
//   /// LOGOUT
//   /// ================================
//   static Future<void> logout() async {
//     _isLoggedIn = false;
//     _userData = null;
//     await _storage.deleteAll(); // delete token and other secure data
//     await SubscriptionService.clear(); // clear subscription data
 
//     // Clear SharedPreferences flags used by router and elsewhere
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.remove('isLoggedIn');
//     await prefs.remove('userData');
//     await prefs.remove('logged_in_user_id');
//     await prefs.remove('admin_id');
 
//     print('✅ User logged out');
//   }
 
//   /// ================================
//   /// CHECK LOGIN STATUS
//   /// ================================
//   static Future<bool> checkLoginStatus() async {
//     try {
//       if (_isLoggedIn) return true;
 
//       final token = await _storage.read(key: 'auth_token');
//       final isLoggedIn = token != null;
 
//       if (isLoggedIn) {
//         _isLoggedIn = true;
 
//         final userDataString = await _storage.read(key: 'userData');
//         if (userDataString != null) {
//           _userData = Map<String, dynamic>.from(json.decode(userDataString));
//         }
//       }
 
//       return isLoggedIn;
//     } catch (e) {
//       print('❌ checkLoginStatus error: $e');
//       return false;
//     }
//   }
 
//   /// ================================
//   /// GETTERS
//   /// ================================
//   static bool get isLoggedIn => _isLoggedIn;
//   static Map<String, dynamic>? get userData => _userData;
// }
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:calviq/services/subscription_service.dart';
import 'package:calviq/services/herd_snapshot_service.dart';
import 'package:calviq/services/local_db_service.dart';
import 'package:calviq/services/lookup_service.dart';
import 'package:calviq/services/sync_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:calviq/services/farm_settings_service.dart';
import 'package:calviq/utils/constants.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
 
class AuthService {
  static final FlutterSecureStorage _storage = const FlutterSecureStorage();
  //static const String baseUrl = 'https://dfms.impacgo.com';
 
  static bool _isLoggedIn = false;
  static Map<String, dynamic>? _userData;
 
  /// LOGIN REQUEST – sends "username" (can be email or actual username)
  static Future<Map<String, dynamic>> loginRequest(
      String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse("${ApiConstants.baseUrl}/login"),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({"username": username, "password": password}),
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      final decoded = response.body.isNotEmpty ? jsonDecode(response.body) : null;
      throw Exception(
          (decoded is Map ? decoded['message'] : null) ?? 'Login failed');
    } on TimeoutException {
      throw Exception('Login timed out. Check your connection and try again.');
    } on SocketException {
      throw Exception('No internet connection. Please check your network.');
    }
  }
 
  /// SAVE LOGIN DATA (token, user, subscription)
  static Future<void> login(Map<String, dynamic> responseData) async {
    try {
      _isLoggedIn = true;
 
      final token = responseData['token'];
      final user = responseData['user'];
 
      if (user == null) {
        return;
      }
 
      _userData = user;
 
      if (token != null) {
        await _storage.write(key: 'auth_token', value: token);
      }
 
      await _storage.write(key: 'isLoggedIn', value: 'true');
      await _storage.write(key: 'userData', value: jsonEncode(user));
 
      if (user['id'] != null) {
        await _storage.write(key: 'user_id', value: user['id'].toString());
      }
      if (user['admin_id'] != null) {
        await _storage.write(
          key: 'admin_id',
          value: user['admin_id'].toString(),
        );
      }
      if (user['role'] != null) {
        await _storage.write(
          key: 'user_role',
          value: user['role'].toString(),
        );
      }
 
      // Save subscription data
      await SubscriptionService.save(
        planType: user['plan_type'] ?? 'trial',
        trialExpiry: user['trial_expiry'] ?? '',
        isExpired: user['is_trial_expired'] ?? false,
      );

      // Complete herd copy for offline animal pickers (background, paged)
      unawaited(HerdSnapshotService.refreshIfStale(force: true));

    } catch (e) {
    }
  }
 
  /// GET AUTH TOKEN
  static Future<String?> getAuthToken() async {
    try {
      final token = await _storage.read(key: 'auth_token');
      if (token == null || token.isEmpty) {
        return null;
      }
      return token;
    } catch (e) {
      return null;
    }
  }
 
  /// GET USER ROLE
  static Future<String?> getUserRole() async {
    try {
      final role = await _storage.read(key: 'user_role');
      return role;
    } catch (e) {
      return null;
    }
  }
 
  /// GET LOGGED-IN USER ID (works for both admin and staff)
  static Future<String?> getUserId() async {
    try {
      return await _storage.read(key: 'user_id');
    } catch (_) {
      return null;
    }
  }

  /// GET LOGGED-IN USERNAME
  static Future<String?> getUsername() async {
    try {
      final data = await _storage.read(key: 'userData');
      if (data == null) return null;
      final decoded = jsonDecode(data) as Map<String, dynamic>?;
      return decoded?['username']?.toString();
    } catch (_) {
      return null;
    }
  }

  static Future<bool> isAdmin() async {
    final role = await getUserRole();
    return role == 'admin';
  }

  static Future<bool> isStaff() async {
    final role = await getUserRole();
    return role == 'staff';
  }
 
  /// LOGOUT
  static Future<void> logout() async {
    _isLoggedIn = false;
    _userData = null;
    await _storage.deleteAll();
    await SubscriptionService.clear();
    // farm data cached for offline use must not be visible to the next account
    await LocalDbService.clearAccountCache();
    LookupService.clearCache();
    FarmSettingsService.invalidateCache();
 
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('isLoggedIn');
    await prefs.remove('userData');
    await prefs.remove('logged_in_user_id');
    await prefs.remove('admin_id');
    // queued writes stay on the device for this account's next login; the
    // counters now belong to "no account"
    if (!kIsWeb) await SyncService.refreshCounts();
  }
 
  /// CHECK LOGIN STATUS
  static Future<bool> checkLoginStatus() async {
    try {
      if (_isLoggedIn) return true;
 
      final token = await _storage.read(key: 'auth_token');
      final isLoggedIn = token != null;
 
      if (isLoggedIn) {
        _isLoggedIn = true;
        final userDataString = await _storage.read(key: 'userData');
        if (userDataString != null) {
          _userData = Map<String, dynamic>.from(json.decode(userDataString));
        }
      }
      return isLoggedIn;
    } catch (e) {
      return false;
    }
  }
 
  static bool get isLoggedIn => _isLoggedIn;
  static Map<String, dynamic>? get userData => _userData;
}
