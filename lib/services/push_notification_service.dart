// import 'dart:convert';
// import 'package:CFMS/services/notifaction_service.dart';
// import 'package:firebase_messaging/firebase_messaging.dart';
// import 'package:flutter_local_notifications/flutter_local_notifications.dart';
// import 'package:go_router/go_router.dart';

// import 'package:CFMS/router.dart'; // rootNavigatorKey

// class PushNotificationService {

//   static final FirebaseMessaging _messaging =
//       FirebaseMessaging.instance;

//   static final FlutterLocalNotificationsPlugin
//       _localNotifications = FlutterLocalNotificationsPlugin();

//   /// ===============================
//   /// INITIALIZE PUSH NOTIFICATIONS
//   /// ===============================
//   static Future<void> initialize(String userId) async {

//     /// Request notification permission
//     await _messaging.requestPermission();

//     /// Android initialization
//     const AndroidInitializationSettings androidSettings =
//         AndroidInitializationSettings('@mipmap/ic_launcher');

//     const InitializationSettings initSettings =
//         InitializationSettings(android: androidSettings);

//     await _localNotifications.initialize(
//       initSettings,
//       onDidReceiveNotificationResponse: (details) {
//         if (details.payload != null) {

//           final Map<String, dynamic> data =
//               jsonDecode(details.payload!);

//           _handleNavigation(data);

//         }
//       },
//     );

//     /// Get FCM token
//     String? token = await _messaging.getToken();

//     print("🔥 FCM TOKEN: $token");

//     /// Register token to backend
//     if (token != null) {
//       await NotificationService.registerToken(userId);
//     }

//     /// Foreground messages
//     FirebaseMessaging.onMessage.listen((RemoteMessage message) {

//       _showForegroundNotification(message);

//     });

//     /// When notification clicked (background)
//     FirebaseMessaging.onMessageOpenedApp.listen(
//       (RemoteMessage message) {

//         _handleNavigation(message.data);

//       },
//     );

//     /// When notification clicked (terminated state)
//     RemoteMessage? initialMessage =
//         await _messaging.getInitialMessage();

//     if (initialMessage != null) {

//       _handleNavigation(initialMessage.data);

//     }
//   }

//   /// ===============================
//   /// SHOW FOREGROUND NOTIFICATION
//   /// ===============================
//   static Future<void> _showForegroundNotification(
//     RemoteMessage message,
//   ) async {

//     const AndroidNotificationDetails androidDetails =
//         AndroidNotificationDetails(
//       'farm_channel',
//       'Farm Alerts',
//       channelDescription: 'Farm notification channel',
//       importance: Importance.max,
//       priority: Priority.high,
//     );

//     const NotificationDetails notificationDetails =
//         NotificationDetails(android: androidDetails);

//     await _localNotifications.show(
//       message.hashCode,
//       message.notification?.title ?? 'Notification',
//       message.notification?.body ?? '',
//       notificationDetails,
//       payload: jsonEncode(message.data),
//     );
//   }

//   /// ===============================
//   /// HANDLE NAVIGATION
//   /// ===============================
//   static void _handleNavigation(
//     Map<String, dynamic> data,
//   ) {

//     final route = data['route'];
//     final blockId = data['blockId'];

//     if (route != null) {

//       rootNavigatorKey.currentContext?.push(
//         route,
//         extra: {
//           'blockId': blockId,
//         },
//       );

//     }

//   }
// }

// import 'dart:convert';
// import 'package:calviq/services/notifaction_service.dart';
// import 'package:firebase_messaging/firebase_messaging.dart';
// import 'package:flutter_local_notifications/flutter_local_notifications.dart';
// import 'package:go_router/go_router.dart';
// import 'package:calviq/router.dart'; // rootNavigatorKey

// class PushNotificationService {
//   static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
//   static final FlutterLocalNotificationsPlugin _localNotifications =
//       FlutterLocalNotificationsPlugin();

//   /// ===============================
//   /// INITIALIZE PUSH NOTIFICATIONS (full setup)
//   /// ===============================
//   static Future<void> initialize(String userId, String adminId) async {
//     print("🔔 PNS INIT: userId=$userId, adminId=$adminId");

//     await _messaging.requestPermission();

//     const AndroidInitializationSettings androidSettings =
//         AndroidInitializationSettings('@mipmap/ic_launcher');
//     const InitializationSettings initSettings =
//         InitializationSettings(android: androidSettings);

//     await _localNotifications.initialize(
//       initSettings,
//       onDidReceiveNotificationResponse: (details) {
//         if (details.payload != null) {
//           final Map<String, dynamic> data = jsonDecode(details.payload!);
//           _handleNavigation(data);
//         }
//       },
//     );

//     String? token = await _messaging.getToken();
//     print("🔥 FCM TOKEN: $token");

//     if (token != null) {
//       await NotificationService.registerToken(userId, adminId);
//     }

//     FirebaseMessaging.onMessage.listen((RemoteMessage message) {
//       _showForegroundNotification(message);
//     });

//     FirebaseMessaging.onMessageOpenedApp.listen(
//       (RemoteMessage message) {
//         _handleNavigation(message.data);
//       },
//     );

//     RemoteMessage? initialMessage = await _messaging.getInitialMessage();
//     if (initialMessage != null) {
//       _handleNavigation(initialMessage.data);
//     }
//   }

//   /// ===============================
//   /// NEW: ONLY REGISTER TOKEN (no listeners, no duplicate setup)
//   /// Call this after login
//   /// ===============================
//   static Future<void> registerTokenOnly(String userId, String adminId) async {
//     print("🔔 REGISTER TOKEN ONLY: userId=$userId, adminId=$adminId");
//     if (userId.isEmpty || adminId.isEmpty) {
//       print("⚠️ Cannot register token: userId or adminId empty");
//       return;
//     }
//     String? token = await _messaging.getToken();
//     if (token != null) {
//       await NotificationService.registerToken(userId, adminId);
//     } else {
//       print("⚠️ No FCM token available");
//     }
//   }

//   /// ===============================
//   /// SHOW FOREGROUND NOTIFICATION
//   /// ===============================
//   static Future<void> _showForegroundNotification(RemoteMessage message) async {
//     const AndroidNotificationDetails androidDetails =
//         AndroidNotificationDetails(
//       'farm_channel',
//       'Farm Alerts',
//       channelDescription: 'Farm notification channel',
//       importance: Importance.max,
//       priority: Priority.high,
//     );
//     const NotificationDetails notificationDetails =
//         NotificationDetails(android: androidDetails);

//     await _localNotifications.show(
//       message.hashCode,
//       message.notification?.title ?? 'Notification',
//       message.notification?.body ?? '',
//       notificationDetails,
//       payload: jsonEncode(message.data),
//     );
//   }

//   /// ===============================
//   /// HANDLE NAVIGATION
//   /// ===============================
//   static void _handleNavigation(Map<String, dynamic> data) {
//     final route = data['route'];
//     final blockId = data['blockId'];
//     if (route != null) {
//       rootNavigatorKey.currentContext?.push(
//         route,
//         extra: {'blockId': blockId},
//       );
//     }
//   }
// }
// class PushNotificationService {
//   static Future<void> initialize(String userId, String adminId) async {
//     print("📱 Push notifications disabled (Firebase removed)");
//   }

//   static Future<void> registerTokenOnly(String userId, String adminId) async {
//     print("📱 Token registration disabled (Firebase removed)");
//   }
// }
