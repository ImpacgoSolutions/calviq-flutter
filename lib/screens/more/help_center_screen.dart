// lib/screens/more/help_center_screen.dart

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/constants.dart';
import '../../utils/global_farm_data.dart';

class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  final List<_FAQItem> _allFaqs = [
    _FAQItem(
      'How to add a new cow?',
      'Go to Block → Select Block → Tap Add Animal → Enter details → Save.',
    ),
    _FAQItem(
      'How to log milk production?',
      'From Dashboard tap "Log Milk" or open Cow Profile → Milk Tab → Add Record.',
    ),
    _FAQItem(
      'How to record health issues?',
      'Open Cow Profile → Health Tab → Add Health Record.',
    ),
    _FAQItem(
      'How to move cow to another block?',
      'Open Cow Profile → More Options → Move to Different Block.',
    ),
    _FAQItem(
      'How to edit farm details?',
      'Go to Settings → Farm Settings → Edit Farm Details → Save Changes.',
    ),
    _FAQItem(
      'Why is dashboard not updating?',
      'Pull down to refresh or tap the refresh icon on the top right.',
    ),
  ];

  List<_FAQItem> get _filteredFaqs {
    if (_searchQuery.isEmpty) return _allFaqs;

    return _allFaqs.where((faq) {
      return faq.question.toLowerCase().contains(_searchQuery) ||
          faq.answer.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {

    final String supportEmail =
        globalFarmData['email'] ?? "impacgodeveloper@gmail.com";

    final String supportPhone =
        globalFarmData['contact'] ?? "+919866323418";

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
          'Help Center',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [

            /// SEARCH BAR
            Container(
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
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Icon(Icons.search,
                        color: Color(0xFF9CA3AF), size: 20),
                    const SizedBox(width: 12),

                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          setState(() {
                            _searchQuery = value.toLowerCase();
                          });
                        },
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Search for help...',
                          hintStyle:
                              TextStyle(color: Color(0xFF9CA3AF)),
                        ),
                      ),
                    ),

                    if (_searchQuery.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = "";
                          });
                        },
                        child: const Icon(Icons.close,
                            size: 18, color: Color(0xFF9CA3AF)),
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            /// FAQ SECTION
            Container(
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

              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    const Row(
                      children: [
                        Icon(Icons.help_outline,
                            color: Color(0xFF4F46E5), size: 24),
                        SizedBox(width: 12),
                        Text(
                          'Frequently Asked Questions',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    if (_filteredFaqs.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: Text(
                            'No results found',
                            style: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                      )
                    else
                      ..._filteredFaqs.map((faq) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: const Color(0xFFE2E8F0)),
                          ),
                          child: ExpansionTile(
                            title: Text(
                              faq.question,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                child: Text(
                                  faq.answer,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            /// CONTACT SUPPORT
            _buildContactSection(supportEmail, supportPhone),

          ],
        ),
      ),
    );
  }

  Widget _buildContactSection(String email, String phone) {
    return Container(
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

      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            const Text(
              'NEED MORE HELP?',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF6B7280),
                letterSpacing: 0.5,
              ),
            ),

            const SizedBox(height: 16),

            _buildContactItem(
              'Email Support',
              email,
              Icons.email,
              () => _launchEmail(email),
            ),

            const SizedBox(height: 16),

            _buildContactItem(
              'Call Us',
              phone,
              Icons.phone,
              () => _launchPhone(phone),
            ),
          ],
        ),
      ),
    );
  }

static Future<void> _launchEmail(String email) async {

  final Uri emailUri = Uri(
    scheme: 'mailto',
    path: email,
    queryParameters: {'subject': 'DFMS Support Request'},
  );

  if (await canLaunchUrl(emailUri)) {
    await launchUrl(emailUri);
  }

}

static Future<void> _launchPhone(String phone) async {

  final Uri phoneUri = Uri(
    scheme: 'tel',
    path: phone,
  );

  if (await canLaunchUrl(phoneUri)) {
    await launchUrl(phoneUri);
  }

}

  Widget _buildContactItem(
      String title, String subtitle, IconData icon, VoidCallback onTap) {

    return Material(
      color: Colors.transparent,

      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),

        child: Padding(
          padding: const EdgeInsets.all(12),

          child: Row(
            children: [

              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E7FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon,
                    size: 20, color: const Color(0xFF4F46E5)),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B),
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(Icons.arrow_forward_ios,
                  size: 16, color: Color(0xFF9CA3AF)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FAQItem {
  final String question;
  final String answer;

  _FAQItem(this.question, this.answer);
}