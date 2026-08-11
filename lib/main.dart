// // import 'package:flutter/material.dart';
// // import 'package:flutter_screenutil/flutter_screenutil.dart';
// // import 'package:firebase_core/firebase_core.dart';
// // import 'package:firebase_messaging/firebase_messaging.dart';
// // import 'package:CFMS/router.dart';
// // import 'firebase_options.dart';
// // import 'package:CFMS/services/push_notification_service.dart';

// // /// 🔥 Background handler (REQUIRED)
// // @pragma('vm:entry-point')
// // Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
// //   await Firebase.initializeApp(
// //     options: DefaultFirebaseOptions.currentPlatform,
// //   );

// //   print("📩 Background message received: ${message.messageId}");
// //   // Handle background message if needed
// // }

// // void main() async {
// //   WidgetsFlutterBinding.ensureInitialized();

// //   // 🔥 Initialize Firebase
// //   await Firebase.initializeApp(
// //     options: DefaultFirebaseOptions.currentPlatform,
// //   );

// //   // 🔥 Register background handler
// //   FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

// //   runApp(const MyApp());
// // }

// // class MyApp extends StatefulWidget {
// //   const MyApp({super.key});

// //   @override
// //   State<MyApp> createState() => _MyAppState();
// // }

// // class _MyAppState extends State<MyApp> {
// //   bool _initialized = false;

// //   @override
// //   void initState() {
// //     super.initState();
// //     _initNotifications();
// //   }

// //   Future<void> _initNotifications() async {
// //     if (!_initialized) {
// //       // Initialize push notification listeners only (without user ID)
// //       // Token registration will happen after login
// //       await PushNotificationService.setup();
// //       _initialized = true;
// //     }
// //   }

// //   @override
// //   Widget build(BuildContext context) {
// //     return ScreenUtilInit(
// //       designSize: const Size(360, 800),
// //       minTextAdapt: true,
// //       splitScreenMode: true,
// //       builder: (context, child) {
// //         return MaterialApp.router(
// //           routerConfig: router,
// //           debugShowCheckedModeBanner: false,
// //           theme: ThemeData(
// //             primaryColor: const Color(0xFF166534),
// //             scaffoldBackgroundColor: const Color(0xFFF8FAFC),
// //             fontFamily: 'Inter',
// //             appBarTheme: const AppBarTheme(
// //               backgroundColor: Colors.white,
// //               elevation: 0,
// //               iconTheme: IconThemeData(color: Color(0xFF1E293B)),
// //               titleTextStyle: TextStyle(
// //                 color: Color(0xFF1E293B),
// //                 fontSize: 20,
// //                 fontWeight: FontWeight.w700,
// //               ),
// //             ),
// //             elevatedButtonTheme: ElevatedButtonThemeData(
// //               style: ElevatedButton.styleFrom(
// //                 backgroundColor: const Color(0xFF166534),
// //                 foregroundColor: Colors.white,
// //                 shape: RoundedRectangleBorder(
// //                   borderRadius: BorderRadius.circular(12),
// //                 ),
// //                 elevation: 0,
// //               ),
// //             ),
// //             inputDecorationTheme: InputDecorationTheme(
// //               border: OutlineInputBorder(
// //                 borderRadius: BorderRadius.circular(12),
// //                 borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
// //               ),
// //               enabledBorder: OutlineInputBorder(
// //                 borderRadius: BorderRadius.circular(12),
// //                 borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
// //               ),
// //               focusedBorder: OutlineInputBorder(
// //                 borderRadius: BorderRadius.circular(12),
// //                 borderSide: const BorderSide(color: Color(0xFF166534)),
// //               ),
// //               filled: true,
// //               fillColor: Colors.white,
// //               contentPadding: const EdgeInsets.symmetric(
// //                 horizontal: 16,
// //                 vertical: 14,
// //               ),
// //             ),
// //             cardTheme: CardThemeData(
// //               elevation: 0,
// //               shape: RoundedRectangleBorder(
// //                 borderRadius: BorderRadius.circular(12),
// //               ),
// //               color: Colors.white,
// //             ),
// //           ),
// //         );
// //       },
// //     );
// //   }
// // }

// import 'package:flutter/material.dart';
// import 'package:flutter_screenutil/flutter_screenutil.dart';
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_messaging/firebase_messaging.dart';
// import 'package:CFMS/router.dart';
// import 'firebase_options.dart';
// import 'package:CFMS/services/push_notification_service.dart';
// import 'package:CFMS/services/auth/auth_service.dart'; // For auth initialization

