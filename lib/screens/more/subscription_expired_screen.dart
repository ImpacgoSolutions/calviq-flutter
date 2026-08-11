import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
 
import '../../services/auth/auth_service.dart';
import '../../utils/constants.dart';
 
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
 
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}
 
class _LoginScreenState extends State<LoginScreen> {
  static const Color primaryGreen = Color(0xFF166534);
  static const Color softGreenBg = Color(0xFFEFF6F0);
  static const Color borderGrey = Color(0xFFE5E7EB);
  static const Color textGrey = Color(0xFF6B7280);
  static const Color errorRed = Color(0xFFDC2626);
 
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;
  String _errorMessage = '';
  bool _obscurePassword = true;
  bool _licenseAccepted = false;
 
  @override
  void initState() {
    super.initState();
    _checkAutoLogin();
  }
 
  void _showLicenseDialog(Map<String, dynamic> userData) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text(
                "End User License Agreement",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              content: SizedBox(
                width: 400,
                height: 320,
                child: Column(
                  children: [
                    const Expanded(
                      child: SingleChildScrollView(
                        child: Text(
                          """
Software License Notice
 
This software is licensed, not sold.
 
The application and all underlying source code, architecture, and intellectual property are the exclusive property of Your IMPACGO SOLUTION.
 
The Client is granted a non-exclusive, non-transferable, perpetual license to use this software for internal business operations only.
 
Redistribution, resale, sublicensing, reverse engineering, or copying is strictly prohibited.
                        """,
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Checkbox(
                          value: _licenseAccepted,
                          onChanged: (val) {
                            setStateDialog(() {
                              _licenseAccepted = val ?? false;
                            });
                          },
                        ),
                        const Expanded(
                          child: Text(
                            "By continuing, you agree to the License Terms.",
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: _licenseAccepted
                      ? () async {
                          await _storeLicenseAcceptance(userData);
                          Navigator.of(dialogContext).pop();
 
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Login successful!'),
                                backgroundColor: Colors.green,
                                duration: const Duration(seconds: 2),
                              ),
                            );
 
                            await Future.delayed(
                                const Duration(milliseconds: 100));
 
                            if (context.mounted) {
                              print('🚀 Navigating to dashboard...');
                              context.go('/');
                            }
                          }
                        }
                      : null,
                  child: const Text("Agree & Continue"),
                ),
              ],
            );
          },
        );
      },
    );
  }
 
  Future<void> _registerFCMToken(String userId) async {
    try {
      // Firebase messaging not used in this version – skip
      print("📲 FCM registration skipped (Firebase not configured)");
    } catch (e) {
      print("❌ FCM registration error: $e");
    }
  }
 
  Future<void> _storeLicenseAcceptance(Map<String, dynamic> userData) async {
    try {
      final authToken = await AuthService.getAuthToken();
      await http.post(
        Uri.parse('${ApiConstants.baseUrl}/license/accept'),
        headers: {
          'Content-Type': 'application/json',
          if (authToken != null) 'Authorization': 'Bearer $authToken',
        },
        body: jsonEncode({
          "userId": userData["id"],
          "acceptedAt": DateTime.now().toIso8601String(),
        }),
      );
    } catch (e) {
      debugPrint("License storage error: $e");
    }
  }
 
  Future<void> _checkAutoLogin() async {
    try {
      final isLoggedIn = await AuthService.checkLoginStatus();
 
      if (isLoggedIn && context.mounted) {
        print('✅ Auto-login: Already logged in, redirecting to dashboard');
        context.go('/');
      }
    } catch (e) {
      print('Auto login check error: $e');
    }
  }
 
  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
 
  Future<void> _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
 
    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter both email and password';
      });
      return;
    }
 
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });
 
    try {
      print('Attempting login with email: $email');
 
      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.login}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({"email": email, "password": password}),
      );
 
      print('✅ Login Response Status: ${response.statusCode}');
      print('✅ Login Response Body: ${response.body}');
 
      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final userData = responseData['user'] as Map<String, dynamic>;
 
        // Add token to userData for storage
        userData['token'] = responseData['token'];
 
        // Ensure admin_id is set for admin users
        if (userData['role'] == 'admin') {
          userData['admin_id'] = userData['id'];
        }
 
        print('✅ User role: ${userData['role']}');
        print('✅ Admin ID: ${userData['admin_id']}');
 
        await AuthService.login(userData);
 
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('isLoggedIn', true);
        await prefs.setString('userData', jsonEncode(userData));
        await prefs.setString('plan_type', userData['plan_type'] ?? '');
        await prefs.setString('trial_expiry', userData['trial_expiry'] ?? '');
        await prefs.setBool('is_trial_expired', userData['is_trial_expired'] ?? false);
 
        final String userId = userData['id']?.toString() ?? '';
        if (userId.isNotEmpty) {
          await prefs.setString('logged_in_user_id', userId);
        }
 
        if (userData['admin_id'] != null) {
          await prefs.setString('admin_id', userData['admin_id'].toString());
        }
 
        print('💾 Login state explicitly saved to SharedPreferences');
 
        if (userId.isNotEmpty) {
          await _registerFCMToken(userId);
        }
 
        if (context.mounted) {
  if (userData['is_trial_expired'] == true) {
    context.go('/subscription-expired'); // 🚫 BLOCK APP
  } else {
    _showLicenseDialog(userData); // ✅ normal flow
  }
}
      } else {
        setState(() {
          _errorMessage = 'Invalid email or password';
        });
      }
    } catch (error) {
      print('❌ Login error: $error');
      setState(() {
        _errorMessage = 'Network error. Please check your connection.';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
 
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: softGreenBg,
      body: SafeArea(
        child: Center(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isMobile = constraints.maxWidth < 600;
 
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 16 : 0,
                  vertical: 32,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(28, 36, 28, 30),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 26,
                          offset: const Offset(0, 16),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: primaryGreen.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(40),
                          ),
                          child: const Icon(
                            Icons.agriculture,
                            size: 40,
                            color: primaryGreen,
                          ),
                        ),
                        const Text(
                          'Welcome to Cow Farming',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: primaryGreen,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Manage cows, milk & daily farm operations',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: textGrey,
                          ),
                        ),
                        const SizedBox(height: 32),
                        if (_errorMessage.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: errorRed.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: errorRed.withOpacity(0.3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: errorRed,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMessage,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: errorRed,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            hintText: 'Enter your email address',
                            prefixIcon: const Icon(Icons.email_outlined,
                                size: 20, color: primaryGreen),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: borderGrey),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: borderGrey),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: primaryGreen),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            hintText: 'Enter your password',
                            prefixIcon: const Icon(Icons.lock_outline,
                                size: 20, color: primaryGreen),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                                size: 20,
                                color: primaryGreen,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: borderGrey),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: borderGrey),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: primaryGreen),
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _login,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryGreen,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Login',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextButton(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Reset Password'),
                                content: const Text(
                                    'Contact administrator to reset your password.'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('OK'),
                                  ),
                                ],
                              ),
                            );
                          },
                          child: const Text(
                            'Forgot Password?',
                            style: TextStyle(
                              fontSize: 13,
                              color: primaryGreen,
                            ),
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(top: 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: softGreenBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'How to login:',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: primaryGreen,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                '1. Use staff credentials created in Staff Management',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: textGrey,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                '2. Example: staff1@gmail.com',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: textGrey,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                '3. Enter the password you set when creating the staff account',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: textGrey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
 
 