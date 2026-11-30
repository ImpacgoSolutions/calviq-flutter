import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:convert';
import 'package:calviq/services/sync_service.dart';

import '../../services/auth/auth_service.dart';
import '../../utils/constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const Color primaryGreen = Color(0xFF166534);
  static const Color softGreenBg = Color(0xFFEFF6F0);
  static const Color errorRed = Color(0xFFDC2626);

  final TextEditingController _usernameController = TextEditingController();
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
              title: Text(
                'auth_eula_title'.tr(),
                style: const TextStyle(fontWeight: FontWeight.bold),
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

The application and all underlying source code, architecture, and intellectual property are the exclusive property of CALVIQ.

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
                        Expanded(
                          child: Text(
                            'auth_agree_continue'.tr(),
                            style: const TextStyle(fontSize: 12),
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
                  child: Text('common_cancel'.tr()),
                ),
                ElevatedButton(
                  onPressed: _licenseAccepted
                      ? () async {
                          await _storeLicenseAcceptance(userData);
                          Navigator.of(dialogContext).pop();

                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('auth_login_success'.tr()),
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
                  child: Text('auth_agree_continue'.tr()),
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
      final prefs = await SharedPreferences.getInstance();
      final authToken = prefs.getString('token');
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
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    if (username.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'auth_empty_fields'.tr();
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      print('Attempting login with username: $username');

      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.login}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({"username": username, "password": password}),
      );

      // (the body holds the auth token — never print it)
      print('✅ Login Response Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final userData = responseData['user'] as Map<String, dynamic>;

        // Ensure admin_id for admin
        if (userData['role'] == 'admin') {
          userData['admin_id'] = userData['id'];
        }

        print('✅ User role: ${userData['role']}');
        print('✅ Admin ID: ${userData['admin_id']}');

        await AuthService.login(responseData);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('isLoggedIn', true);
        await prefs.setString('userData', jsonEncode(userData));

        final String userId = userData['id']?.toString() ?? '';
        if (userId.isNotEmpty) {
          await prefs.setString('logged_in_user_id', userId);
        }

        if (userData['admin_id'] != null) {
          await prefs.setString('admin_id', userData['admin_id'].toString());
        }

        print('💾 Login state saved');

        // Send writes this account saved offline — including ones kept while
        // the previous login had expired. Not awaited: login is not delayed.
        unawaited(SyncService.onLoggedIn());

        if (userId.isNotEmpty) {
          await _registerFCMToken(userId);
        }

        if (context.mounted) {
          _showLicenseDialog(userData);
        }
      } else {
        setState(() {
          _errorMessage = 'auth_invalid_credentials'.tr();
        });
      }
    } catch (error) {
      print('❌ Login error: $error');
      setState(() {
        _errorMessage = 'auth_network_error'.tr();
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
      backgroundColor: context.bgColor,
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
                      color: context.cardColor,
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
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: Image.asset(
                              'assets/logo.png',
                              height: 56,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        Text(
                          'auth_welcome'.tr(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: primaryGreen,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'auth_subtitle'.tr(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.textSecondary,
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
                          controller: _usernameController,
                          decoration: InputDecoration(
                            hintText: 'auth_username_hint'.tr(),
                            prefixIcon: const Icon(Icons.person_outline,
                                size: 20, color: primaryGreen),
                            filled: true,
                            fillColor: context.inputFillColor,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: context.borderColor),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: context.borderColor),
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
                            hintText: 'auth_password_hint'.tr(),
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
                            fillColor: context.inputFillColor,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: context.borderColor),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: context.borderColor),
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
                                : Text(
                                    'auth_login_btn'.tr(),
                                    style: const TextStyle(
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
                                title: Text('auth_reset_password'.tr()),
                                content: Text('auth_forgot_password'.tr()),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: Text('common_ok'.tr()),
                                  ),
                                ],
                              ),
                            );
                          },
                          child: Text(
                            'auth_forgot_password'.tr(),
                            style: const TextStyle(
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
                              Text(
                                '1. Use staff credentials created in Staff Management',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '2. Example: staff1@gmail.com',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '3. Enter the password you set when creating the staff account',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.textSecondary,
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
