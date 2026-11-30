// lib/screens/health/add_treatment_screen.dart

import 'dart:async';
import 'package:calviq/models/cow_model.dart';
import 'package:calviq/services/auth/api_client.dart';
import 'package:calviq/services/cow_api_service.dart';
import 'package:calviq/services/animal_search_source.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/treatment_api_service.dart';
import '../../widgets/animal_picker_scanner.dart';
import '../../widgets/ocr_scan_button.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class AddTreatmentScreen extends StatefulWidget {
  final String? animalId;
  final String? animalType;

  const AddTreatmentScreen({super.key, this.animalId, this.animalType});

  @override
  State<AddTreatmentScreen> createState() => _AddTreatmentScreenState();
}

class _AddTreatmentScreenState extends State<AddTreatmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  final _medicationNameController = TextEditingController();
  final _diagnosisController = TextEditingController();
  final _nextTreatmentController = TextEditingController();
  final _searchController = TextEditingController();
  final _batchNumberController = TextEditingController();
  final _vetNameController = TextEditingController();
  final _costController = TextEditingController();
  final _withdrawalDaysController = TextEditingController();

  String _selectedAnimal = '';
  String _selectedAnimalId = '';
  String _selectedAnimalType = '';
  String _selectedAnimalTag = '';
  String _selectedAnimalBreed = '';
  String _selectedAnimalStatus = '';
  String _selectedAnimalBlock = '';

  String _selectedTreatmentType = 'Antibiotic';
  String _selectedDosage = '10 ml';
  String _selectedAdministrationRoute = 'Intramuscular';
  String _selectedFrequency = 'Once Daily';
  String _selectedDuration = '5 days';
  DateTime? _treatmentDate;
  TimeOfDay? _treatmentTime;
  DateTime? _nextTreatmentDate;
  bool _requiresFollowup = false;
  bool _submitting = false;
  bool _loadingAnimals = true;
  Timer? _debounce;

  // Animals are searched on the server, 30 at a time (cows, then calves),
  // instead of downloading the whole herd and filtering on the device.
  late final AnimalSearchSource<Map<String, dynamic>> _animals =
      AnimalSearchSource(mapCow: _mapCow, mapCalf: _mapCalf);
  List<Map<String, dynamic>> get _searchResults => _animals.results;
  bool _hasAnimals = false; // herd is not empty

  final Map<String, String> _blockNames = {};

  final List<String> _treatmentTypes = [
    'Antibiotic',
    'Anti-inflammatory',
    'Dewormer',
    'Vitamins',
    'Minerals',
    'Electrolytes',
    'Pain Relief',
    'Topical Ointment',
    'Vaccine',
    'Hormone Therapy',
    'Antiparasitic',
    'Antifungal',
    'Probiotic',
    'Other'
  ];

  final List<String> _dosages = [
    '5 ml',
    '10 ml',
    '15 ml',
    '20 ml',
    '25 ml',
    '50 ml',
    '100 ml',
    'Custom'
  ];
  final List<String> _administrationRoutes = [
    'Oral',
    'Intramuscular',
    'Subcutaneous',
    'Intravenous',
    'Topical'
  ];
  final List<String> _frequencies = [
    'Once',
    'Twice Daily',
    'Once Daily',
    'Every 12 Hours',
    'Every 6 Hours',
    'Weekly'
  ];
  final List<String> _durations = [
    '1 day',
    '3 days',
    '5 days',
    '7 days',
    '10 days',
    '14 days',
    'Custom'
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _withdrawalDaysController.addListener(() => setState(() {}));
    _treatmentDate = DateTime.now();
    _treatmentTime = TimeOfDay.now();
    _loadAnimalsFromApi();
    _loadBlocks();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _animals.dispose();
    _searchController.dispose();
    _notesController.dispose();
    _medicationNameController.dispose();
    _diagnosisController.dispose();
    _nextTreatmentController.dispose();
    _batchNumberController.dispose();
    _vetNameController.dispose();
    _costController.dispose();
    _withdrawalDaysController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    // server-side search (tag, serial number, breed); debounced by the source
    if (_animals.query != _searchController.text.trim()) {
      _animals.search(_searchController.text);
    }
  }

  Future<void> _loadBlocks() async {
    try {
      final blocks = await CowApiService.getBlocks();
      for (var block in blocks) {
        _blockNames[block.id] = block.name;
      }
    } catch (_) {}
  }

  Map<String, dynamic> _mapCow(Map<String, dynamic> row) {
    final cow = CowData.fromJson(row);
    String blockName = _blockNames[cow.blockId] ?? 'No block assigned';
    if (cow.blockId.isEmpty) blockName = 'No Block';
    return {
      'id': cow.id,
      'tag_number': cow.tagNumber,
      'breed': cow.breed,
      'age': cow.age?.toString() ?? 'Unknown',
      'block_name': blockName,
      'block_id': cow.blockId,
      'status': cow.status,
      'is_calf': false,
    };
  }

  Map<String, dynamic> _mapCalf(Map<String, dynamic> calf) {
        String blockName =
            _blockNames[calf['block_id']?.toString() ?? ''] ?? 'No block assigned';
        if (calf['block_id'] == null || calf['block_id'].toString().isEmpty) {
          blockName = 'No Block';
        }
        return {
          'id': calf['id']?.toString() ?? '',
          'tag_number': calf['tag_number']?.toString() ?? 'N/A',
          'breed': calf['breed']?.toString() ?? 'Calf',
          'age': calf['age']?.toString() ?? '0',
          'block_name': blockName,
          'block_id': calf['block_id']?.toString() ?? '',
          'status': calf['status']?.toString() ?? 'Calf',
          'is_calf': true,
        };
  }

  Future<void> _loadAnimalsFromApi() async {
    try {
      if (mounted) setState(() => _loadingAnimals = true);

      await _loadBlocks();

      _animals.search('', immediate: true);
      await _animals.start();
      if (!mounted) return;
      setState(() {
        _hasAnimals = _animals.total > 0 || _animals.results.isNotEmpty;
        _loadingAnimals = false;
      });

      if (widget.animalId != null && widget.animalType != null) {
        _preSelectAnimal(widget.animalId!, widget.animalType!);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAnimals = false);
    }
  }

  Future<void> _preSelectAnimal(String animalId, String animalType) async {
    Map<String, dynamic> animal = {};
    try {
      final raw = await ApiClient.get(animalType == 'calf' ? '/calves/$animalId' : '/cows/$animalId');
      final row = raw is Map && raw['data'] is Map ? raw['data'] : raw;
      if (row is Map) {
        animal = animalType == 'calf'
            ? _mapCalf(Map<String, dynamic>.from(row))
            : _mapCow(Map<String, dynamic>.from(row));
      }
    } catch (_) {}
    if (!mounted) return;
    if (animal.isNotEmpty) {
      setState(() {
        _selectedAnimal = animal['tag_number'] ?? '';
        _selectedAnimalId = animal['id'] ?? '';
        _selectedAnimalType = animalType;
        _selectedAnimalTag = animal['tag_number'] ?? '';
        _selectedAnimalBreed = animal['breed'] ?? '';
        _selectedAnimalStatus = animal['status'] ?? '';
        _selectedAnimalBlock = animal['block_name'] ?? '';
      });
    }
  }

  void _openSearchBottomSheet() {
    _searchController.clear();
    _animals.search('', immediate: true);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                color: Colors.black.withValues(alpha: 0.4),
                child: GestureDetector(
                  onTap: () {},
                  child: DraggableScrollableSheet(
                    initialChildSize: 0.9,
                    minChildSize: 0.5,
                    maxChildSize: 0.95,
                    builder: (context, scrollController) {
                      return ListenableBuilder(
                        listenable: _animals,
                        builder: (context, _) => Container(
                        decoration: BoxDecoration(
                          color: context.surfaceColor,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(20),
                            topRight: Radius.circular(20),
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 40,
                              height: 5,
                              margin: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                  color: context.borderColor,
                                  borderRadius: BorderRadius.circular(2.5)),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 10),
                              child: Row(
                                children: [
                                  Text('health_search_animal'.tr(),
                                      style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: context.textPrimary)),
                                  const Spacer(),
                                  IconButton(
                                      icon: Icon(Icons.close,
                                          color: context.textSecondary),
                                      onPressed: () => Navigator.pop(context)),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              child: Container(
                                decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: Colors.grey.shade200)),
                                child: Row(
                                  children: [
                                    Padding(
                                        padding: const EdgeInsets.only(left: 16),
                                        child: Icon(Icons.search,
                                            color: context.textSecondary)),
                                    Expanded(
                                      child: TextField(
                                        controller: _searchController,
                                        autofocus: true,
                                        onChanged: (_) => setState(() {}),
                                        decoration: InputDecoration(
                                          hintText:
                                              'health_search_hint'.tr(),
                                          border: InputBorder.none,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 16, vertical: 16),
                                          hintStyle: const TextStyle(
                                              color: Color(0xFF9CA3AF)),
                                          suffixIcon: _searchController
                                                  .text.isNotEmpty
                                              ? IconButton(
                                                  icon: const Icon(Icons.clear,
                                                      size: 20,
                                                      color: Color(0xFF9CA3AF)),
                                                  onPressed: () {
                                                    _searchController.clear();
                                                    _animals.search('', immediate: true);
                                                    setState(() {});
                                                  })
                                              : null,
                                        ),
                                        style: const TextStyle(fontSize: 16),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 8),
                              child: Row(
                                children: [
                                  Text(
                                    _searchController.text.isEmpty
                                        ? 'common_animals'.tr(args: [_animals.total.toString()])
                                        : 'health_no_results'.tr(args: [_animals.total.toString()]),
                                    style: TextStyle(
                                        fontSize: 14, color: context.textSecondary),
                                  ),
                                  const Spacer(),
                                  if (_searchController.text.isNotEmpty)
                                    GestureDetector(
                                      onTap: () {
                                        _searchController.clear();
                                        _animals.search('', immediate: true);
                                        setState(() {});
                                      },
                                      child: Text('common_clear'.tr(),
                                          style: const TextStyle(
                                              fontSize: 14,
                                              color: Color(0xFF2563EB),
                                              fontWeight: FontWeight.w500)),
                                    ),
                                ],
                              ),
                            ),
                            const Divider(height: 1, thickness: 1),
                            Expanded(
                              child: _animals.isLoading && _searchResults.isEmpty
                                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
                                  : _searchResults.isEmpty && _animals.query.isEmpty
                                  ? _buildEmptyState()
                                  : _searchResults.isEmpty &&
                                          _searchController.text.isNotEmpty
                                      ? _buildNoResults(_searchController.text)
                                      : NotificationListener<ScrollNotification>(
                                          onNotification: _animals.onScroll,
                                          child: ListView.builder(
                                          controller: scrollController,
                                          padding:
                                              const EdgeInsets.only(bottom: 20),
                                          itemCount: _searchResults.length + (_animals.hasMore ? 1 : 0),
                                          itemBuilder: (context, index) {
                                            if (index >= _searchResults.length) {
                                              return const Padding(
                                                padding: EdgeInsets.all(16),
                                                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                              );
                                            }
                                            final animal =
                                                _searchResults[index];
                                            final isSelected =
                                                _selectedAnimalId ==
                                                    animal['id'];
                                            return _buildAnimalListItem(
                                                animal,
                                                isSelected,
                                                _searchController.text);
                                          },
                                        )),
                            ),
                          ],
                        ),
                      ));
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAnimalListItem(
      Map<String, dynamic> animal, bool isSelected, String query) {
    final tagNumber = animal['tag_number']?.toString() ?? 'Unknown';
    final breed = animal['breed']?.toString() ?? 'Unknown Breed';
    final age = animal['age']?.toString() ?? 'Unknown';
    final block = animal['block_name']?.toString() ?? 'No block assigned';
    final status = animal['status']?.toString() ?? 'Unknown';
    final isCalf = animal['is_calf'] == true;

    Widget _buildTextWithHighlight(String text, String query) {
      if (query.isEmpty || !text.toLowerCase().contains(query.toLowerCase())) {
        return Text(text,
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: context.textPrimary));
      }
      final lowerText = text.toLowerCase();
      final lowerQuery = query.toLowerCase();
      final index = lowerText.indexOf(lowerQuery);
      if (index == -1)
        return Text(text,
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: context.textPrimary));
      return RichText(
        text: TextSpan(children: [
          TextSpan(
              text: text.substring(0, index),
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary)),
          TextSpan(
              text: text.substring(index, index + query.length),
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF2563EB),
                  backgroundColor: context.infoBgColor)),
          TextSpan(
              text: text.substring(index + query.length),
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary)),
        ]),
      );
    }

    return Material(
      color: isSelected ? context.infoBgColor : Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedAnimal = tagNumber;
            _selectedAnimalId = animal['id']?.toString() ?? '';
            _selectedAnimalType = isCalf ? 'calf' : 'cow';
            _selectedAnimalTag = tagNumber;
            _selectedAnimalBreed = breed;
            _selectedAnimalStatus = status;
            _selectedAnimalBlock = block;
          });
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Selected: $tagNumber${isCalf ? ' (Calf)' : ''}'),
            backgroundColor: const Color(0xFF10B981),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ));
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.grey.shade100))),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF2563EB).withValues(alpha: 0.1)
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(isCalf ? Icons.egg : Icons.pets,
                    color: isSelected
                        ? const Color(0xFF2563EB)
                        : context.textSecondary,
                    size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                            child: _buildTextWithHighlight(tagNumber, query)),
                        const SizedBox(width: 8),
                        if (isSelected)
                          Flexible(
                            child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                    color:
                                        const Color(0xFF10B981).withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4)),
                                child: const Text('Selected',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF10B981),
                                        fontWeight: FontWeight.w600))),
                          ),
                        if (isCalf && !isSelected)
                          Flexible(
                            child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                    color: context.warningBgColor,
                                    borderRadius: BorderRadius.circular(4)),
                                child: const Text('Calf',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFFD97706),
                                        fontWeight: FontWeight.w600))),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('$breed • $age years',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14, color: context.textSecondary)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(6)),
                              child: Text(block,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: context.textSecondary,
                                      fontWeight: FontWeight.w500))),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                  color: _getStatusColor(status),
                                  borderRadius: BorderRadius.circular(6)),
                              child: Text(status,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: _getStatusTextColor(status),
                                      fontWeight: FontWeight.w600))),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isSelected)
                const Icon(Icons.check_circle,
                    color: Color(0xFF10B981), size: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.pets, size: 64, color: Color(0xFFD1D5DB)),
          const SizedBox(height: 16),
          Text('health_no_animals'.tr(),
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary)),
          const SizedBox(height: 8),
          Text('health_add_animals_first'.tr(),
              style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _loadAnimalsFromApi();
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8))),
            child: Text('common_refresh'.tr()),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults(String query) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.search_off, size: 64, color: Color(0xFFD1D5DB)),
          const SizedBox(height: 16),
          Text('health_no_results'.tr(args: [query]),
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary)),
          const SizedBox(height: 8),
          Text('cow_list_no_results_hint'.tr(),
              style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              _searchController.clear();
              _animals.search('', immediate: true);
              setState(() {});
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8))),
            child: Text('health_show_all'.tr()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
            icon: Icon(Icons.arrow_back, color: context.textPrimary),
            onPressed: () => Navigator.pop(context)),
        title: Text('health_add_treatment'.tr(),
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.textPrimary)),
        actions: [
          IconButton(
              icon: Icon(Icons.qr_code_scanner, color: context.textPrimary),
              onPressed: _scanAnimalQR)
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildAnimalSelectionCard(),
              const SizedBox(height: 16),
              OcrScanButton(type: 'vet_prescription', onExtracted: _applyOcrFields),
              const SizedBox(height: 16),
              _buildTemplatesCard(),
              const SizedBox(height: 20),
              _buildTreatmentDetailsCard(),
              const SizedBox(height: 20),
              _buildComplianceCard(),
              const SizedBox(height: 20),
              _buildDiagnosisCard(),
              const SizedBox(height: 20),
              _buildAdministrationCard(),
              const SizedBox(height: 20),
              _buildFollowupCard(),
              const SizedBox(height: 20),
              _buildNotesCard(),
              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: _submitting
                    ? const Center(
                        child:
                            CircularProgressIndicator(color: Color(0xFF2563EB)))
                    : ElevatedButton(
                        onPressed:
                            _selectedAnimal.isEmpty ? null : _submitTreatment,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12))),
                        child: Text('health_save_btn'.tr(),
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                      ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnimalSelectionCard() {
    final bool isCalfSelected = _selectedAnimalType == 'calf';
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 4,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: context.dividerColor))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: context.infoBgColor,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.pets,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('health_select_animal_title'.tr(),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary)),
                      const SizedBox(height: 2),
                      if (_selectedAnimal.isNotEmpty)
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  _selectedAnimal +
                                      (isCalfSelected ? ' (Calf)' : ''),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: context.textPrimary)),
                              if (_selectedAnimalBreed.isNotEmpty)
                                Text(
                                    '$_selectedAnimalBreed • $_selectedAnimalStatus',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: context.textSecondary)),
                            ]),
                      if (_selectedAnimal.isEmpty)
                        Text('health_select_animal_prompt'.tr(),
                            style: const TextStyle(
                                fontSize: 14, color: Color(0xFF9CA3AF))),
                    ],
                  ),
                ),
                if (_selectedAnimal.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close,
                        size: 20, color: Color(0xFFEF4444)),
                    onPressed: () {
                      setState(() {
                        _selectedAnimal = '';
                        _selectedAnimalId = '';
                        _selectedAnimalType = '';
                        _selectedAnimalTag = '';
                        _selectedAnimalBreed = '';
                        _selectedAnimalStatus = '';
                        _selectedAnimalBlock = '';
                      });
                    },
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _openSearchBottomSheet,
                  child: Container(
                    decoration: BoxDecoration(
                        color: context.bgColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.borderColor)),
                    child: Row(
                      children: [
                        const Padding(
                            padding: EdgeInsets.only(left: 16),
                            child: Icon(Icons.search,
                                color: Color(0xFF9CA3AF), size: 20)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              _selectedAnimal.isEmpty
                                  ? 'health_select_animal_hint'.tr()
                                  : _selectedAnimal,
                              style: TextStyle(
                                  fontSize: 14,
                                  color: _selectedAnimal.isEmpty
                                      ? const Color(0xFF9CA3AF)
                                      : context.textPrimary,
                                  fontWeight: _selectedAnimal.isEmpty
                                      ? FontWeight.normal
                                      : FontWeight.w600),
                            ),
                          ),
                        ),
                        if (_loadingAnimals)
                          Padding(
                              padding: const EdgeInsets.all(12),
                              child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: const Color(0xFF2563EB))))
                        else if (!_loadingAnimals && _selectedAnimal.isEmpty)
                          const Padding(
                              padding: EdgeInsets.only(right: 12),
                              child: Icon(Icons.arrow_drop_down,
                                  size: 24, color: Color(0xFF9CA3AF))),
                      ],
                    ),
                  ),
                ),
                if (_selectedAnimal.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: context.successBgColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFD1FAE5))),
                    child: Row(
                      children: [
                        Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8)),
                            child: const Icon(Icons.check_circle,
                                size: 24, color: Color(0xFF10B981))),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(_selectedAnimal,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: context.textPrimary)),
                                  ),
                                  const SizedBox(width: 8),
                                  if (isCalfSelected)
                                    Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                            color: context.warningBgColor,
                                            borderRadius:
                                                BorderRadius.circular(4)),
                                        child: const Text('Calf',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFFD97706),
                                                fontWeight: FontWeight.w600)))
                                  else
                                    Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                            color: _getStatusColor(
                                                _selectedAnimalStatus),
                                            borderRadius:
                                                BorderRadius.circular(4)),
                                        child: Text(_selectedAnimalStatus,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: _getStatusTextColor(
                                                    _selectedAnimalStatus),
                                                fontWeight: FontWeight.w600))),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(_selectedAnimalBreed,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 14, color: context.textSecondary)),
                              const SizedBox(height: 4),
                              Text('Block: $_selectedAnimalBlock',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12, color: context.textSecondary)),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close,
                              size: 20, color: Color(0xFFEF4444)),
                          onPressed: () {
                            setState(() {
                              _selectedAnimal = '';
                              _selectedAnimalId = '';
                              _selectedAnimalType = '';
                              _selectedAnimalTag = '';
                              _selectedAnimalBreed = '';
                              _selectedAnimalStatus = '';
                              _selectedAnimalBlock = '';
                            });
                          },
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                  ),
                ],
                if (_selectedAnimal.isEmpty &&
                    !_loadingAnimals &&
                    _hasAnimals) ...[
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _openSearchBottomSheet,
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                          color: context.bgColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.borderColor)),
                      child: Column(
                        children: [
                          Icon(Icons.pets_outlined,
                              size: 40, color: context.textSecondary),
                          const SizedBox(height: 12),
                          Text('health_select_animal_title'.tr(),
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: context.textSecondary)),
                          const SizedBox(height: 4),
                          Text(
                              'health_select_animal_hint'.tr(),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 13, color: Color(0xFF94A3B8))),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'lactating':
        return context.successBorderColor;
      case 'pregnant':
        return context.warningBgColor;
      case 'dry':
        return context.borderColor;
      case 'calf':
        return context.infoBgColor;
      case 'sick':
        return context.errorBgColor;
      case 'healthy':
        return context.successBorderColor;
      default:
        return context.neutralBgColor;
    }
  }

  Color _getStatusTextColor(String status) {
    switch (status.toLowerCase()) {
      case 'lactating':
        return const Color(0xFF166534);
      case 'pregnant':
        return const Color(0xFF92400E);
      case 'dry':
        return context.textPrimary;
      case 'calf':
        return const Color(0xFF1E40AF);
      case 'sick':
        return const Color(0xFFDC2626);
      case 'healthy':
        return const Color(0xFF166534);
      default:
        return context.textSecondary;
    }
  }

  Widget _buildTreatmentDetailsCard() {
    return Container(
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.borderColor),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 2))
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: context.dividerColor))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: context.infoBgColor,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.medical_services,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('health_treatment_details'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDropdownRow(
                    'health_treatment_type'.tr(),
                    _selectedTreatmentType,
                    _treatmentTypes,
                    Icons.category,
                    (value) => setState(() => _selectedTreatmentType = value!)),
                const SizedBox(height: 12),
                _buildTextInputRow(
                    'health_medication_name'.tr(),
                    'health_medication_hint'.tr(),
                    _medicationNameController,
                    Icons.medication,
                    isRequired: true),
                const SizedBox(height: 12),
                _buildDropdownRow(
                    'health_dosage'.tr(),
                    _selectedDosage,
                    _dosages,
                    Icons.biotech,
                    (value) => setState(() => _selectedDosage = value!)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComplianceCard() {
    return Container(
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.borderColor),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 2))
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: context.dividerColor))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: context.warningBgColor,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.verified_user,
                        size: 20, color: Color(0xFFD97706))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('health_compliance'.tr(),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary)),
                      const SizedBox(height: 2),
                      Text('health_compliance_subtitle'.tr(),
                          style: TextStyle(fontSize: 12, color: context.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                        child: _buildTextInputRow(
                            'health_batch_number'.tr(),
                            'health_batch_hint'.tr(),
                            _batchNumberController,
                            Icons.numbers)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildTextInputRow(
                            'health_vet_by'.tr(),
                            'health_vet_hint'.tr(),
                            _vetNameController,
                            Icons.person)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: _buildTextInputRow(
                            'health_cost'.tr(),
                            '0.00',
                            _costController,
                            Icons.currency_rupee)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTextInputRow(
                              'health_withdrawal_days'.tr(),
                              '0',
                              _withdrawalDaysController,
                              Icons.timer_off),
                          if (_withdrawalDaysController.text.trim().isNotEmpty &&
                              int.tryParse(_withdrawalDaysController.text.trim()) != null &&
                              int.parse(_withdrawalDaysController.text.trim()) > 0 &&
                              _treatmentDate != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'health_withdrawal_note'.tr(args: [_withdrawalEndDate]),
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFFDC2626),
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_withdrawalDaysController.text.trim().isNotEmpty &&
                    int.tryParse(_withdrawalDaysController.text.trim()) != null &&
                    int.parse(_withdrawalDaysController.text.trim()) > 0)
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: context.errorBgColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: context.errorBorderColor)),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber,
                            color: Color(0xFFDC2626), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'health_withdrawal_note'.tr(args: [_withdrawalEndDate]),
                            style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF991B1B),
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String get _withdrawalEndDate {
    final days = int.tryParse(_withdrawalDaysController.text.trim()) ?? 0;
    if (days <= 0 || _treatmentDate == null) return '-';
    final end = _treatmentDate!.add(Duration(days: days));
    return '${end.day.toString().padLeft(2, '0')}/${end.month.toString().padLeft(2, '0')}/${end.year}';
  }

  Widget _buildDiagnosisCard() {
    return Container(
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.borderColor),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 2))
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: context.dividerColor))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: context.infoBgColor,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.health_and_safety,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('health_diagnosis'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: _buildTextInputRow(
                'health_diagnosis'.tr(),
                'health_diagnosis_hint'.tr(),
                _diagnosisController,
                Icons.assignment,
                maxLines: 2,
                isRequired: true),
          ),
        ],
      ),
    );
  }

  Widget _buildAdministrationCard() {
    return Container(
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.borderColor),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 2))
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: context.dividerColor))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: context.infoBgColor,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.schedule,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('health_admin_details'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                        child: _buildDateTimeInput(
                            'health_date'.tr(),
                            _treatmentDate == null
                                ? 'health_select_date'.tr()
                                : DateFormat('dd/MM/yyyy')
                                    .format(_treatmentDate!),
                            Icons.calendar_today,
                            _selectTreatmentDate)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildDateTimeInput(
                            'health_time'.tr(),
                            _treatmentTime == null
                                ? 'health_select_time'.tr()
                                : '${_treatmentTime!.hour.toString().padLeft(2, '0')}:${_treatmentTime!.minute.toString().padLeft(2, '0')}',
                            Icons.access_time,
                            _selectTreatmentTime)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: _buildDropdownRow(
                            'health_route'.tr(),
                            _selectedAdministrationRoute,
                            _administrationRoutes,
                            Icons.route,
                            (value) => setState(
                                () => _selectedAdministrationRoute = value!))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildDropdownRow(
                            'health_frequency'.tr(),
                            _selectedFrequency,
                            _frequencies,
                            Icons.repeat,
                            (value) =>
                                setState(() => _selectedFrequency = value!))),
                  ],
                ),
                const SizedBox(height: 12),
                _buildDropdownRow(
                    'health_duration'.tr(),
                    _selectedDuration,
                    _durations,
                    Icons.timer,
                    (value) => setState(() => _selectedDuration = value!)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFollowupCard() {
    return Container(
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.borderColor),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 2))
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: context.dividerColor))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: context.infoBgColor,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.follow_the_signs,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('health_followup'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('health_requires_followup'.tr(),
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: context.textPrimary)),
                          const SizedBox(height: 4),
                          Text(_requiresFollowup ? 'common_yes'.tr() : 'common_no'.tr(),
                              style: TextStyle(
                                  fontSize: 14,
                                  color: _requiresFollowup
                                      ? const Color(0xFF10B981)
                                      : context.textSecondary)),
                        ],
                      ),
                    ),
                    Switch(
                        value: _requiresFollowup,
                        onChanged: (value) =>
                            setState(() => _requiresFollowup = value),
                        activeColor: const Color(0xFF2563EB)),
                  ],
                ),
                if (_requiresFollowup) ...[
                  const SizedBox(height: 12),
                  _buildDateTimeInput(
                      'health_next_treatment_date'.tr(),
                      _nextTreatmentDate == null
                          ? 'health_select_date'.tr()
                          : DateFormat('dd/MM/yyyy')
                              .format(_nextTreatmentDate!),
                      Icons.calendar_today,
                      _selectNextTreatmentDate),
                  const SizedBox(height: 12),
                  _buildTextInputRow(
                      'health_followup_instructions'.tr(),
                      'health_followup_hint'.tr(),
                      _nextTreatmentController,
                      Icons.description,
                      maxLines: 2),
                ],
              ],
            ),
          ),
        ],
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
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 2))
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: context.dividerColor))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: context.infoBgColor,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.notes,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('health_notes'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextFormField(
              controller: _notesController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'health_notes_hint'.tr(),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: context.borderColor)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFF2563EB))),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownRow(String label, String value, List<String> items,
      IconData icon, ValueChanged<String?> onChanged) {
    return Row(
      children: [
        Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: context.iconBoxColor,
                borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 18, color: context.iconColor)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.textSecondary)),
              DropdownButton<String>(
                value: value,
                isExpanded: true,
                underline: const SizedBox(),
                items: items
                    .map((item) => DropdownMenuItem(
                        value: item,
                        child:
                            Text(item, style: const TextStyle(fontSize: 14))))
                    .toList(),
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTextInputRow(String label, String hint,
      TextEditingController controller, IconData icon,
      {int maxLines = 1, bool isRequired = false}) {
    return Row(
      children: [
        Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: context.iconBoxColor,
                borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 18, color: context.iconColor)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.textSecondary)),
                ),
                if (isRequired)
                  const Text(' *',
                      style: TextStyle(fontSize: 12, color: Color(0xFFEF4444))),
              ]),
              TextFormField(
                controller: controller,
                maxLines: maxLines,
                decoration: InputDecoration(
                    hintText: hint,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero),
                style: const TextStyle(fontSize: 14),
                validator: isRequired
                    ? (value) => (value == null || value.trim().isEmpty)
                        ? 'This field is required'
                        : null
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDateTimeInput(
      String label, String value, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
            border: Border.all(color: context.borderColor),
            borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: context.iconBoxColor,
                    borderRadius: BorderRadius.circular(6)),
                child: Icon(icon, size: 16, color: context.iconColor)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.textSecondary)),
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14, color: context.textPrimary)),
              ],
            )),
            const Icon(Icons.arrow_drop_down,
                size: 20, color: Color(0xFF9CA3AF)),
          ],
        ),
      ),
    );
  }

  Future<void> _selectTreatmentDate() async {
    final DateTime? picked = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime(2030));
    if (picked != null) setState(() => _treatmentDate = picked);
  }

  Future<void> _selectTreatmentTime() async {
    final TimeOfDay? picked =
        await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (picked != null) setState(() => _treatmentTime = picked);
  }

  Future<void> _selectNextTreatmentDate() async {
    final DateTime? picked = await showDatePicker(
        context: context,
        initialDate: DateTime.now().add(const Duration(days: 3)),
        firstDate: DateTime.now(),
        lastDate: DateTime(2030));
    if (picked != null) setState(() => _nextTreatmentDate = picked);
  }

  // ── OCR fill from vet prescription ───────────────────────────────────────
  void _applyOcrFields(Map<String, String> f) {
    setState(() {
      if (f['medication_name'] != null) _medicationNameController.text = f['medication_name']!;
      if (f['diagnosis']       != null) _diagnosisController.text       = f['diagnosis']!;
      if (f['batch_number']    != null) _batchNumberController.text     = f['batch_number']!;
      if (f['vet_name']        != null) _vetNameController.text         = f['vet_name']!;
      if (f['cost']            != null) _costController.text            = f['cost']!;
      if (f['withdrawal_days'] != null) _withdrawalDaysController.text  = f['withdrawal_days']!;
      if (f['dosage']          != null && _dosages.contains(f['dosage'])) _selectedDosage = f['dosage']!;
      if (f['treatment_type']  != null && _treatmentTypes.contains(f['treatment_type'])) _selectedTreatmentType = f['treatment_type']!;
    });
  }

  // ── Treatment templates ───────────────────────────────────────────────────
  static const _kTemplates = [
    {'label': 'Mastitis',           'icon': 0xE57B, 'color': 0xFFDC2626, 'treatment_type': 'Antibiotic',       'medication_name': 'Oxytetracycline',        'dosage': '10 ml', 'route': 'Intramuscular', 'frequency': 'Twice Daily', 'duration': '5 days', 'withdrawal': '7'},
    {'label': 'Foot & Mouth',       'icon': 0xE57A, 'color': 0xFFF59E0B, 'treatment_type': 'Anti-inflammatory','medication_name': 'Ibuprofen/Flunixin',      'dosage': '20 ml', 'route': 'Intramuscular', 'frequency': 'Once Daily',  'duration': '5 days', 'withdrawal': '3'},
    {'label': 'Bloat',              'icon': 0xE6A4, 'color': 0xFF7C3AED, 'treatment_type': 'Electrolytes',     'medication_name': 'Oral Drench',             'dosage': '50 ml', 'route': 'Oral',          'frequency': 'Once',        'duration': '1 day',  'withdrawal': '0'},
    {'label': 'Worms/Deworming',    'icon': 0xE6B1, 'color': 0xFF16A34A, 'treatment_type': 'Dewormer',         'medication_name': 'Albendazole',             'dosage': '20 ml', 'route': 'Oral',          'frequency': 'Once',        'duration': '1 day',  'withdrawal': '14'},
    {'label': 'Respiratory',        'icon': 0xE6D2, 'color': 0xFF0891B2, 'treatment_type': 'Antibiotic',       'medication_name': 'Penicillin',              'dosage': '10 ml', 'route': 'Intramuscular', 'frequency': 'Once Daily',  'duration': '5 days', 'withdrawal': '3'},
    {'label': 'Milk Fever',         'icon': 0xE6CC, 'color': 0xFFDB2777, 'treatment_type': 'Minerals',         'medication_name': 'Calcium Borogluconate',   'dosage': '100 ml','route': 'Intravenous',   'frequency': 'Once',        'duration': '1 day',  'withdrawal': '0'},
    {'label': 'Retained Placenta',  'icon': 0xE6D5, 'color': 0xFFD97706, 'treatment_type': 'Hormone Therapy',  'medication_name': 'Oxytocin',                'dosage': '10 ml', 'route': 'Intramuscular', 'frequency': 'Once',        'duration': '1 day',  'withdrawal': '0'},
    {'label': 'Tick/Parasite',      'icon': 0xE6A6, 'color': 0xFF65A30D, 'treatment_type': 'Antiparasitic',    'medication_name': 'Ivermectin',              'dosage': '10 ml', 'route': 'Subcutaneous',  'frequency': 'Once',        'duration': '1 day',  'withdrawal': '28'},
  ];

  void _applyTemplate(Map<String, Object> t) {
    setState(() {
      _medicationNameController.text = t['medication_name'] as String;
      _selectedTreatmentType         = t['treatment_type']  as String;
      _selectedDosage                = t['dosage']          as String;
      _selectedAdministrationRoute   = t['route']           as String;
      _selectedFrequency             = t['frequency']       as String;
      _selectedDuration              = t['duration']        as String;
      _withdrawalDaysController.text = t['withdrawal']      as String;
    });
  }

  Widget _buildTemplatesCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.dividerColor))),
          child: Row(children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.bolt, size: 20, color: Color(0xFFD97706)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Quick Templates', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary)),
              Text('Tap to auto-fill common treatments', style: TextStyle(fontSize: 12, color: context.textSecondary)),
            ])),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8, runSpacing: 8,
            children: _kTemplates.map((t) {
              final color = Color(t['color'] as int);
              return GestureDetector(
                onTap: () => _applyTemplate(t),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: color.withValues(alpha: 0.3)),
                  ),
                  child: Text(t['label'] as String,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
                ),
              );
            }).toList(),
          ),
        ),
      ]),
    );
  }

  Future<void> _scanAnimalQR() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()),
    );
    if (result == null || !mounted) return;
    setState(() {
      _selectedAnimal = result['tag_number'] ?? '';
      _selectedAnimalId = result['id'] ?? '';
      _selectedAnimalType = (result['is_calf'] == true) ? 'calf' : 'cow';
      _selectedAnimalTag = result['tag_number'] ?? '';
      _selectedAnimalBreed = result['breed'] ?? '';
      _selectedAnimalStatus = result['status'] ?? '';
      _selectedAnimalBlock = result['block_name'] ?? '';
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Scanned: ${result['tag_number']}'),
      backgroundColor: const Color(0xFF16A34A),
    ));
  }

  Future<void> _submitTreatment() async {
    if (_selectedAnimal.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('health_please_select_animal'.tr()),
          backgroundColor: const Color(0xFFEF4444)));
      return;
    }
    if (_medicationNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('health_please_enter_medication'.tr()),
          backgroundColor: const Color(0xFFEF4444)));
      return;
    }
    if (_diagnosisController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('health_please_enter_diagnosis'.tr()),
          backgroundColor: const Color(0xFFEF4444)));
      return;
    }
    if (_treatmentDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('health_please_select_date'.tr()),
          backgroundColor: const Color(0xFFEF4444)));
      return;
    }
    if (_treatmentTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('health_please_select_time'.tr()),
          backgroundColor: const Color(0xFFEF4444)));
      return;
    }

    setState(() => _submitting = true);

    try {
      final formattedTime =
          '${_treatmentTime!.hour.toString().padLeft(2, '0')}:${_treatmentTime!.minute.toString().padLeft(2, '0')}:00';
      final Map<String, dynamic> treatmentData = {};

      if (_selectedAnimalType == 'calf') {
        treatmentData['calf_id'] = _selectedAnimalId;
        treatmentData['calf_tag'] = _selectedAnimalTag;
      } else {
        treatmentData['cow_id'] = _selectedAnimalId;
        treatmentData['cow_tag'] = _selectedAnimalTag;
      }

      treatmentData.addAll({
        'treatment_type': _selectedTreatmentType,
        'medication_name': _medicationNameController.text.trim(),
        'diagnosis': _diagnosisController.text.trim(),
        'dosage': _selectedDosage,
        'administration_route': _selectedAdministrationRoute,
        'frequency': _selectedFrequency,
        'duration': _selectedDuration,
        'treatment_date': DateFormat('yyyy-MM-dd').format(_treatmentDate!),
        'treatment_time': formattedTime,
        'requires_followup': _requiresFollowup,
        'next_treatment_date': _requiresFollowup && _nextTreatmentDate != null
            ? DateFormat('yyyy-MM-dd').format(_nextTreatmentDate!)
            : null,
        'followup_instructions': _nextTreatmentController.text.trim().isNotEmpty
            ? _nextTreatmentController.text.trim()
            : null,
        'notes': _notesController.text.trim().isNotEmpty
            ? _notesController.text.trim()
            : null,
        if (_batchNumberController.text.trim().isNotEmpty)
          'batch_number': _batchNumberController.text.trim(),
        if (_vetNameController.text.trim().isNotEmpty)
          'vet_name': _vetNameController.text.trim(),
        if (_costController.text.trim().isNotEmpty)
          'cost': double.tryParse(_costController.text.trim()) ?? 0,
        if (_withdrawalDaysController.text.trim().isNotEmpty)
          'withdrawal_days': int.tryParse(_withdrawalDaysController.text.trim()) ?? 0,
      });

      treatmentData.removeWhere((key, value) => value == null);

      final result = await TreatmentApiService.submitTreatment(treatmentData);

      if (result['success'] == true) {
        // Save values needed for dialog BEFORE clearing
        final savedAnimal = _selectedAnimal;
        final savedType = _selectedTreatmentType;
        final savedMedName = _medicationNameController.text;
        final savedId = result['id'] ?? result['data']?['id'] ?? 'N/A';

        _clearForm(); // ← Clear form immediately on success

        if (!mounted) return;
        setState(() => _submitting = false);

        await _showSuccessDialog(savedAnimal, savedType, savedMedName, savedId);
      } else {
        throw Exception(result['message'] ?? 'Failed to save treatment');
      }
    } catch (e) {
      debugPrint('Error submitting treatment: $e');
      if (!mounted) return;
      setState(() => _submitting = false);
      _showErrorDialog('Failed to save treatment: $e');
    }
  }

  // ================================
  // CLEAR FORM — resets ALL fields
  // ================================
  void _clearForm() {
    setState(() {
      _selectedAnimal = '';
      _selectedAnimalId = '';
      _selectedAnimalType = '';
      _selectedAnimalTag = '';
      _selectedAnimalBreed = '';
      _selectedAnimalStatus = '';
      _selectedAnimalBlock = '';

      _selectedTreatmentType = 'Antibiotic';
      _selectedDosage = '10 ml';
      _selectedAdministrationRoute = 'Intramuscular';
      _selectedFrequency = 'Once Daily';
      _selectedDuration = '5 days';
      _treatmentDate = DateTime.now();
      _treatmentTime = TimeOfDay.now();
      _nextTreatmentDate = null;
      _requiresFollowup = false;

      _medicationNameController.clear();
      _diagnosisController.clear();
      _nextTreatmentController.clear();
      _notesController.clear();
      _searchController.clear();
      _batchNumberController.clear();
      _vetNameController.clear();
      _costController.clear();
      _withdrawalDaysController.clear();
    });
  }

  Future<void> _showSuccessDialog(
      String animal, String type, String medName, dynamic recordId) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: context.cardColor,
        surfaceTintColor: context.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                    color: context.successBorderColor,
                    borderRadius: BorderRadius.circular(35)),
                child: const Icon(Icons.check,
                    color: Color(0xFF16A34A), size: 36)),
            const SizedBox(height: 20),
            Text('health_saved_success'.tr(),
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary)),
            const SizedBox(height: 8),
            Text('health_saved_success'.tr(args: [animal]),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: context.textSecondary)),
            const SizedBox(height: 8),
            Text('health_treatment_type'.tr() + ': $type',
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2563EB))),
            const SizedBox(height: 8),
            Text('health_medication_name'.tr() + ': $medName',
                style: TextStyle(fontSize: 12, color: context.textSecondary)),
            const SizedBox(height: 8),
            Text('Record ID: #$recordId',
                style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF9CA3AF),
                    fontFamily: 'monospace')),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // close dialog
              Navigator.pop(context, true); // return to previous screen
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                minimumSize: const Size(double.infinity, 48)),
            child: Text('health_return_to_health'.tr(),
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String errorMessage) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.cardColor,
        surfaceTintColor: context.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                    color: context.errorBgColor,
                    borderRadius: BorderRadius.circular(35)),
                child: const Icon(Icons.error,
                    color: Color(0xFFDC2626), size: 36)),
            const SizedBox(height: 20),
            Text('health_save_failed'.tr(),
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary)),
            const SizedBox(height: 12),
            Text(
                errorMessage.length > 100
                    ? '${errorMessage.substring(0, 100)}...'
                    : errorMessage,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: context.textSecondary)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('common_cancel'.tr(),
                  style: TextStyle(color: context.textSecondary))),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _submitTreatment();
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3B82F6)),
            child: Text('common_retry'.tr(), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
