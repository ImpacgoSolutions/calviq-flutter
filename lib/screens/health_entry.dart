// lib/screens/health_entry.dart
import 'package:flutter/material.dart';
import '../models/health_entry_model.dart';
import '../services/health_service.dart';

class HealthEntryScreen extends StatefulWidget {
  const HealthEntryScreen({Key? key}) : super(key: key);

  @override
  State<HealthEntryScreen> createState() => _HealthEntryScreenState();
}

class _HealthEntryScreenState extends State<HealthEntryScreen> {
  String _selectedCow = '';
  String _selectedIssue = '';
  String _selectedTreatment = '';
  String _selectedSeverity = 'Mild';
  DateTime _selectedDate = DateTime.now();
  TextEditingController _symptomsController = TextEditingController();
  TextEditingController _treatmentDetailsController = TextEditingController();
  bool _isEmergency = false;
  
  final List<String> _cows = [
    'UK-2023-001 (Holstein)',
    'UK-2023-042 (Jersey)',
    'UK-2023-089 (Sahiwal)',
    'UK-2023-104 (Gir)',
    'UK-2024-012 (Holstein)',
  ];
  
  final List<String> _healthIssues = [
    'Mastitis',
    'Foot Rot',
    'Pneumonia',
    'Diarrhea',
    'Fever',
    'Injury',
    'Lameness',
    'Respiratory Issues',
    'Digestive Problems',
  ];
  
  final List<String> _treatments = [
    'Antibiotics',
    'Anti-inflammatory',
    'Vitamin Injection',
    'Wound Dressing',
    'Deworming',
    'Vaccination',
    'Fluid Therapy',
    'Pain Relief',
    'Surgical Intervention',
  ];
  
