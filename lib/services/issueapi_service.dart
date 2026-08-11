// // lib/services/issue_api_service.dart
// import 'package:http/http.dart' as ApiClient;

// //import 'services/auth/api_client.dart';
// import 'utils/constants.dart';

// class IssueApiService {
//   /// GET ALL ISSUES
//   static Future<List<Map<String, dynamic>>> getAllIssues() async {
//     try {
//       final response = await ApiClient.get("/issues");
//       return List<Map<String, dynamic>>.from(response['data'] ?? []);
//     } catch (e) {
//       print("❌ Error fetching issues: $e");
//       rethrow;
//     }
//   }

//   /// RESOLVE ISSUE
//   static Future<void> resolveIssue(String id) async {
//     try {
//       await ApiClient.patch("/issues/$id/resolve" as Uri, {
//         'resolvedBy': 'Farm Staff',
//         'resolution': 'Issue resolved',
//         'resolved': true,
//         'resolved_date': DateTime.now().toIso8601String(),
//       });
//     } catch (e) {
//       print("❌ Error resolving issue: $e");
//       rethrow;
//     }
//   }
// }