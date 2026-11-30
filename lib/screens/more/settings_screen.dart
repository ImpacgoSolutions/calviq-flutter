import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../utils/app_theme.dart';
import '../../utils/global_farm_data.dart';
import '../../services/auth/api_client.dart';
import '../../services/event_bus.dart';
import '../../providers/theme_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notifications = true;
  bool _autoSync = true;

  // Farm Data
  String _farmName = '';
  String _location = '';
  String _contact = '';
  String _website = '';
  String _email = '';

  bool _loadingFarm = true;
  String _userId = "";

  static const List<Map<String, String>> _languages = [
    {'code': 'en', 'flag': '🇬🇧', 'name': 'English'},
    {'code': 'te', 'flag': '🇮🇳', 'name': 'తెలుగు'},
    {'code': 'hi', 'flag': '🇮🇳', 'name': 'हिन्दी'},
    {'code': 'mr', 'flag': '🇮🇳', 'name': 'मराठी'},
    {'code': 'ta', 'flag': '🇮🇳', 'name': 'தமிழ்'},
    {'code': 'kn', 'flag': '🇮🇳', 'name': 'ಕನ್ನಡ'},
    {'code': 'es', 'flag': '🇪🇸', 'name': 'Español'},
    {'code': 'fr', 'flag': '🇫🇷', 'name': 'Français'},
    {'code': 'de', 'flag': '🇩🇪', 'name': 'Deutsch'},
    {'code': 'pt', 'flag': '🇧🇷', 'name': 'Português'},
    {'code': 'nl', 'flag': '🇳🇱', 'name': 'Nederlands'},
    {'code': 'it', 'flag': '🇮🇹', 'name': 'Italiano'},
    {'code': 'ar', 'flag': '🇸🇦', 'name': 'العربية'},
    {'code': 'zh', 'flag': '🇨🇳', 'name': '中文'},
    {'code': 'tr', 'flag': '🇹🇷', 'name': 'Türkçe'},
    {'code': 'sw', 'flag': '🇰🇪', 'name': 'Kiswahili'},
  ];

  @override
  void initState() {
    super.initState();
    _loadUserId();
    _fetchFarmSettings();
    _loadNotificationPrefs();
  }

  Future<void> _loadNotificationPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _notifications = prefs.getBool('notifications_enabled') ?? true;
        _autoSync = prefs.getBool('auto_sync') ?? true;
      });
    }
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
      setState(() => _loadingFarm = false);
    }
  }

  Future<void> _updateFarmSettings() async {
    try {
      await ApiClient.put("/farm-settings", {
        "farm_name": _farmName,
        "location": _location,
        "contact": _contact,
        "website": _website,
        "email": _email,
      });
      EventBus().fire('farm_settings_updated');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('settings_farm_updated'.tr()),
            backgroundColor: const Color(0xFF16A34A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('settings_farm_update_failed'.tr()),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  Future<void> _changePassword(
      String currentPassword, String newPassword) async {
    if (_userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('settings_user_not_found'.tr()),
            backgroundColor: Colors.red),
      );
      return;
    }
    try {
      await ApiClient.put("/users/$_userId/change-password", {
        "currentPassword": currentPassword,
        "newPassword": newPassword,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('settings_password_changed'.tr()),
            backgroundColor: const Color(0xFF16A34A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().contains("Incorrect")
                ? 'settings_incorrect_password'.tr()
                : 'settings_server_error'.tr()),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  void _showChangePasswordDialog() {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('settings_change_password'.tr()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentController,
              obscureText: true,
              decoration: InputDecoration(
                  labelText: 'settings_current_password'.tr()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newController,
              obscureText: true,
              decoration:
                  InputDecoration(labelText: 'settings_new_password'.tr()),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('common_cancel'.tr())),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _changePassword(
                  currentController.text.trim(), newController.text.trim());
            },
            child: Text('common_update'.tr()),
          ),
        ],
      ),
    );
  }

  void _editFarmDetails() {
    final nameCtrl = TextEditingController(text: _farmName);
    final locationCtrl = TextEditingController(text: _location);
    final contactCtrl = TextEditingController(text: _contact);
    final websiteCtrl = TextEditingController(text: _website);
    final emailCtrl = TextEditingController(text: _email);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('settings_edit_farm'.tr()),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                      labelText: 'settings_farm_name'.tr())),
              const SizedBox(height: 12),
              TextField(
                  controller: locationCtrl,
                  decoration: InputDecoration(
                      labelText: 'settings_location'.tr())),
              const SizedBox(height: 12),
              TextField(
                  controller: contactCtrl,
                  decoration: InputDecoration(
                      labelText: 'settings_contact'.tr())),
              const SizedBox(height: 12),
              TextField(
                  controller: websiteCtrl,
                  decoration: InputDecoration(
                      labelText: 'settings_website'.tr())),
              const SizedBox(height: 12),
              TextField(
                  controller: emailCtrl,
                  decoration:
                      InputDecoration(labelText: 'settings_email'.tr())),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('common_cancel'.tr())),
          ElevatedButton(
            onPressed: () async {
              setState(() {
                _farmName = nameCtrl.text;
                _location = locationCtrl.text;
                _contact = contactCtrl.text;
                _website = websiteCtrl.text;
                _email = emailCtrl.text;
              });
              Navigator.pop(ctx);
              await _updateFarmSettings();
            },
            child: Text('common_save'.tr()),
          ),
        ],
      ),
    );
  }

  void _showLanguagePicker() {
    final currentCode = context.locale.languageCode;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: context.borderColor,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'settings_select_language'.tr(),
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                itemCount: _languages.length,
                itemBuilder: (_, i) {
                  final lang = _languages[i];
                  final isSelected = lang['code'] == currentCode;
                  return ListTile(
                    leading: Text(lang['flag']!,
                        style: const TextStyle(fontSize: 26)),
                    title: Text(
                      lang['name']!,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: context.textPrimary),
                    ),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle,
                            color: Color(0xFF166534))
                        : null,
                    onTap: () async {
                      Navigator.pop(ctx);
                      await context.setLocale(Locale(lang['code']!));
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                'settings_language_restart_note'.tr()),
                            backgroundColor: const Color(0xFF16A34A),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = themeProvider.isDark;

    final currentLangCode = context.locale.languageCode;
    final currentLang = _languages.firstWhere(
        (l) => l['code'] == currentLangCode,
        orElse: () => _languages.first);

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('settings_title'.tr()),
      ),
      body: _loadingFarm
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── APP SETTINGS ────────────────────────────────
                  _buildCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeader('settings_app_section'.tr()),
                        const SizedBox(height: 16),
                        _buildToggleRow(
                          icon: Icons.notifications,
                          title: 'settings_notifications'.tr(),
                          subtitle: 'settings_notifications_subtitle'.tr(),
                          value: _notifications,
                          onChanged: (v) =>
                              setState(() => _notifications = v),
                        ),
                        _buildDivider(),
                        _buildToggleRow(
                          icon: Icons.sync,
                          title: 'settings_auto_sync'.tr(),
                          subtitle: 'settings_auto_sync_subtitle'.tr(),
                          value: _autoSync,
                          onChanged: (v) =>
                              setState(() => _autoSync = v),
                        ),
                        _buildDivider(),
                        // ── Dark Mode Toggle ──────────────────────
                        Row(
                          children: [
                            _iconBox(
                              isDark
                                  ? Icons.dark_mode
                                  : Icons.light_mode,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'settings_dark_mode'.tr(),
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: context.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'settings_dark_mode_subtitle'.tr(),
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: context.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: isDark,
                              onChanged: (v) async {
                                await themeProvider.setDark(v);
                              },
                              activeColor: const Color(0xFF166534),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── FARM SETTINGS ───────────────────────────────
                  _buildCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeader('settings_farm_section'.tr()),
                        const SizedBox(height: 16),
                        _buildInfoRow('settings_farm_name'.tr(), _farmName,
                            Icons.business),
                        const SizedBox(height: 16),
                        _buildInfoRow('settings_location'.tr(), _location,
                            Icons.location_on),
                        const SizedBox(height: 16),
                        _buildInfoRow(
                            'settings_contact'.tr(), _contact, Icons.phone),
                        const SizedBox(height: 16),
                        _buildInfoRow(
                            'settings_website'.tr(), _website, Icons.language),
                        const SizedBox(height: 16),
                        _buildInfoRow(
                            'settings_email'.tr(), _email, Icons.email),
                        Divider(height: 32, color: context.dividerColor),
                        InkWell(
                          onTap: _editFarmDetails,
                          borderRadius: BorderRadius.circular(8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.edit,
                                  size: 16, color: context.iconColor),
                              const SizedBox(width: 8),
                              Text(
                                'settings_edit_farm'.tr(),
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: context.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── LANGUAGE ────────────────────────────────────
                  _buildCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeader('settings_language_section'.tr()),
                        const SizedBox(height: 16),
                        InkWell(
                          onTap: _showLanguagePicker,
                          borderRadius: BorderRadius.circular(8),
                          child: Row(
                            children: [
                              _iconBox(Icons.translate),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'settings_language_title'.tr(),
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: context.textPrimary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'settings_language_subtitle'.tr(),
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: context.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${currentLang['flag']} ${currentLang['name']}',
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: context.textSecondary),
                              ),
                              const SizedBox(width: 8),
                              Icon(Icons.arrow_forward_ios,
                                  size: 16, color: context.textSecondary),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── ACCOUNT ─────────────────────────────────────
                  _buildCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeader('settings_account_section'.tr()),
                        const SizedBox(height: 16),
                        _buildAccountRow(
                            'settings_change_password'.tr(),
                            Icons.lock,
                            _showChangePasswordDialog),
                        const SizedBox(height: 16),
                        _buildAccountRow(
                            'settings_license'.tr(),
                            Icons.gavel,
                            () => context.push('/license')),
                        const SizedBox(height: 16),
                        _buildAccountRow(
                            'settings_privacy_policy'.tr(),
                            Icons.privacy_tip,
                            () => context.push('/privacy-policy')),
                        const SizedBox(height: 16),
                        _buildAccountRow(
                            'settings_terms'.tr(),
                            Icons.description,
                            () => context.push('/terms')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('notifications_enabled', _notifications);
                      await prefs.setBool('auto_sync', _autoSync);
                      if (mounted) context.pop();
                    },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(
                      'settings_save_changes'.tr(),
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  // ── UI helpers ────────────────────────────────────────────────────────────

  Widget _buildCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: context.isDark
            ? null
            : [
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

  Widget _sectionHeader(String text) {
    return Text(
      text,
      style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: context.textSecondary,
          letterSpacing: 0.8),
    );
  }

  Widget _buildDivider() =>
      Divider(height: 28, color: context.dividerColor);

  Widget _buildToggleRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        _iconBox(icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: TextStyle(
                      fontSize: 12, color: context.textSecondary)),
            ],
          ),
        ),
        Switch(
            value: value,
            onChanged: onChanged,
            activeColor: const Color(0xFF166534)),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Row(
      children: [
        _iconBox(icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 12, color: context.textSecondary)),
              const SizedBox(height: 2),
              Text(value,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAccountRow(
      String title, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          _iconBox(icon),
          const SizedBox(width: 12),
          Expanded(
              child: Text(title,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary))),
          Icon(Icons.arrow_forward_ios,
              size: 16, color: context.textSecondary),
        ],
      ),
    );
  }

  Widget _iconBox(IconData icon) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
          color: context.iconBoxColor,
          borderRadius: BorderRadius.circular(8)),
      child: Icon(icon, size: 20, color: context.iconColor),
    );
  }
}
