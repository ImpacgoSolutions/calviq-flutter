import 'package:flutter/material.dart';
import '../models/health_entry_model.dart';
import '../services/health_service.dart';
import '../services/animal_search_source.dart';
import 'package:calviq/utils/app_theme.dart';
import '../widgets/animal_picker_scanner.dart';

class HealthEntryScreen extends StatefulWidget {
  const HealthEntryScreen({Key? key, required cowTag}) : super(key: key);

  @override
  State<HealthEntryScreen> createState() => _HealthEntryScreenState();
}

class _HealthEntryScreenState extends State<HealthEntryScreen> {
  // Display string shown in UI (e.g. "UK-2023-001 (Holstein)")
  String _selectedCow = '';
  // Raw tag number sent to API
  String _selectedCowTag = '';
  bool _submitting = false;

  String _selectedIssue = '';
  String _selectedTreatment = '';
  DateTime _selectedDate = DateTime.now();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  bool _isEmergency = false;
  bool _isFollowupRequired = false;
  bool _showCowList = false;

  // Animals are searched on the server, 30 at a time (cows, then calves),
  // instead of downloading the whole herd and filtering on the device.
  late final AnimalSearchSource<Map<String, dynamic>> _animals = AnimalSearchSource(
    mapCow: (row) => _mapAnimal(row, false),
    mapCalf: (row) => _mapAnimal(row, true),
  );
  List<Map<String, dynamic>> get _filteredCows => _animals.results;
  bool get _isLoadingCows => _animals.isLoading && _animals.results.isEmpty;

  final List<String> _healthIssues = [
    'Mastitis',
    'Foot Rot',
    'Pneumonia',
    'Diarrhea',
    'Fever',
    'Injury',
    'Lameness',
    'Other',
  ];

  final List<String> _treatments = [
    'Antibiotics',
    'Anti-inflammatory',
    'Vitamin Injection',
    'Wound Dressing',
    'Deworming',
    'Vaccination',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _animals.addListener(_onAnimalsChanged);
    _loadCows();
  }

