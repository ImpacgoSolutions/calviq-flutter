import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart'; // ADD this import
import '../services/auth/secure_storage_service.dart';
 
class SecureScreenWrapper extends StatelessWidget {
  final Widget child;
  final String screenName;
 
  const SecureScreenWrapper({
    Key? key,
    required this.child,
    required this.screenName,
  }) : super(key: key);
 
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _checkAccess(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }
       
       
        if (snapshot.data == false) {
          // Not logged in - go to login
          WidgetsBinding.instance.addPostFrameCallback((_) {
            // FIX: Use GoRouter instead of Navigator
            if (context.mounted) {
              print('🔒 SecureScreenWrapper: Redirecting to login');
              context.go('/login');  // Use GoRouter's go() method
            }
          });
          return SizedBox();
        }
       
        return child;
      },
    );
  }
 
  Future<bool> _checkAccess() async {
    final storage = SecureStorageService();
    return await storage.isLoggedIn();
  }
}
 