import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../utils/constants.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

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
          "Privacy Policy",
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

              _SectionTitle("1. Introduction"),
              _SectionText(
                  "Dairy Farming Management System (DFMS) is a licensed digital farm management platform designed to assist farm owners in managing livestock records, health monitoring, vaccination schedules, milk production, inventory, and operational data. "
                  "By accessing or using this application, you agree to the practices described in this Privacy Policy."),

              _SectionTitle("2. Information We Collect"),
              _SectionText(
                  "We may collect business-related information including farm name, contact details, email address, website, livestock data, vaccination records, health records, milk production data, inventory records, and system usage logs."),

              _SectionTitle("3. How We Use Information"),
              _SectionText(
                  "Information collected is used to operate the platform, maintain farm records, manage user accounts, validate licenses, improve system performance, provide technical support, and comply with legal requirements."),

              _SectionTitle("4. Data Ownership"),
              _SectionText(
                  "All farm and livestock data entered into DFMS remains the sole property of the respective farm or business. DFMS acts only as a data processor and does not claim ownership of user data."),

              _SectionTitle("5. Data Storage & Security"),
              _SectionText(
                  "Data is stored on secure cloud infrastructure with appropriate technical safeguards including encrypted communication, authentication mechanisms, and restricted access controls. "
                  "While reasonable security measures are implemented, no digital system can guarantee absolute security."),

              _SectionTitle("6. Multi-Tenant Architecture"),
              _SectionText(
                  "DFMS operates under a multi-tenant model. Each licensed farm’s data is logically isolated to prevent unauthorized access between different clients."),

              _SectionTitle("7. Data Sharing"),
              _SectionText(
                  "We do not sell or rent user data. Information may be shared only with authorized users within the same farm, trusted cloud service providers, payment processors, or where required by law."),

              _SectionTitle("8. Third-Party Services"),
              _SectionText(
                  "The application may integrate with third-party services such as cloud hosting providers and payment gateways. We are not responsible for the privacy practices of such third-party services."),

              _SectionTitle("9. Data Retention"),
              _SectionText(
                  "Data is retained as long as the license remains active or as required by applicable law. Upon termination of service, data may be deleted after a reasonable retention period."),

              _SectionTitle("10. User Responsibilities"),
              _SectionText(
                  "Users are responsible for safeguarding login credentials and ensuring the accuracy of information entered into the system."),

              _SectionTitle("11. Data Breach Notification"),
              _SectionText(
                  "In the event of a confirmed data breach affecting user data, reasonable efforts will be made to notify affected users within an appropriate time frame."),

              _SectionTitle("12. Limitation of Liability"),
              _SectionText(
                  "DFMS is a management tool and does not provide veterinary, medical, financial, or legal advice. Users are solely responsible for all decisions related to livestock management and business operations."),

              _SectionTitle("13. Governing Law"),
              _SectionText(
                  "This Privacy Policy shall be governed by and construed in accordance with the laws of India."),

              _SectionTitle("14. Changes to This Policy"),
              _SectionText(
                  "We reserve the right to modify this Privacy Policy at any time. Continued use of the application after changes are made constitutes acceptance of the updated policy."),

              _SectionTitle("15. Contact Information"),
              _SectionText(
                  "For privacy-related inquiries, contact:\n\n"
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
      padding: EdgeInsets.only(top: 16, bottom: 6),
      child: Text(
        title,
        style: TextStyle(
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
      style: TextStyle(
        fontSize: 13,
        height: 1.6,
        color: Color(0xFF374151),
      ),
    );
  }
}