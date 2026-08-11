// import 'package:firebase_messaging/firebase_messaging.dart';
// import 'package:http/http.dart' as http;
// import 'dart:convert';

// class NotificationService {
//   static const String baseUrl = "http://16.112.78.2:3000";

//   /// Initialize notification listeners
//   static void initialize() {
//     // Foreground notification
//     FirebaseMessaging.onMessage.listen((RemoteMessage message) {
//       print("📩 Foreground notification received");

//       if (message.notification != null) {
//         print("Title: ${message.notification!.title}");
//         print("Body: ${message.notification!.body}");
//       }

//       if (message.data["type"] == "treatment_reminder") {
//         print("🐄 Treatment reminder received");
//       }
//     });

//     // When user taps notification
//     FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
//       print("🔔 Notification clicked");

//       if (message.data["type"] == "treatment_reminder") {
//         String cowTag = message.data["cow_tag"] ?? "";

//         print("Navigate to treatment screen for cow: $cowTag");

//         // Example navigation logic (optional)
//         // navigatorKey.currentState?.pushNamed("/health");
//       }
//     });
//   }

//   /// Register FCM token to backend
//   static Future<void> registerToken(String userId) async {
//     try {
//       FirebaseMessaging messaging = FirebaseMessaging.instance;

//       // Request permission (important for iOS, safe for Android)
//       await messaging.requestPermission();

//       // Get FCM token
//       String? token = await messaging.getToken();

//       print("📲 FCM TOKEN: $token");

//       if (token == null) return;

//       await http.post(
//         Uri.parse("$baseUrl/api/fcm/register-token"),
//         headers: {"Content-Type": "application/json"},
//         body: jsonEncode({"user_id": userId, "fcm_token": token}),
//       );

//       print("✅ FCM token registered successfully");
//     } catch (e) {
//       print("❌ FCM register error: $e");
//     }
//   }
// }
// import 'package:firebase_messaging/firebase_messaging.dart';
// import 'package:http/http.dart' as http;
// import 'dart:convert';
// import 'dart:io' show Platform;

// class NotificationService {
//   static const String baseUrl = "http://18.60.232.178:3000";

//   /// Initialize notification listeners (foreground & tap)
//   static void initialize() {
//     // Foreground notification
//     FirebaseMessaging.onMessage.listen((RemoteMessage message) {
//       print("📩 Foreground notification received");
//       if (message.notification != null) {
//         print("Title: ${message.notification!.title}");
//         print("Body: ${message.notification!.body}");
//       }
//       if (message.data["type"] == "treatment_reminder") {
//         print("🐄 Treatment reminder received");
//       }
//     });

//     // When user taps notification
//     FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
//       print("🔔 Notification clicked");
//       if (message.data["type"] == "treatment_reminder") {
//         String cowTag = message.data["cow_tag"] ?? "";
//         print("Navigate to treatment screen for cow: $cowTag");
//         // Add your navigation logic here if needed
//       }
//     });
//   }

//   /// Register FCM token to backend with admin_id and device_type
//   static Future<void> registerToken(String userId, String adminId) async {
//     print("📤 REGISTERING TOKEN: userId=$userId, adminId=$adminId");
//     try {
//       FirebaseMessaging messaging = FirebaseMessaging.instance;
//       await messaging.requestPermission();
//       String? token = await messaging.getToken();
//       print("📲 FCM TOKEN: $token");
//       if (token == null) return;

//       final response = await http.post(
//         Uri.parse("$baseUrl/api/fcm/register-token"),
//         headers: {"Content-Type": "application/json"},
//         body: jsonEncode({
//           "user_id": userId,
//           "fcm_token": token,
//           "admin_id": adminId,
//           "device_type": Platform.isAndroid ? "android" : "ios",
//         }),
//       );

//       if (response.statusCode == 200) {
//         print("✅ FCM token registered successfully");
//       } else {
//         print("❌ Failed to register token: ${response.body}");
//       }
//     } catch (e) {
//       print("❌ FCM register error: $e");
//     }
//   }
// }
// class NotificationService {
//   static const String baseUrl = "https://dfms.impacgo.com";

//   /// In-app notifications handled via backend
//   static void initialize() {
//     print("📱 In-app notification system active");
//   }

//   static Future<void> registerToken(String userId, String adminId) async {
//     // ❌ No Firebase → nothing needed
//     print("ℹ️ Token registration skipped (Firebase removed)");
//   }
// }