  @override
  void dispose() {
    _animals.removeListener(_onAnimalsChanged);
    _animals.dispose();
    _searchController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  static Map<String, dynamic> _mapAnimal(Map<String, dynamic> item, bool isCalf) => {
        'id': item['id']?.toString() ?? '',
        'tag_number': item['tag_number']?.toString() ?? 'N/A',
        'breed': item['breed']?.toString() ?? 'Unknown',
        'status': item['status']?.toString() ?? 'Active',
        'is_calf': isCalf,
      };

  Future<void> _loadCows() async {
    await _animals.start();
    if (mounted && _animals.hasError && _animals.results.isEmpty) {
      _showSnackBar('Failed to load animals');
    }
  }

  void _onAnimalsChanged() {
    if (mounted) setState(() {});
  }

  void _onSearchChanged() {
    // server-side search (tag, serial number, breed); debounced by the source
    if (_animals.query != _searchController.text.trim()) {
      _animals.search(_searchController.text);
    }
  }

  Future<void> _openQRScanner() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()),
    );
    if (result == null || !mounted) return;
    final tag = result['tag_number']?.toString() ?? '';
    final breed = result['breed']?.toString() ?? '';
    setState(() {
      _selectedCowTag = tag;
      _selectedCow = breed.isNotEmpty ? '$tag ($breed)' : tag;
      _showCowList = false;
    });
  }

  void _selectAnimal(Map<String, dynamic> animal) {
    final tag = animal['tag_number']?.toString() ?? '';
    final breed = animal['breed']?.toString() ?? '';
    setState(() {
      _selectedCowTag = tag;
      _selectedCow = breed.isNotEmpty ? '$tag ($breed)' : tag;
      _showCowList = false;
      _searchController.clear();
    });
  }

  void _clearAnimal() {
    setState(() {
      _selectedCow = '';
      _selectedCowTag = '';
      _searchController.clear();
      _showCowList = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Date and Emergency Card
              Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.borderColor),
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
                            color: context.successBorderColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.calendar_today,
                            color: Color(0xFF16A34A),
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Date of Issue',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.textPrimary,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _selectDate(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: context.bgColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: context.borderColor),
                            ),
                            child: Row(
                              children: [
                                Text(
                                  _selectedDate.toLocal().toString().split(' ')[0],
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: context.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.calendar_month,
                                  color: context.textSecondary,
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Emergency & Follow-up Checkboxes
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _isEmergency
                                  ? context.errorBgColor
                                  : context.bgColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _isEmergency
                                    ? context.errorBorderColor
                                    : context.borderColor,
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
                                const SizedBox(width: 4),
                                const Expanded(
                                  child: Text(
                                    'Emergency',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFDC2626),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _isFollowupRequired
                                  ? context.infoBgColor
                                  : context.bgColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _isFollowupRequired
                                    ? context.infoBorderColor
                                    : context.borderColor,
                              ),
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: _isFollowupRequired,
                                  onChanged: (value) {
                                    setState(() {
                                      _isFollowupRequired = value ?? false;
                                    });
                                  },
                                  activeColor: const Color(0xFF3B82F6),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Expanded(
                                  child: Text(
                                    'Follow-up',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF3B82F6),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Instructions Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.warningBgColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: context.warningBorderColor, width: 1),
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
              _buildCowSelectionCard(),

              if (_showCowList && _selectedCow.isEmpty) ...[
                const SizedBox(height: 8),
                _buildCowList(),
              ],

              const SizedBox(height: 12),

              // Health Issue Card
              _buildInputCard(
                'Health Issue',
                Icons.warning,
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
              _buildInputCard(
                'Treatment',
                Icons.medical_services,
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

              // Notes Card
              _buildNotesCard(),

              const SizedBox(height: 20),

              // Save Button
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _saveHealthEntry,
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
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCowSelectionCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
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
                    color: const Color(0xFFDC2626).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.pets,
                    color: Color(0xFFDC2626),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Select Animal',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                ),
                if (_isLoadingCows)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // Selected animal display
            if (_selectedCow.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.skyBgColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF0EA5E9)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Color(0xFF0EA5E9), size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedCow,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Animal selected',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      color: context.textSecondary,
                      onPressed: _clearAnimal,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Search and QR row
            Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: context.bgColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 12),
                        Icon(Icons.search, color: context.textSecondary, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: _isLoadingCows
                                  ? 'Loading animals...'
                                  : 'Search by tag or breed...',
                              hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            enabled: !_isLoadingCows,
                            onTap: () => setState(() => _showCowList = true),
                          ),
                        ),
                        if (_searchController.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            color: context.textSecondary,
                            onPressed: () {
                              setState(() {
                                _searchController.clear();
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF3B82F6).withOpacity(0.3)),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.qr_code_scanner, size: 20),
                    color: const Color(0xFF3B82F6),
                    onPressed: _openQRScanner,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCowList() {
    if (_isLoadingCows) {
      return Container(
        height: 80,
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: context.borderColor),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_filteredCows.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: context.borderColor),
        ),
        child: Center(
          child: Text(
            _animals.query.isEmpty ? 'No animals found' : 'No results for "${_searchController.text}"',
            style: TextStyle(color: context.textSecondary, fontSize: 14),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      constraints: const BoxConstraints(maxHeight: 220),
      child: Scrollbar(
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) => _animals.onScroll(n, threshold: 120),
          child: ListView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: _filteredCows.length + (_animals.hasMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index >= _filteredCows.length) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
              );
            }
            final animal = _filteredCows[index];
            final tag = animal['tag_number'] ?? 'N/A';
            final breed = animal['breed'] ?? 'Unknown';
            final isCalf = animal['is_calf'] == true;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _selectAnimal(animal),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: index < _filteredCows.length - 1
                        ? Border(bottom: BorderSide(color: context.borderColor))
                        : null,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: isCalf
                              ? const Color(0xFF3B82F6).withOpacity(0.1)
                              : context.successBorderColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(
                          isCalf ? Icons.child_care : Icons.agriculture,
                          size: 16,
                          color: isCalf
                              ? const Color(0xFF3B82F6)
                              : const Color(0xFF16A34A),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$tag ($breed)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: context.textPrimary,
                              ),
                            ),
                            Text(
                              isCalf ? 'Calf' : 'Cow',
                              style: TextStyle(
                                fontSize: 12,
                                color: context.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        )),
      ),
    );
  }

  Widget _buildInputCard(String title, IconData icon, Color iconColor, Widget child) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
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
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: iconColor, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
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
        color: context.bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          hint: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              hint,
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
            ),
          ),
          items: items.map((String item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  item,
                  style: TextStyle(color: context.textPrimary, fontSize: 14),
                ),
              ),
            );
          }).toList(),
          onChanged: onChanged,
          icon: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Icon(Icons.arrow_drop_down, color: context.textSecondary),
          ),
          dropdownColor: context.cardColor,
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  Widget _buildNotesCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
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
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.notes, color: Color(0xFF8B5CF6), size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Notes',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: context.bgColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.borderColor),
              ),
              child: TextField(
                controller: _notesController,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Enter additional notes...',
                  hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.all(12),
                ),
                style: TextStyle(fontSize: 14, color: context.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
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
      setState(() => _selectedDate = picked);
    }
  }

  void _saveHealthEntry() async {
    if (_selectedCowTag.isEmpty || _selectedIssue.isEmpty || _selectedTreatment.isEmpty) {
      _showSnackBar('Please fill all required fields');
      return;
    }
    if (_submitting) return;
    setState(() => _submitting = true);

    try {
      final entry = HealthEntryModel(
        cowTag: _selectedCowTag,
        issue: _selectedIssue,
        treatment: _selectedTreatment,
        notes: _notesController.text,
        date: _selectedDate.toIso8601String().split('T').first,
        isEmergency: _isEmergency,
        isFollowUp: _isFollowupRequired,
      );

      await HealthService.saveHealthEntry(entry);
      if (!mounted) return;
      _showSuccessDialog();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Failed to save health entry');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: context.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: context.successBorderColor,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Icon(Icons.check, color: Color(0xFF16A34A), size: 30),
              ),
              const SizedBox(height: 16),
              Text(
                'Health Entry Saved',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$_selectedIssue recorded for $_selectedCow.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: context.textSecondary),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  setState(() {
                    _selectedCow = '';
                    _selectedCowTag = '';
                    _selectedIssue = '';
                    _selectedTreatment = '';
                    _notesController.clear();
                    _searchController.clear();
                    _isEmergency = false;
                    _isFollowupRequired = false;
                    _showCowList = false;
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                ),
                child: const Text('Add Another'),
              ),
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
