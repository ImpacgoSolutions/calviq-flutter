// lib/screens/more/about_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../utils/global_farm_data.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});


  @override
  Widget build(BuildContext context) {

    /// ✅ Dynamic values from Settings
    final String websiteUrl =
        globalFarmData['website'] ?? "https://www.impacgo.com";

    final String supportEmail =
        globalFarmData['email'] ?? "impacgodeveloper@gmail.com";

    final String supportPhone =
        globalFarmData['contact'] ?? "+919866323418";

    final String farmName =
        globalFarmData['farm_name'] ?? "Impacgo";

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'about_title'.tr(),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [

            /// APP LOGO
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: const Color(0xFF14532D),
                borderRadius: BorderRadius.circular(25),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Center(
                child: Text(
                  'CFMS',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            /// APP INFO
            Text(
              'CALVIQ',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'about_version'.tr(),
              style: TextStyle(
                fontSize: 14,
                color: context.textSecondary,
              ),
            ),

            const SizedBox(height: 24),

            /// DESCRIPTION
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.neutralBgColor),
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
                  Text(
                    'CALVIQ',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'about_description'.tr(),
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF475569),
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            /// FEATURES
            Container(
              padding: const EdgeInsets.all(16),

              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.neutralBgColor),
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
                  Text(
                    'about_key_features'.tr(),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildFeatureItem(context, 'about_feature_livestock'.tr(), Icons.pets),
                  _buildFeatureItem(context, 'about_feature_health'.tr(), Icons.medical_services),
                  _buildFeatureItem(context, 'about_feature_milk'.tr(), Icons.water_drop),
                  _buildFeatureItem(context, 'about_feature_inventory'.tr(), Icons.inventory),
                  _buildFeatureItem(context, 'about_feature_reports'.tr(), Icons.analytics),
                ],
              ),
            ),

            const SizedBox(height: 20),

            /// CONTACT & LINKS
            Container(
              padding: const EdgeInsets.all(16),

              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.neutralBgColor),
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

                  Text(
                    'about_contact'.tr(),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),

                  const SizedBox(height: 12),

                  _buildLinkItem(
                    context,
                    'about_website'.tr(),
                    websiteUrl,
                    Icons.language,
                    () => _launchUrl(websiteUrl),
                  ),

                  _buildLinkItem(
                    context,
                    'about_email'.tr(),
                    supportEmail,
                    Icons.email,
                    () => _launchEmail(supportEmail),
                  ),

                  _buildLinkItem(
                    context,
                    'about_phone'.tr(),
                    supportPhone,
                    Icons.phone,
                    () => _launchPhone(supportPhone),
                  ),

                  _buildLinkItem(
                    context,
                    'about_privacy'.tr(),
                    'about_view_policy'.tr(),
                    Icons.privacy_tip,
                    () => context.push('/privacy-policy'),
                  ),

                  _buildLinkItem(
                    context,
                    'about_terms'.tr(),
                    'about_view_terms'.tr(),
                    Icons.description,
                    () => context.push('/terms'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            Text(
              'about_copyright'.tr(args: [farmName]),
              style: TextStyle(
                fontSize: 12,
                color: context.textSecondary,
              ),
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  static Future<void> _launchUrl(String url) async {
    final Uri uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<void> _launchEmail(String email) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: {'subject': 'CFMS Support Request'},
    );

    await launchUrl(emailUri);
  }

  static Future<void> _launchPhone(String phone) async {
    final Uri phoneUri = Uri(
      scheme: 'tel',
      path: phone,
    );

    await launchUrl(phoneUri);
  }

  Widget _buildFeatureItem(BuildContext context, String text, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: context.successBorderColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: const Color(0xFF059669)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF475569),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkItem(
      BuildContext context, String title, String value, IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: context.iconBoxColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: context.iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios,
                  size: 14, color: context.iconColor),
            ],
          ),
        ),
      ),
    );
  }
}
