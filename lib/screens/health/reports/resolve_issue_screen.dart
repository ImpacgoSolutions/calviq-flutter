import 'package:dfms/services/auth/api_client.dart';
import 'package:dfms/utils/constants.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
//import '../../services/auth/api_client.dart';
//import '../../utils/constants.dart';

class ResolveIssueScreen extends StatefulWidget {
  final String issueId;
  final String cowTag;
  final String issueType;

  const ResolveIssueScreen({
    super.key,
    required this.issueId,
    required this.cowTag,
    required this.issueType,
  });

  @override
  State<ResolveIssueScreen> createState() => _ResolveIssueScreenState();
}

class _ResolveIssueScreenState extends State<ResolveIssueScreen> {
  final _formKey = GlobalKey<FormState>();
  final _resolutionController = TextEditingController();
  final _resolvedByController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _resolutionController.dispose();
    _resolvedByController.dispose();
    super.dispose();
  }

  Future<void> _submitResolution() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);

    try {
      final response = await ApiClient.patch(
        "/healthissue/${widget.issueId}/resolve",
        {
          'resolution': _resolutionController.text.trim(),
          'resolvedBy': _resolvedByController.text.trim(),
        },
      );

      setState(() => _submitting = false);

      if (response != null) {
        if (!mounted) return;
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(35),
                  ),
                  child: const Icon(Icons.check,
                      color: Color(0xFF16A34A), size: 36),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Issue Resolved!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Issue for ${widget.cowTag} has been marked as resolved.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Color(0xFF6B7280)),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  context.pop(true); // return true = refresh list
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  minimumSize: const Size(double.infinity, 48),
                ),
                child: const Text('OK', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      setState(() => _submitting = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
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
          'Resolve Issue',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Issue Info Banner
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        color: Color(0xFFF97316), size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Animal: ${widget.cowTag}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827),
                            ),
                          ),
                          Text(
                            'Issue Type: ${widget.issueType}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Resolved By Card
              _buildCard(
                icon: Icons.person,
                title: 'Resolved By',
                child: TextFormField(
                  controller: _resolvedByController,
                  decoration: _inputDecoration('e.g., Dr. John Smith, Farm Manager'),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Please enter who resolved this' : null,
                ),
              ),
              const SizedBox(height: 20),

              // Resolution Card
              _buildCard(
                icon: Icons.medical_services,
                title: 'Resolution Details',
                child: TextFormField(
                  controller: _resolutionController,
                  maxLines: 4,
                  decoration: _inputDecoration(
                      'Describe what was done to resolve the issue, treatment outcome, follow-up actions...'),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Please describe the resolution' : null,
                ),
              ),
              const SizedBox(height: 24),

              // Submit Button
              SizedBox(
                height: 50,
                child: _submitting
                    ? const Center(
                        child: CircularProgressIndicator(
                            color: Color(0xFF10B981)))
                    : ElevatedButton(
                        onPressed: _submitResolution,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'MARK AS RESOLVED',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6))),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 20, color: const Color(0xFF10B981)),
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF10B981)),
      ),
    );
  }
}