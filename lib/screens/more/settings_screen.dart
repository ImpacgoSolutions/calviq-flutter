import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../utils/constants.dart';
import '../../utils/global_farm_data.dart';
import '../../services/auth/api_client.dart';
import '../../services/event_bus.dart'; // <-- ADDED
 
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
 
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}
 
class _SettingsScreenState extends State<SettingsScreen> {
  bool _notifications = true;
  bool _autoSync = true;
 
  // Farm Data
  String _farmName = "CFMS";
  String _location = "VIP Road, Siripuram, Vishakapatnam";
  String _contact = "+919866323418";
  String _website = "https://www.impacgo.com";
  String _email = "impacgodeveloper@gmail.com";
 
  bool _loadingFarm = true;
  String _userId = "";
 
  @override
  void initState() {
    super.initState();
    _loadUserId();
    _fetchFarmSettings();
  }
 
  Future<void> _loadUserId() async {
    final prefs = await SharedPreferences.getInstance();
    final userDataString = prefs.getString('userData');
    if (userDataString != null) {
      final data = jsonDecode(userDataString);
      setState(() {
        _userId = data['id'] ?? "";
      });
    }
  }
 
  Future<void> _fetchFarmSettings() async {
    try {
      final data = await ApiClient.get("/farm-settings");
      print("📥 Farm settings response: $data");
 
      if (data != null) {
        setState(() {
          _farmName = data['farm_name'] ?? _farmName;
          _location = data['location'] ?? _location;
          _contact = data['contact'] ?? _contact;
          _website = data['website'] ?? _website;
          _email = data['email'] ?? _email;
          _loadingFarm = false;
        });
 
        globalFarmData['farm_name'] = _farmName;
        globalFarmData['location'] = _location;
        globalFarmData['contact'] = _contact;
        globalFarmData['website'] = _website;
        globalFarmData['email'] = _email;
      } else {
        setState(() => _loadingFarm = false);
      }
    } catch (e) {
      print("❌ Fetch farm settings error: $e");
      setState(() => _loadingFarm = false);
    }
  }
 
