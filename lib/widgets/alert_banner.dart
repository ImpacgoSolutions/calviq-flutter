// import 'package:flutter/material.dart';
// import '../utils/constants.dart';

// enum AlertType { warning, info, success, error }

// class AlertBanner extends StatelessWidget {
//   final AlertType type;
//   final String title;
//   final String message;
//   final VoidCallback? onDismiss;

//   const AlertBanner({
//     Key? key,
//     required this.type,
//     required this.title,
//     required this.message,
//     this.onDismiss,
//   }) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     final style = _getStyle(type);

//     return Container(
//       margin: const EdgeInsets.only(bottom: 12),
//       decoration: BoxDecoration(
//         color: style.backgroundColor,
//         borderRadius: BorderRadius.circular(8),
//         border: Border.all(color: style.borderColor, width: 1),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.05),
//             blurRadius: 2,
//             offset: const Offset(0, 1),
//           ),
//         ],
//       ),
//       child: Padding(
//         padding: const EdgeInsets.all(16),
//         child: Row(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Icon(
//               style.icon,
//               size: 20,
//               color: style.iconColor,
//             ),
//             const SizedBox(width: 12),
//             Expanded(
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     title,
//                     style: TextStyle(
//                       fontSize: 14,
//                       fontWeight: FontWeight.w700,
//                       color: style.textColor,
//                     ),
//                   ),
//                   const SizedBox(height: 4),
//                   Text(
//                     message,
//                     style: TextStyle(
//                       fontSize: 12,
//                       color: style.textColor.withOpacity(0.9),
//                       height: 1.4,
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//             if (onDismiss != null)
//               IconButton(
//                 onPressed: onDismiss,
//                 icon: Icon(
//                   Icons.close,
//                   size: 16,
//                   color: style.textColor.withOpacity(0.5),
//                 ),
//                 padding: EdgeInsets.zero,
//                 constraints: const BoxConstraints(),
//                 splashRadius: 16,
//               ),
//           ],
//         ),
//       ),
//     );
//   }

//   _AlertStyle _getStyle(AlertType type) {
//     switch (type) {
//       case AlertType.warning:
//         return _AlertStyle(
//           backgroundColor: const Color(0xFFFEF3C7),
//           borderColor: const Color(0xFFFDE68A),
//           textColor: const Color(0xFF92400E),
//           iconColor: const Color(0xFFD97706),
//           icon: Icons.warning,
//         );
//       case AlertType.info:
//         return _AlertStyle(
//           backgroundColor: const Color(0xFFE0F2FE),
//           borderColor: const Color(0xFFBAE6FD),
//           textColor: const Color(0xFF0C4A6E),
//           iconColor: const Color(0xFF0284C7),
//           icon: Icons.info,
//         );
//       case AlertType.success:
//         return _AlertStyle(
//           backgroundColor: const Color(0xFFDCFCE7),
//           borderColor: const Color(0xFFBBF7D0),
//           textColor: const Color(0xFF14532D),
//           iconColor: const Color(0xFF16A34A),
//           icon: Icons.check_circle,
//         );
//       case AlertType.error:
//         return _AlertStyle(
//           backgroundColor: const Color(0xFFFEE2E2),
//           borderColor: const Color(0xFFFECACA),
//           textColor: const Color(0xFF7F1D1D),
//           iconColor: const Color(0xFFDC2626),
//           icon: Icons.error,
//         );
//     }
//   }
// }

// class _AlertStyle {
//   final Color backgroundColor;
//   final Color borderColor;
//   final Color textColor;
//   final Color iconColor;
//   final IconData icon;

//   const _AlertStyle({
//     required this.backgroundColor,
//     required this.borderColor,
//     required this.textColor,
//     required this.iconColor,
//     required this.icon,
//   });
// }
import 'package:flutter/material.dart';

enum AlertType { warning, info, success, error }

class AlertBanner extends StatelessWidget {
  final AlertType type;
  final String title;
  final String message;
  final VoidCallback? onDismiss;

  const AlertBanner({
    Key? key,
    required this.type,
    required this.title,
    required this.message,
    this.onDismiss,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final style = _getStyle(type);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: style.backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: style.borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              style.icon,
              size: 20,
              color: style.iconColor,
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
                      fontWeight: FontWeight.w700,
                      color: style.textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: 12,
                      color: style.textColor.withOpacity(0.9),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            if (onDismiss != null)
              IconButton(
                onPressed: onDismiss,
                icon: Icon(
                  Icons.close,
                  size: 16,
                  color: style.textColor.withOpacity(0.5),
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                splashRadius: 16,
              ),
          ],
        ),
      ),
    );
  }

  _AlertStyle _getStyle(AlertType type) {
    switch (type) {
      case AlertType.warning:
        return _AlertStyle(
          backgroundColor: const Color(0xFFFEF3C7),
          borderColor: const Color(0xFFFDE68A),
          textColor: const Color(0xFF92400E),
          iconColor: const Color(0xFFD97706),
          icon: Icons.warning,
        );
      case AlertType.info:
        return _AlertStyle(
          backgroundColor: const Color(0xFFE0F2FE),
          borderColor: const Color(0xFFBAE6FD),
          textColor: const Color(0xFF0C4A6E),
          iconColor: const Color(0xFF0284C7),
          icon: Icons.info,
        );
      case AlertType.success:
        return _AlertStyle(
          backgroundColor: const Color(0xFFDCFCE7),
          borderColor: const Color(0xFFBBF7D0),
          textColor: const Color(0xFF14532D),
          iconColor: const Color(0xFF16A34A),
          icon: Icons.check_circle,
        );
      case AlertType.error:
        return _AlertStyle(
          backgroundColor: const Color(0xFFFEE2E2),
          borderColor: const Color(0xFFFECACA),
          textColor: const Color(0xFF7F1D1D),
          iconColor: const Color(0xFFDC2626),
          icon: Icons.error,
        );
    }
  }
}

class _AlertStyle {
  final Color backgroundColor;
  final Color borderColor;
  final Color textColor;
  final Color iconColor;
  final IconData icon;

  const _AlertStyle({
    required this.backgroundColor,
    required this.borderColor,
    required this.textColor,
    required this.iconColor,
    required this.icon,
  });
}
