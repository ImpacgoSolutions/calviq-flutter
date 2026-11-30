import 'package:flutter/material.dart';
import '../models/cow_model.dart';
import 'package:calviq/utils/app_theme.dart';

class CowCard extends StatelessWidget {
  final CowData cow;
  final VoidCallback? onTap;

  const CowCard({Key? key, required this.cow, this.onTap}) : super(key: key);

  // Helper to get responsive font size (mobile stays original, desktop slightly larger)
  double _responsiveFontSize(BuildContext context, double baseSize) {
    final width = MediaQuery.of(context).size.width;
    if (width > 800) return baseSize * 1.1;
    return baseSize;
  }

  // Helper to get responsive spacing (padding, margins)
  double _responsiveSpacing(BuildContext context, double baseSize) {
    final width = MediaQuery.of(context).size.width;
    if (width > 800) return baseSize * 1.2;
    return baseSize;
  }

  // Gradient Based on Breed
  LinearGradient _getBreedGradient(String breed) {
    switch (breed.toLowerCase()) {
      case 'holstein':
        return const LinearGradient(
          colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'jersey':
        return const LinearGradient(
          colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'gir':
        return const LinearGradient(
          colors: [Color(0xFF10B981), Color(0xFF047857)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'sahiwal':
        return const LinearGradient(
          colors: [Color(0xFFEF4444), Color(0xFFB91C1C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'hf':
        return const LinearGradient(
          colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      default:
        return const LinearGradient(
          colors: [Color(0xFF64748B), Color(0xFF334155)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
    }
  }

  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'lactating':
        return 'Lactating';
      case 'pregnant':
        return 'Pregnant';
      case 'dry':
        return 'Dry';
      case 'calf':
        return 'Calf';
      case 'sick':
        return 'Sick';
      default:
        return status;
    }
  }

  String _getTagProfileText() {
    final tag = cow.tagNumber;
    if (tag.isEmpty) return '#C';
    final trimmed = tag.trim();
    if (trimmed.length <= 3) {
      return '#${trimmed.toUpperCase()}';
    }
    return '#${trimmed.substring(trimmed.length - 2).toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final statusText = _getStatusText(cow.status);
    final tagProfileText = _getTagProfileText();
    final gradient = _getBreedGradient(cow.breed);

    final cardPadding = _responsiveSpacing(context, 16.0);
    final serialBoxSize = _responsiveSpacing(context, 48.0);
    final serialFontSize = _responsiveFontSize(context, 18.0);
    final tagFontSize = _responsiveFontSize(context, 16.0);
    const double breedFontSize = 12.0;
    const double statusFontSize = 10.0;
    const double iconSize = 12.0;
    const double detailFontSize = 11.0;

    return GestureDetector(
      onTap: onTap,
      child: Container(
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
        padding: EdgeInsets.all(cardPadding),
        child: Row(
          children: [
            // Gradient Serial Box
            Container(
              width: serialBoxSize,
              height: serialBoxSize,
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  tagProfileText,
                  style: TextStyle(
                    fontSize: serialFontSize,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            SizedBox(width: cardPadding),

            // Cow Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cow.tagNumber,
                    style: TextStyle(
                      fontSize: tagFontSize,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    cow.breed,
                    style: TextStyle(
                      fontSize: breedFontSize,
                      color: context.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: context.neutralBgColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      statusText,
                      style: const TextStyle(
                        fontSize: statusFontSize,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (cow.age != null) ...[
                        const Icon(
                          Icons.cake,
                          size: iconSize,
                          color: Color(0xFF94A3B8),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${cow.age} yrs',
                          style: TextStyle(
                            fontSize: detailFontSize,
                            color: context.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      const Icon(
                        Icons.water_drop,
                        size: iconSize,
                        color: Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${cow.lactationCount} lactation${cow.lactationCount != 1 ? 's' : ''}',
                        style: TextStyle(
                          fontSize: detailFontSize,
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Icon(
              Icons.chevron_right,
              size: 20,
              color: context.iconColor,
            ),
          ],
        ),
      ),
    );
  }
}