// /// 🔥 Background handler (REQUIRED)
// @pragma('vm:entry-point')
// Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
//   await Firebase.initializeApp(
//     options: DefaultFirebaseOptions.currentPlatform,
//   );
//   print("📩 Background message received: ${message.messageId}");
// }

// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();

//   // 🔥 Initialize Firebase
//   await Firebase.initializeApp(
//     options: DefaultFirebaseOptions.currentPlatform,
//   );

//   // 🔥 Register background handler
//   FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

//   runApp(const MyApp());
// }

// class MyApp extends StatefulWidget {
//   const MyApp({super.key});

//   @override
//   State<MyApp> createState() => _MyAppState();
// }

// class _MyAppState extends State<MyApp> {
//   bool _initialized = false;

//   @override
//   void initState() {
//     super.initState();
//     _initNotifications();
//   }

//   Future<void> _initNotifications() async {
//     if (!_initialized) {
//       // Get user ID from AuthService if logged in
//       String userId = '';

//       if (AuthService.isLoggedIn && AuthService.userData != null) {
//         // Get user ID from the logged in user
//         userId = AuthService.userData?['id']?.toString() ?? '';
//         print('📱 Initializing notifications for user: $userId');
//       } else {
//         print(
//             '📱 No user logged in - notifications will initialize after login');
//       }

