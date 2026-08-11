import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../utils/constants.dart';

class TermsConditionsScreen extends StatelessWidget {
  const TermsConditionsScreen({super.key});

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
          "Terms & Conditions",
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
                "Effective Date: 01 January 2026",
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF6B7280),
                ),
              ),
              SizedBox(height: 20),

              _SectionTitle("1. Acceptance of Terms"),
              _SectionText(
                  "By accessing or using DFMS, you agree to be bound by these Terms & Conditions. If you do not agree, you must discontinue use of the application."),

              _SectionTitle("2. License Grant"),
              _SectionText(
                  "DFMS grants you a limited, non-exclusive, non-transferable, revocable license to use the application strictly for farm management purposes. The license is subject to payment of applicable subscription or license fees."),

              _SectionTitle("3. Account Responsibility"),
              _SectionText(
                  "You are responsible for maintaining the confidentiality of your login credentials and for all activities conducted under your account."),

              _SectionTitle("4. Acceptable Use"),
              _SectionText(
                  "Users shall not misuse the platform, attempt unauthorized access, reverse engineer the system, disrupt services, or use the application for unlawful activities."),

              _SectionTitle("5. Subscription & Payments"),
              _SectionText(
                  "Access to certain features may require payment of subscription or license fees. Failure to renew a license may result in suspension or termination of access."),

              _SectionTitle("6. Data Ownership"),
              _SectionText(
                  "All farm and livestock data remains the property of the respective farm or business. DFMS does not claim ownership of user data."),

              _SectionTitle("7. Service Availability"),
              _SectionText(
                  "While we strive to ensure uninterrupted access, DFMS does not guarantee continuous, error-free, or secure service. Maintenance or unforeseen technical issues may result in temporary service interruptions."),

              _SectionTitle("8. Limitation of Liability"),
              _SectionText(
                  "DFMS is a management tool and does not provide veterinary, medical, financial, or legal advice. We shall not be liable for livestock loss, financial loss, operational decisions, or damages arising from use of the application."),

              _SectionTitle("9. Termination"),
              _SectionText(
                  "We reserve the right to suspend or terminate accounts in cases of license expiration, violation of these Terms, fraudulent activity, or misuse of the platform."),

              _SectionTitle("10. Modifications"),
              _SectionText(
                  "We may update these Terms & Conditions at any time. Continued use of the application after modifications constitutes acceptance of the updated terms."),

              _SectionTitle("11. Governing Law"),
              _SectionText(
                  "These Terms & Conditions shall be governed by and interpreted in accordance with the laws of India."),

              _SectionTitle("12. Contact Information"),
              _SectionText(
                  "For legal or contractual inquiries:\n\n"
                  "Email: impacgodeveloper@gmail.com\n"
                  "Phone: +91 98663 23418"),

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