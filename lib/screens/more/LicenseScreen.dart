// lib/screens/more/LicenseScreen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../utils/constants.dart';
class LicenseScreen extends StatelessWidget {
  const LicenseScreen({super.key});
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
          "License Information",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFF3F4F6)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Dairy Farming Management System (DFMS)",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 8),
              Text(
                "License Agreement",
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF6B7280),
                ),
              ),
              SizedBox(height: 20),
              _SectionTitle("1. License Grant"),
              _SectionText(
                  "DFMS is licensed, not sold. Impacgo Solutions Pvt Ltd grants the user a limited, non-exclusive, non-transferable, revocable license to use the application strictly for internal farm business operations."),
              _SectionTitle("2. Ownership"),
              _SectionText(
                  "All intellectual property rights, including software, design, code, branding, and system architecture remain the sole property of Impacgo Solutions Pvt Ltd."),
              _SectionTitle("3. Permitted Use"),
              _SectionText( 
                  "The license permits use of DFMS solely for managing livestock records, farm operations, inventory, and related business activities."),
              _SectionTitle("4. Restrictions"),
              _SectionText("Users shall not:\n"
                  "- Resell or redistribute the software\n"
                  "- Sublicense or transfer access\n"
                  "- Reverse engineer, decompile, or modify the system\n"
                  "- Attempt unauthorized access to other tenants’ data\n"
                  "- Use the system for unlawful activities"),
              _SectionTitle("5. Subscription & Renewal"),
              _SectionText(
                  "Access to DFMS may require an active subscription or license fee. Failure to renew may result in suspension or termination of services."),
              _SectionTitle("6. Data Ownership"),
              _SectionText(
                  "All farm data entered into DFMS remains the property of the respective farm or business. Impacgo Solutions Pvt Ltd does not claim ownership of user-generated data."),
              _SectionTitle("7. Termination"),
              _SectionText(
                  "This license may be terminated if the user violates these terms, engages in fraudulent activity, or fails to maintain an active license subscription."),
              _SectionTitle("8. Limitation of Liability"),
              _SectionText(
                  "DFMS is a management tool and does not provide veterinary, financial, or legal advice. Impacgo Solutions Pvt Ltd shall not be liable for livestock loss, business loss, data loss, or operational decisions made by users."),
              _SectionTitle("9. Governing Law"),
              _SectionText(
                  "This License Agreement shall be governed by the laws of India."),
              SizedBox(height: 20),
              Text(
                "© 2026 Impacgo Solutions Pvt Ltd.\nAll rights reserved.",
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
class _SectionText extends StatelessWidget {
  final String text;
  const _SectionText(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        height: 1.6,
        color: Color(0xFF374151),
      ),
    );
  }
}