//       await PushNotificationService.initialize(userId);
//       _initialized = true;
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     return ScreenUtilInit(
//       designSize: const Size(360, 800),
//       minTextAdapt: true,
//       splitScreenMode: true,
//       builder: (context, child) {
//         return MaterialApp.router(
//           routerConfig: router,
//           debugShowCheckedModeBanner: false,
//           theme: ThemeData(
//             primaryColor: const Color(0xFF166534),
//             scaffoldBackgroundColor: const Color(0xFFF8FAFC),
//             fontFamily: 'Inter',
//             appBarTheme: const AppBarTheme(
//               backgroundColor: Colors.white,
//               elevation: 0,
//               iconTheme: IconThemeData(color: Color(0xFF1E293B)),
//               titleTextStyle: TextStyle(
//                 color: Color(0xFF1E293B),
//                 fontSize: 20,
//                 fontWeight: FontWeight.w700,
//               ),
//             ),
//             elevatedButtonTheme: ElevatedButtonThemeData(
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: const Color(0xFF166534),
//                 foregroundColor: Colors.white,
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//                 elevation: 0,
//               ),
//             ),
//             inputDecorationTheme: InputDecorationTheme(
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
//               ),
//               enabledBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: const BorderSide(color: Color(0xFF166534)),
//               ),
//               filled: true,
//               fillColor: Colors.white,
//               contentPadding: const EdgeInsets.symmetric(
//                 horizontal: 16,
//                 vertical: 14,
//               ),
//             ),
//             cardTheme: CardThemeData(
//               elevation: 0,
//               shape: RoundedRectangleBorder(
//                 borderRadius: BorderRadius.circular(12),
//               ),
//               color: Colors.white,
//             ),
//           ),
//         );
//       },
//     );
//   }
// }
// import 'package:flutter/material.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_screenutil/flutter_screenutil.dart';
// import 'package:DFMS/router.dart';
// import 'package:DFMS/services/auth/auth_service.dart';

// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();

//   // ✅ Firebase removed → directly run app
//   runApp(const MyApp());
// }

// class MyApp extends StatefulWidget {
//   const MyApp({super.key});

//   @override
//   State<MyApp> createState() => _MyAppState();
// }

// class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
//   bool _notificationsInitialized = false;

//   @override
//   void initState() {
//     super.initState();
//     WidgetsBinding.instance.addObserver(this);

//     _tryInitNotifications(); // Keep your logic
//     _addLoginListener();     // Keep your logic
//   }

//   /// 🔥 Now SAFE (No Firebase)
//   Future<void> _tryInitNotifications() async {
//     if (_notificationsInitialized) return;

//     final isLoggedIn = AuthService.isLoggedIn;
//     final userData = AuthService.userData;

//     if (isLoggedIn && userData != null) {
//       final userId = userData['id']?.toString() ?? '';
//       final adminId = userData['admin_id']?.toString() ?? '';

//       if (userId.isNotEmpty && adminId.isNotEmpty) {
//         print(
//             '📱 In-app notifications ready for user: $userId, admin: $adminId');

//         // ❌ Firebase removed → no PushNotificationService
//         // ✅ Your in-app notification system will work from backend

//         _notificationsInitialized = true;
//       } else {
//         print('⚠️ Cannot initialize: userId or adminId empty');
//       }
//     } else {
//       print(
//           '📱 User not logged in – notifications will initialize after login');
//     }
//   }

//   void _addLoginListener() {
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       // Keep as is (no change)
//     });
//   }

//   @override
//   void didChangeAppLifecycleState(AppLifecycleState state) {
//     if (state == AppLifecycleState.resumed) {
//       _tryInitNotifications(); // Keep behavior same
//     }
//   }

//   @override
//   void dispose() {
//     WidgetsBinding.instance.removeObserver(this);
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return ScreenUtilInit(
//       designSize: const Size(360, 800),
//       minTextAdapt: true,
//       splitScreenMode: true,
//       builder: (context, child) {
//         return MaterialApp.router(
//           routerConfig: router,
//           debugShowCheckedModeBanner: false,
//           theme: ThemeData(
//             primaryColor: const Color(0xFF166534),
//             scaffoldBackgroundColor: const Color(0xFFF8FAFC),
//             fontFamily: 'Inter',
//             appBarTheme: const AppBarTheme(
//               backgroundColor: Colors.white,
//               elevation: 0,
//               iconTheme: IconThemeData(color: Color(0xFF1E293B)),
//               titleTextStyle: TextStyle(
//                 color: Color(0xFF1E293B),
//                 fontSize: 20,
//                 fontWeight: FontWeight.w700,
//               ),
//             ),
//             elevatedButtonTheme: ElevatedButtonThemeData(
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: const Color(0xFF166534),
//                 foregroundColor: Colors.white,
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//                 elevation: 0,
//               ),
//             ),
//             inputDecorationTheme: InputDecorationTheme(
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
//               ),
//               enabledBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: const BorderSide(color: Color(0xFF166534)),
//               ),
//               filled: true,
//               fillColor: Colors.white,
//               contentPadding: const EdgeInsets.symmetric(
//                 horizontal: 16,
//                 vertical: 14,
//               ),
//             ),
//             cardTheme: CardThemeData(
//               elevation: 0,
//               shape: RoundedRectangleBorder(
//                 borderRadius: BorderRadius.circular(12),
//               ),
//               color: Colors.white,
//             ),
//           ),
//         );
//       },
//     );
//   }
// }
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:dfms/router.dart';
import 'package:dfms/services/auth/auth_service.dart';
import 'package:dfms/services/notification_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:dfms/services/local_db_service.dart';
import 'package:dfms/services/sync_service.dart';
import 'package:dfms/services/connectivity_service.dart';
import 'package:dfms/widgets/offline_banner.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ScreenUtil.ensureScreenSize();

  // Offline support — mobile only (SQLite not available on web)
  if (!kIsWeb) {
    await LocalDbService.getPendingCount(); // opens DB
    await SyncService.initCount();
    await ConnectivityService.init();
  }

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  bool _notificationsInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tryInitNotifications();
    _addLoginListener();
  }

  Future<void> _tryInitNotifications() async {
    if (_notificationsInitialized) return;

    await NotificationService.init();

    final isLoggedIn = AuthService.isLoggedIn;
    final userData = AuthService.userData;

    if (isLoggedIn && userData != null) {
      final userId = userData['id']?.toString() ?? '';
      final adminId = userData['admin_id']?.toString() ?? '';

      if (userId.isNotEmpty && adminId.isNotEmpty) {
        _notificationsInitialized = true;
      }
    }
  }

  void _addLoginListener() {
    WidgetsBinding.instance.addPostFrameCallback((_) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _tryInitNotifications();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(360, 800),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return MaterialApp.router(
          routerConfig: router,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => Column(
            children: [
              const OfflineBanner(),
              Expanded(child: child ?? const SizedBox.shrink()),
            ],
          ),
          theme: ThemeData(
            primaryColor: const Color(0xFF166534),
            scaffoldBackgroundColor: const Color(0xFFF8FAFC),
            fontFamily: 'Inter',
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              elevation: 0,
              iconTheme: IconThemeData(color: Color(0xFF1E293B)),
              titleTextStyle: TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF166534)),
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
            cardTheme: CardThemeData(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              color: Colors.white,
            ),
          ),
        );
      },
    );
  }
}