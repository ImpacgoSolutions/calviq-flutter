// lib/screens/more/user_profile_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../services/auth/api_client.dart';
import '../../services/auth/auth_service.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  Map<String, dynamic> _userData = {
    'id': '',
    'name': '',
    'email': '',
    'role': '',
  };
  bool _isLoading = true;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _checkAdminAndLoad();
  }

  Future<void> _checkAdminAndLoad() async {
    final role = await AuthService.getUserRole();
    setState(() {
      _isAdmin = (role == 'admin');
    });
    await _fetchUserProfile();
  }

  // Fetch fresh user data from backend
  Future<void> _fetchUserProfile() async {
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataString = prefs.getString('userData');
      if (userDataString == null) {
        setState(() => _isLoading = false);
        return;
      }
      final localData = json.decode(userDataString);
      final userId = localData['id'];

      // Fetch from backend
      final data = await ApiClient.get("/users/$userId");
      if (data != null) {
        setState(() {
          _userData = {
            'id': data['id'],
            'name': data['name'] ?? 'User',
            'email': data['email'],
            'role': data['role'],
          };
        });
      } else {
        // Fallback to local data
        setState(() {
          _userData = {
            'id': localData['id'],
            'name': localData['username'] ?? localData['email'] ?? 'User',
            'email': localData['email'],
            'role': localData['role'],
          };
        });
      }
    } catch (e) {
      print("Error fetching profile: $e");
      // Fallback to local data
      final prefs = await SharedPreferences.getInstance();
      final userDataString = prefs.getString('userData');
      if (userDataString != null) {
        final data = json.decode(userDataString);
        setState(() {
          _userData = {
            'id': data['id'],
            'name': data['username'] ?? data['email'] ?? 'User',
            'email': data['email'],
            'role': data['role'],
          };
        });
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Update profile (admin only)
  Future<void> _updateProfile(String name, String email) async {
    if (!_isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Only admin can update profiles"),
            backgroundColor: Colors.red),
      );
      return;
    }

    try {
      await ApiClient.put("/users/${_userData['id']}", {
        "username": name,
        "email": email,
      });

      // Update local SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final existingUser = jsonDecode(prefs.getString('userData') ?? '{}');
      existingUser['username'] = name;
      existingUser['email'] = email;
      // For admin, also update name display
      existingUser['name'] = name;
      await prefs.setString('userData', jsonEncode(existingUser));

      setState(() {
        _userData['name'] = name;
        _userData['email'] = email;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Profile updated successfully"),
              backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      print("Update error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(e.toString().contains("already exists")
                  ? "Email or username already taken"
                  : "Update failed"),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  // Change password (self-service)
  Future<void> _changePassword(
      String currentPassword, String newPassword) async {
    if (newPassword.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("New password must be at least 6 characters"),
            backgroundColor: Colors.red),
      );
      return;
    }

    try {
      await ApiClient.put("/users/${_userData['id']}/change-password", {
        "currentPassword": currentPassword,
        "newPassword": newPassword,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Password changed successfully"),
              backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      print("Password error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(e.toString().contains("incorrect")
                  ? "Current password is incorrect"
                  : "Server error"),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showEditProfileDialog() {
    final nameController = TextEditingController(text: _userData['name']);
    final emailController = TextEditingController(text: _userData['email']);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: "Full Name"),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailController,
              decoration: const InputDecoration(labelText: "Email"),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _updateProfile(
                  nameController.text.trim(), emailController.text.trim());
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog() {
    final currentController = TextEditingController();
    final newController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentController,
              obscureText: true,
              decoration: const InputDecoration(labelText: "Current Password"),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newController,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: "New Password (min 6 chars)"),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _changePassword(
                  currentController.text.trim(), newController.text.trim());
            },
            child: const Text("Update"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Header (unchanged)
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF14532D), Color(0xFF166534)]),
                    borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(20)),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.12),
                          blurRadius: 6,
                          offset: const Offset(0, 3))
                    ],
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 44, 20, 24),
                  child: Row(
                    children: [
                      IconButton(
                          onPressed: () => context.pop(),
                          icon: const Icon(Icons.arrow_back,
                              color: Colors.white)),
                      const SizedBox(width: 12),
                      const Text('My Profile',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        // Avatar
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: const Color(0xFF166534),
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(
                                color: const Color(0xFF22C55E), width: 3),
                          ),
                          child: Center(
                            child: Text(
                              (_userData['name'] ?? "").isNotEmpty
                                  ? _userData['name']
                                      .substring(0, 2)
                                      .toUpperCase()
                                  : "NA",
                              style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildInfoItem(
                            icon: Icons.person_outline,
                            label: "Full Name",
                            value: _userData['name']),
                        const SizedBox(height: 16),
                        _buildInfoItem(
                            icon: Icons.email_outlined,
                            label: "Email Address",
                            value: _userData['email']),
                        const SizedBox(height: 16),
                        _buildInfoItem(
                            icon: Icons.work_outline,
                            label: "Role",
                            value: _userData['role'],
                            valueColor: const Color(0xFF166534)),
                        const SizedBox(height: 30),
                        // Only show edit button if admin
                        if (_isAdmin) ...[
                          _buildActionButton(
                              icon: Icons.edit_outlined,
                              label: "Edit Profile",
                              onTap: _showEditProfileDialog),
                          const SizedBox(height: 12),
                        ],
                        // Password change is self-service (always visible)
                        _buildActionButton(
                            icon: Icons.lock_outline,
                            label: "Change Password",
                            onTap: _showChangePasswordDialog),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildInfoItem(
      {required IconData icon,
      required String label,
      required String value,
      Color valueColor = const Color(0xFF1E293B)}) {
    return Row(
      children: [
        Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
              const SizedBox(height: 4),
              Text(value,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: valueColor)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton(
      {required IconData icon,
      required String label,
      required VoidCallback onTap}) {
    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E5E4))),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF166534)),
              const SizedBox(width: 16),
              Expanded(
                  child: Text(label,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600))),
              const Icon(Icons.arrow_forward_ios, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