  Future<void> _updateFarmSettings() async {
    try {
      final data = await ApiClient.put("/farm-settings", {
        "farm_name": _farmName,
        "location": _location,
        "contact": _contact,
        "website": _website,
        "email": _email,
      });
 
      print("✅ Update response: $data");
 
      // 🔔 FIRE EVENT to notify dashboard
      EventBus().fire('farm_settings_updated'); // <-- ADDED
 
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Farm details updated successfully"),
            backgroundColor: Color(0xFF16A34A),
          ),
        );
      }
    } catch (e) {
      print("❌ Update error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Update failed. Please try again."),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      }
    }
  }
 
  Future<void> _changePassword(
      String currentPassword, String newPassword) async {
    if (_userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("User not found"), backgroundColor: Colors.red),
      );
      return;
    }
 
    try {
      await ApiClient.put("/users/$_userId/change-password", {
        "currentPassword": currentPassword,
        "newPassword": newPassword,
      });
 
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Password changed successfully"),
          backgroundColor: Color(0xFF16A34A),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().contains("Incorrect")
              ? "Incorrect password"
              : "Server error"),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }
 
  void _showChangePasswordDialog() {
    final currentController = TextEditingController();
    final newController = TextEditingController();
 
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Change Password"),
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
              decoration: const InputDecoration(labelText: "New Password"),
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
 
  void _editFarmDetails() {
    final nameController = TextEditingController(text: _farmName);
    final locationController = TextEditingController(text: _location);
    final contactController = TextEditingController(text: _contact);
    final websiteController = TextEditingController(text: _website);
    final emailController = TextEditingController(text: _email);
 
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Farm Details'),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: "Farm Name")),
              const SizedBox(height: 12),
              TextField(
                  controller: locationController,
                  decoration: const InputDecoration(labelText: "Location")),
              const SizedBox(height: 12),
              TextField(
                  controller: contactController,
                  decoration: const InputDecoration(labelText: "Contact")),
              const SizedBox(height: 12),
              TextField(
                  controller: websiteController,
                  decoration: const InputDecoration(labelText: "Website")),
              const SizedBox(height: 12),
              TextField(
                  controller: emailController,
                  decoration: const InputDecoration(labelText: "Email")),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              setState(() {
                _farmName = nameController.text;
                _location = locationController.text;
                _contact = contactController.text;
                _website = websiteController.text;
                _email = emailController.text;
              });
              Navigator.pop(context);
              await _updateFarmSettings();
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }
 
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Settings',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1E293B)),
        ),
      ),
      body: _loadingFarm
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildContainer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('APP SETTINGS',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF6B7280),
                                letterSpacing: 0.5)),
                        const SizedBox(height: 16),
                        _buildSettingItem(
                            'Notifications',
                            'Receive app notifications',
                            Icons.notifications,
                            _notifications,
                            (value) => setState(() => _notifications = value)),
                        const Divider(height: 32),
                        _buildSettingItem(
                            'Auto Sync',
                            'Sync data automatically',
                            Icons.sync,
                            _autoSync,
                            (value) => setState(() => _autoSync = value)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildContainer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('FARM SETTINGS',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF6B7280),
                                letterSpacing: 0.5)),
                        const SizedBox(height: 16),
                        _buildInfoItem('Farm Name', _farmName, Icons.business),
                        const SizedBox(height: 16),
                        _buildInfoItem(
                            'Location', _location, Icons.location_on),
                        const SizedBox(height: 16),
                        _buildInfoItem('Contact', _contact, Icons.phone),
                        const SizedBox(height: 16),
                        _buildInfoItem('Website', _website, Icons.language),
                        const SizedBox(height: 16),
                        _buildInfoItem('Email', _email, Icons.email),
                        const Divider(height: 32),
                        InkWell(
                          onTap: _editFarmDetails,
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.edit, size: 16),
                              SizedBox(width: 8),
                              Text('Edit Farm Details',
                                  style: TextStyle(fontWeight: FontWeight.w600))
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildContainer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('ACCOUNT',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF6B7280),
                                letterSpacing: 0.5)),
                        const SizedBox(height: 16),
                        _buildAccountItem("Change Password", Icons.lock,
                            _showChangePasswordDialog),
                        const SizedBox(height: 16),
                        _buildAccountItem("License Information", Icons.gavel,
                            () => context.push('/license')),
                        const SizedBox(height: 16),
                        _buildAccountItem("Privacy Policy", Icons.privacy_tip,
                            () => context.push('/privacy-policy')),
                        const SizedBox(height: 16),
                        _buildAccountItem("Terms & Conditions",
                            Icons.description, () => context.push('/terms')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => context.pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF57534E),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Save Changes',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.white)),
                  ),
                ],
              ),
            ),
    );
  }
 
  // -------------------- UI Helpers (unchanged) --------------------
  Widget _buildContainer({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF3F4F6)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2))
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }
 
  Widget _buildSettingItem(String title, String subtitle, IconData icon,
      bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        _iconBox(icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
            ],
          ),
        ),
        Switch(
            value: value,
            onChanged: onChanged,
            activeColor: const Color(0xFF57534E)),
      ],
    );
  }
 
  Widget _buildInfoItem(String title, String value, IconData icon) {
    return Row(
      children: [
        _iconBox(icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
              const SizedBox(height: 2),
              Text(value,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }
 
  Widget _buildAccountItem(String title, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          _iconBox(icon),
          const SizedBox(width: 12),
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600))),
          const Icon(Icons.arrow_forward_ios,
              size: 16, color: Color(0xFF9CA3AF)),
        ],
      ),
    );
  }
 
  Widget _iconBox(IconData icon) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
          color: const Color(0xFFF5F5F4),
          borderRadius: BorderRadius.circular(8)),
      child: Icon(icon, size: 20, color: const Color(0xFF57534E)),
    );
  }
}
 
 