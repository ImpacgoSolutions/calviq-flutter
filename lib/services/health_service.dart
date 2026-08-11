import '../models/health_entry_model.dart';
import '../services/auth/api_client.dart';

class HealthService {
  /// Saves a health/treatment record to the backend.
  /// Maps the fields of [HealthEntryModel] to the exact JSON structure
  /// required by POST /api/treatments.
  static Future<void> saveHealthEntry(HealthEntryModel entry) async {
    try {
      // Build the request body exactly as your backend expects
      final Map<String, dynamic> body = {
        'cowTag': entry.cowTag, // required
        'treatmentType':
            entry.issue, // required (maps "issue" to treatmentType)
        'medicationName':
            entry.treatment, // required (maps "treatment" to medicationName)
        'diagnosis': entry.issue, // required (use issue as diagnosis)
        'treatmentDate': _formatDate(entry.date), // required (YYYY-MM-DD)
        'requiresFollowup': entry.isFollowUp,
        'notes': entry.notes,
        // Optional fields – keep null if not provided
        'dosage': null,
        'route': null,
        'frequency': null,
        'duration': null,
        'treatmentTime': null,
        'nextTreatmentDate': null,
        'followupInstructions': null,
      };

      // Remove null values to keep payload clean
      body.removeWhere((key, value) => value == null);

      // Send to the correct backend endpoint
      await ApiClient.post('/treatments', body);
    } catch (e) {
      throw Exception("Failed to save health entry: $e");
    }
  }
  // Add this to the existing HealthManagementService class
static Future<Map<String, dynamic>> fetchVaccinationById(String id) async {
  try {
    final response = await ApiClient.get('/vaccinations/$id');
    if (response is Map<String, dynamic>) {
      return response;
    } else if (response is Map && response.containsKey('data')) {
      return Map<String, dynamic>.from(response['data']);
    } else {
      throw Exception('Unexpected response format');
    }
  } catch (e) {
    throw Exception('Failed to load vaccination details: $e');
  }
}

  /// Converts a DateTime string (or DateTime object) to YYYY-MM-DD.
  static String _formatDate(dynamic dateValue) {
    if (dateValue == null) return '';
    try {
      DateTime date;
      if (dateValue is DateTime) {
        date = dateValue;
      } else if (dateValue is String) {
        date = DateTime.parse(dateValue);
      } else {
        return '';
      }
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return '';
    }
  }
}
