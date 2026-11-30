import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../controllers/staff_controller.dart';
import 'package:calviq/utils/app_theme.dart';

class AddStaffScreen extends StatefulWidget {
  const AddStaffScreen({super.key});

  @override
  State<AddStaffScreen> createState() => _AddStaffScreenState();
}

class _AddStaffScreenState extends State<AddStaffScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSaving = false;
  String? _errorMessage;
  String _selectedRole = 'staff';

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ================================
  // CLEAR FORM — resets ALL fields
  // ================================
  void _clearForm() {
    _formKey.currentState?.reset();
    setState(() {
      _selectedRole = 'staff';
      _errorMessage = null;
      _obscurePassword = true;
      _obscureConfirmPassword = true;
    });
    _emailController.clear();
    _usernameController.clear();
    _passwordController.clear();
    _confirmPasswordController.clear();
  }

  Future<void> _saveStaffMember() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await StaffController.createStaff(
        email: _emailController.text.trim(),
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        role: _selectedRole,
      );

      if (mounted) {
        _clearForm(); // ← Clear immediately on success
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('User added successfully'),
          backgroundColor: Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ));
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(
          () => _errorMessage = e.toString().replaceAll('Exception: ', ''));
    } finally {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.surfaceColor,
      appBar: AppBar(
        title: Text('Add User',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.textPrimary)),
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
            icon: Icon(Icons.arrow_back, color: context.textPrimary),
            onPressed: () => context.pop()),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.neutralBgColor),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2))
                  ]),
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                        color: const Color(0xFF7C3AED).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(32)),
                    child: const Icon(Icons.person_add,
                        size: 32, color: Color(0xFF7C3AED))),
                const SizedBox(height: 12),
                Text('Add New User',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary)),
                const SizedBox(height: 4),
                Text('Enter details for new user',
                    style: TextStyle(fontSize: 14, color: context.textSecondary),
                    textAlign: TextAlign.center),
              ]),
            ),
            const SizedBox(height: 20),
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: context.errorBgColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: context.errorBorderColor)),
                child: Row(children: [
                  const Icon(Icons.error_outline,
                      color: Color(0xFFDC2626), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(_errorMessage!,
                          style: const TextStyle(
                              fontSize: 14, color: Color(0xFFDC2626)))),
                ]),
              ),
            Container(
              decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.neutralBgColor),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2))
                  ]),
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel('Email Address'),
                    _buildTextField(
                        controller: _emailController,
                        hint: 'staff@example.com',
                        keyboardType: TextInputType.emailAddress,
                        validator: (value) {
                          if (value == null || value.isEmpty)
                            return 'Please enter email address';
                          if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                              .hasMatch(value))
                            return 'Please enter a valid email';
                          return null;
                        }),
                    const SizedBox(height: 16),
                    _buildLabel('Username'),
                    _buildTextField(
                        controller: _usernameController,
                        hint: 'Enter username',
                        validator: (value) {
                          if (value == null || value.isEmpty)
                            return 'Please enter username';
                          if (value.length < 3)
                            return 'Username must be at least 3 characters';
                          return null;
                        }),
                    const SizedBox(height: 16),
                    _buildLabel('Role'),
                    DropdownButtonFormField<String>(
                      value: _selectedRole,
                      decoration: _inputDecoration('Select role'),
                      style: TextStyle(
                          fontSize: 14, color: context.textPrimary),
                      items: const [
                        DropdownMenuItem(value: 'staff', child: Text('Staff')),
                        DropdownMenuItem(value: 'admin', child: Text('Admin')),
                      ],
                      onChanged: (value) =>
                          setState(() => _selectedRole = value!),
                      validator: (value) => (value == null || value.isEmpty)
                          ? 'Please select a role'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    _buildLabel('Password'),
                    _buildTextField(
                        controller: _passwordController,
                        hint: 'Enter password',
                        obscureText: _obscurePassword,
                        suffixIcon: IconButton(
                            icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                                color: context.textSecondary,
                                size: 20),
                            onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword)),
                        validator: (value) {
                          if (value == null || value.isEmpty)
                            return 'Please enter password';
                          if (value.length < 6)
                            return 'Password must be at least 6 characters';
                          return null;
                        }),
                    const SizedBox(height: 16),
                    _buildLabel('Confirm Password'),
                    _buildTextField(
                        controller: _confirmPasswordController,
                        hint: 'Confirm password',
                        obscureText: _obscureConfirmPassword,
                        suffixIcon: IconButton(
                            icon: Icon(
                                _obscureConfirmPassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                                color: context.textSecondary,
                                size: 20),
                            onPressed: () => setState(() =>
                                _obscureConfirmPassword =
                                    !_obscureConfirmPassword)),
                        validator: (value) {
                          if (value == null || value.isEmpty)
                            return 'Please confirm password';
                          if (value != _passwordController.text)
                            return 'Passwords do not match';
                          return null;
                        }),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveStaffMember,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF7C3AED),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                            elevation: 0),
                        child: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Text('Save',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
      );

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF9CA3AF)),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFD1D5DB))),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFD1D5DB))),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF7C3AED), width: 2)),
        filled: true,
        fillColor: context.inputFillColor,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      );

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      decoration: _inputDecoration(hint).copyWith(suffixIcon: suffixIcon),
      style: TextStyle(fontSize: 14, color: context.textPrimary),
      validator: validator,
    );
  }
}