  final List<String> _severityLevels = [
    'Mild',
    'Moderate',
    'Severe',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Health Entry',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              height: 16,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Date and Emergency Card
                  Container(
                    margin: const EdgeInsets.only(top: 0),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Date Selection
                        Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.calendar_today,
                                color: Color(0xFF16A34A),
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Date of Issue',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => _selectDate(context),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      _selectedDate.toLocal().toString().split(' ')[0],
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF1E293B),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.calendar_month,
                                      color: Color(0xFF64748B),
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        
                        // Emergency Checkbox
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _isEmergency 
                                ? const Color(0xFFFEF2F2)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _isEmergency 
                                  ? const Color(0xFFFECACA)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            children: [
                              Checkbox(
                                value: _isEmergency,
                                onChanged: (value) {
                                  setState(() {
                                    _isEmergency = value ?? false;
                                  });
                                },
                                activeColor: const Color(0xFFDC2626),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Emergency Case',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFDC2626),
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Requires immediate veterinary attention',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFFDC2626),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.warning,
                                color: Color(0xFFDC2626),
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Instructions Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFDE68A), width: 1),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: Color(0xFFD97706), size: 16),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Fill all required fields to record health issue',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF92400E),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Cow Selection Card
                  _buildSelectionCard(
                    'Select Cow',
                    Icons.pets,
                    const Color(0xFFDC2626),
                    _buildDropdown(
                      hint: 'Choose a cow...',
                      value: _selectedCow.isEmpty ? null : _selectedCow,
                      items: _cows,
                      onChanged: (value) {
                        setState(() {
                          _selectedCow = value ?? '';
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Health Issue Card
                  _buildSelectionCard(
                    'Health Issue',
                    Icons.medical_services,
                    const Color(0xFFD97706),
                    _buildDropdown(
                      hint: 'Select health issue...',
                      value: _selectedIssue.isEmpty ? null : _selectedIssue,
                      items: _healthIssues,
                      onChanged: (value) {
                        setState(() {
                          _selectedIssue = value ?? '';
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Treatment Card
                  _buildSelectionCard(
                    'Treatment',
                    Icons.medication,
                    const Color(0xFF10B981),
                    _buildDropdown(
                      hint: 'Select treatment...',
                      value: _selectedTreatment.isEmpty ? null : _selectedTreatment,
                      items: _treatments,
                      onChanged: (value) {
                        setState(() {
                          _selectedTreatment = value ?? '';
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Severity Level Card
                  _buildSelectionCard(
                    'Severity Level',
                    Icons.bar_chart,
                    const Color(0xFF8B5CF6),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: _severityLevels.map((severity) {
                            final isSelected = _selectedSeverity == severity;
                            final severityColor = _getSeverityColor(severity);
                            
                            return Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _selectedSeverity = severity;
                                  });
                                },
                                child: Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 4),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  decoration: BoxDecoration(
                                    color: isSelected 
                                        ? severityColor.withOpacity(0.1)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isSelected 
                                          ? severityColor 
                                          : const Color(0xFFE2E8F0),
                                      width: isSelected ? 2 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: isSelected 
                                              ? severityColor 
                                              : const Color(0xFFE2E8F0),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child: Icon(
                                            _getSeverityIcon(severity),
                                            size: 12,
                                            color: isSelected 
                                                ? Colors.white 
                                                : const Color(0xFF94A3B8),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        severity,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: isSelected 
                                              ? severityColor 
                                              : const Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Symptoms Text Field Card
                  _buildTextFieldCard(
                    'Symptoms & Observations',
                    'Describe symptoms, behavior changes, and observations...',
                    _symptomsController,
                    3,
                    Icons.description,
                    const Color(0xFF3B82F6),
                  ),
                  const SizedBox(height: 12),

                  // Treatment Details Text Field Card
                  _buildTextFieldCard(
                    'Treatment Details',
                    'Enter medication details, dosage, and instructions...',
                    _treatmentDetailsController,
                    3,
                    Icons.medication,
                    const Color(0xFF10B981),
                  ),
                  const SizedBox(height: 20),

                  // Save Button
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _saveHealthEntry,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: const Text(
                        'Save Health Entry',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24), // Extra padding at bottom
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionCard(String title, IconData icon, Color iconColor, Widget child) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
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
            // Header
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Child widget
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required String hint,
    required String? value,
    required List<String> items,
    required Function(String?) onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          hint: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              hint,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 14,
              ),
            ),
          ),
          items: items.map((String item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  item,
                  style: const TextStyle(
                    color: Color(0xFF1E293B),
                    fontSize: 14,
                  ),
                ),
              ),
            );
          }).toList(),
          onChanged: onChanged,
          icon: const Padding(
            padding: EdgeInsets.only(right: 12),
            child: Icon(Icons.arrow_drop_down, color: Color(0xFF64748B)),
          ),
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  Widget _buildTextFieldCard(
    String title,
    String hintText,
    TextEditingController controller,
    int maxLines,
    IconData icon,
    Color iconColor,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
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
            // Header
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Text Field
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: TextField(
                controller: controller,
                maxLines: maxLines,
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 14,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(12),
                ),
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF1E293B),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getSeverityIcon(String severity) {
    switch (severity) {
      case 'Mild':
        return Icons.sentiment_satisfied;
      case 'Moderate':
        return Icons.sentiment_neutral;
      case 'Severe':
        return Icons.sentiment_very_dissatisfied;
      default:
        return Icons.circle;
    }
  }

  Color _getSeverityColor(String severity) {
    switch (severity) {
      case 'Mild':
        return const Color(0xFF10B981);
      case 'Moderate':
        return const Color(0xFFF59E0B);
      case 'Severe':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF64748B);
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFFDC2626),
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

void _saveHealthEntry() async {

  if (_selectedCow.isEmpty ||
      _selectedIssue.isEmpty ||
      _selectedTreatment.isEmpty) {

    _showSnackBar('Please fill all required fields');
    return;

  }

  try {

    final entry = HealthEntryModel(

      cowTag: _selectedCow,

      issue: _selectedIssue,

      treatment: _selectedTreatment,

      notes: """
Severity: $_selectedSeverity
Symptoms: ${_symptomsController.text}
Treatment Details: ${_treatmentDetailsController.text}
""",

      date: _selectedDate.toIso8601String(),

      isEmergency: _isEmergency,

      isFollowUp: false,

    );

    await HealthService.saveHealthEntry(entry);

    _showSuccessDialog();

  } catch (e) {

    _showSnackBar("Failed to save health entry");

  }

}
void _showSuccessDialog() {

  showDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [

            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Icon(
                Icons.check,
                color: Color(0xFF16A34A),
                size: 30,
              ),
            ),

            const SizedBox(height: 16),

            const Text(
              'Health Entry Saved',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),

            const SizedBox(height: 8),

            Text(
              '$_selectedIssue recorded for $_selectedCow.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF64748B),
              ),
            ),

            const SizedBox(height: 20),

            Row(
              children: [

                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Close"),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: ElevatedButton(
                    onPressed: () {

                      Navigator.pop(context);

                      setState(() {

                        _selectedCow = '';
                        _selectedIssue = '';
                        _selectedTreatment = '';
                        _selectedSeverity = 'Mild';

                        _symptomsController.clear();
                        _treatmentDetailsController.clear();

                        _isEmergency = false;

                      });

                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                    ),
                    child: const Text("Add Another"),
                  ),
                ),

              ],
            )

          ],
        ),
      ),
    ),
  );

}
  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    );
  }
}