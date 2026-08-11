// lib/screens/health/add_treatment_screen.dart

import 'package:dfms/models/cow_model.dart';
import 'package:dfms/services/auth/api_client.dart';
import 'package:dfms/services/cow_api_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/treatment_api_service.dart';
import '../../utils/constants.dart';
import '../../widgets/animal_picker_scanner.dart';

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

  List<Map<String, dynamic>> _allCows = [];
  List<Map<String, dynamic>> _allCalves = [];
  List<Map<String, dynamic>> _allAnimals = [];
  List<Map<String, dynamic>> _searchResults = [];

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
    final query = _searchController.text.toLowerCase().trim();
    setState(() {
      if (query.isEmpty) {
        _searchResults = List.from(_allAnimals);
      } else {
        _searchResults = _allAnimals.where((animal) {
          final tag = animal['tag_number']?.toString().toLowerCase() ?? '';
          final breed = animal['breed']?.toString().toLowerCase() ?? '';
          final block = animal['block_name']?.toString().toLowerCase() ?? '';
          final status = animal['status']?.toString().toLowerCase() ?? '';
          final age = animal['age']?.toString().toLowerCase() ?? '';
          return tag.contains(query) ||
              breed.contains(query) ||
              block.contains(query) ||
              status.contains(query) ||
              age.contains(query);
        }).toList();
      }
    });
  }

  Future<void> _loadBlocks() async {
    try {
      final blocks = await CowApiService.getBlocks();
      for (var block in blocks) {
        _blockNames[block.id] = block.name;
      }
    } catch (_) {}
  }

  Future<List<dynamic>> _fetchCalves() async {
    try {
      final response = await ApiClient.get('/calves');
      final List<dynamic> data = response is List ? response : [];
      return data.map((calf) {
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
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _loadAnimalsFromApi() async {
    try {
      if (mounted) setState(() => _loadingAnimals = true);

      await _loadBlocks();

      final cowsFuture = CowApiService.getCows();
      final calvesFuture = _fetchCalves();
      final results = await Future.wait([cowsFuture, calvesFuture]);
      final cows = results[0] as List<CowData>;
      final calves = results[1] as List<Map<String, dynamic>>;

      final mappedCows = cows.map((cow) {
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
      }).toList();

      setState(() {
        _allCows = mappedCows;
        _allCalves = calves;
        _allAnimals = [...mappedCows, ...calves];
        _searchResults = List.from(_allAnimals);
        _loadingAnimals = false;
      });

      if (widget.animalId != null && widget.animalType != null) {
        _preSelectAnimal(widget.animalId!, widget.animalType!);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAnimals = false);
    }
  }

  void _preSelectAnimal(String animalId, String animalType) {
    final animal = _allAnimals.firstWhere(
      (a) =>
          a['id'] == animalId &&
          (animalType == 'calf' ? a['is_calf'] == true : a['is_calf'] == false),
      orElse: () => {},
    );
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
    setState(() => _searchResults = List.from(_allAnimals));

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
                      return Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.only(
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
                                  color: Colors.grey.shade300,
                                  borderRadius: BorderRadius.circular(2.5)),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 10),
                              child: Row(
                                children: [
                                  const Text('Search Animal',
                                      style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF1E293B))),
                                  const Spacer(),
                                  IconButton(
                                      icon: const Icon(Icons.close,
                                          color: Color(0xFF6B7280)),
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
                                    const Padding(
                                        padding: EdgeInsets.only(left: 16),
                                        child: Icon(Icons.search,
                                            color: Color(0xFF6B7280))),
                                    Expanded(
                                      child: TextField(
                                        controller: _searchController,
                                        autofocus: true,
                                        onChanged: (value) {
                                          setState(() {
                                            final query =
                                                value.toLowerCase().trim();
                                            if (query.isEmpty) {
                                              _searchResults =
                                                  List.from(_allAnimals);
                                            } else {
                                              _searchResults =
                                                  _allAnimals.where((animal) {
                                                final tag = animal['tag_number']
                                                        ?.toString()
                                                        .toLowerCase() ??
                                                    '';
                                                final breed = animal['breed']
                                                        ?.toString()
                                                        .toLowerCase() ??
                                                    '';
                                                final block =
                                                    animal['block_name']
                                                            ?.toString()
                                                            .toLowerCase() ??
                                                        '';
                                                final status = animal['status']
                                                        ?.toString()
                                                        .toLowerCase() ??
                                                    '';
                                                final age = animal['age']
                                                        ?.toString()
                                                        .toLowerCase() ??
                                                    '';
                                                return tag.contains(query) ||
                                                    breed.contains(query) ||
                                                    block.contains(query) ||
                                                    status.contains(query) ||
                                                    age.contains(query);
                                              }).toList();
                                            }
                                          });
                                        },
                                        decoration: InputDecoration(
                                          hintText:
                                              'Search by tag, breed, block, status...',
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
                                                    setState(() =>
                                                        _searchResults =
                                                            List.from(
                                                                _allAnimals));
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
                                        ? '${_allAnimals.length} animals'
                                        : '${_searchResults.length} animals found',
                                    style: const TextStyle(
                                        fontSize: 14, color: Color(0xFF6B7280)),
                                  ),
                                  const Spacer(),
                                  if (_searchController.text.isNotEmpty)
                                    GestureDetector(
                                      onTap: () {
                                        _searchController.clear();
                                        setState(() => _searchResults =
                                            List.from(_allAnimals));
                                      },
                                      child: const Text('Clear',
                                          style: TextStyle(
                                              fontSize: 14,
                                              color: Color(0xFF2563EB),
                                              fontWeight: FontWeight.w500)),
                                    ),
                                ],
                              ),
                            ),
                            const Divider(height: 1, thickness: 1),
                            Expanded(
                              child: _allAnimals.isEmpty
                                  ? _buildEmptyState()
                                  : _searchResults.isEmpty &&
                                          _searchController.text.isNotEmpty
                                      ? _buildNoResults(_searchController.text)
                                      : ListView.builder(
                                          controller: scrollController,
                                          padding:
                                              const EdgeInsets.only(bottom: 20),
                                          itemCount: _searchResults.length,
                                          itemBuilder: (context, index) {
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
                                        ),
                            ),
                          ],
                        ),
                      );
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
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF111827)));
      }
      final lowerText = text.toLowerCase();
      final lowerQuery = query.toLowerCase();
      final index = lowerText.indexOf(lowerQuery);
      if (index == -1)
        return Text(text,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF111827)));
      return RichText(
        text: TextSpan(children: [
          TextSpan(
              text: text.substring(0, index),
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF111827))),
          TextSpan(
              text: text.substring(index, index + query.length),
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2563EB),
                  backgroundColor: Color(0xFFEFF6FF))),
          TextSpan(
              text: text.substring(index + query.length),
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF111827))),
        ]),
      );
    }

    return Material(
      color: isSelected ? const Color(0xFFEFF6FF) : Colors.transparent,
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
                        : Colors.grey.shade600,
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
                                    color: const Color(0xFFFEF3C7),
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
                        style: const TextStyle(
                            fontSize: 14, color: Color(0xFF6B7280))),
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
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF6B7280),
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
          const Text('No animals available',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151))),
          const SizedBox(height: 8),
          const Text('Add cows or calves to the system first',
              style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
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
            child: const Text('Refresh'),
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
          Text('No results for "$query"',
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151))),
          const SizedBox(height: 8),
          const Text('Try different search terms',
              style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              _searchController.clear();
              setState(() => _searchResults = List.from(_allAnimals));
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8))),
            child: const Text('Show All Animals'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
            onPressed: () => Navigator.pop(context)),
        title: const Text('Add Treatment Record',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B))),
        actions: [
          IconButton(
              icon: const Icon(Icons.qr_code_scanner, color: Color(0xFF1E293B)),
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
                        child: const Text('SAVE TREATMENT RECORD',
                            style: TextStyle(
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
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
                    Border(bottom: BorderSide(color: const Color(0xFFF3F4F6)))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.pets,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Select Animal',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827))),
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
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF374151))),
                              if (_selectedAnimalBreed.isNotEmpty)
                                Text(
                                    '$_selectedAnimalBreed • $_selectedAnimalStatus',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF6B7280))),
                            ]),
                      if (_selectedAnimal.isEmpty)
                        const Text('No animal selected',
                            style: TextStyle(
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
                        color: const Color(0xFFF9FAFB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE5E7EB))),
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
                                  ? 'Tap to search and select an animal...'
                                  : _selectedAnimal,
                              style: TextStyle(
                                  fontSize: 14,
                                  color: _selectedAnimal.isEmpty
                                      ? const Color(0xFF9CA3AF)
                                      : const Color(0xFF111827),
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
                        color: const Color(0xFFF0FDF4),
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
                                        style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF111827))),
                                  ),
                                  const SizedBox(width: 8),
                                  if (isCalfSelected)
                                    Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFFFEF3C7),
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
                                  style: const TextStyle(
                                      fontSize: 14, color: Color(0xFF6B7280))),
                              const SizedBox(height: 4),
                              Text('Block: $_selectedAnimalBlock',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12, color: Color(0xFF6B7280))),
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
                    _allAnimals.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _openSearchBottomSheet,
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0))),
                      child: const Column(
                        children: [
                          Icon(Icons.pets_outlined,
                              size: 40, color: Color(0xFF94A3B8)),
                          SizedBox(height: 12),
                          Text('Select an Animal',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF64748B))),
                          SizedBox(height: 4),
                          Text(
                              'Tap above to search and select a cow or calf for treatment',
                              textAlign: TextAlign.center,
                              style: TextStyle(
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
        return const Color(0xFFDCFCE7);
      case 'pregnant':
        return const Color(0xFFFEF3C7);
      case 'dry':
        return const Color(0xFFE5E7EB);
      case 'calf':
        return const Color(0xFFDBEAFE);
      case 'sick':
        return const Color(0xFFFEE2E2);
      case 'healthy':
        return const Color(0xFFDCFCE7);
      default:
        return const Color(0xFFF3F4F6);
    }
  }

  Color _getStatusTextColor(String status) {
    switch (status.toLowerCase()) {
      case 'lactating':
        return const Color(0xFF166534);
      case 'pregnant':
        return const Color(0xFF92400E);
      case 'dry':
        return const Color(0xFF374151);
      case 'calf':
        return const Color(0xFF1E40AF);
      case 'sick':
        return const Color(0xFFDC2626);
      case 'healthy':
        return const Color(0xFF166534);
      default:
        return const Color(0xFF6B7280);
    }
  }

  Widget _buildTreatmentDetailsCard() {
    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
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
                    Border(bottom: BorderSide(color: const Color(0xFFF3F4F6)))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.medical_services,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Treatment Details',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF111827))),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDropdownRow(
                    'Treatment Type',
                    _selectedTreatmentType,
                    _treatmentTypes,
                    Icons.category,
                    (value) => setState(() => _selectedTreatmentType = value!)),
                const SizedBox(height: 12),
                _buildTextInputRow(
                    'Medication Name',
                    'e.g., Amoxicillin, Ivermectin',
                    _medicationNameController,
                    Icons.medication,
                    isRequired: true),
                const SizedBox(height: 12),
                _buildDropdownRow(
                    'Dosage',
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
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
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
            decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.verified_user,
                        size: 20, color: Color(0xFFD97706))),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Compliance & Traceability',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827))),
                      SizedBox(height: 2),
                      Text('Batch, vet, cost & withdrawal period',
                          style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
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
                            'Batch / Lot Number',
                            'e.g., BN-20240501',
                            _batchNumberController,
                            Icons.numbers)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildTextInputRow(
                            'Vet / Administered By',
                            'e.g., Dr. Sharma',
                            _vetNameController,
                            Icons.person)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: _buildTextInputRow(
                            'Cost (₹)',
                            '0.00',
                            _costController,
                            Icons.currency_rupee)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTextInputRow(
                              'Withdrawal (days)',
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
                                'Milk withheld until: ${_withdrawalEndDate}',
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
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFECACA))),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber,
                            color: Color(0xFFDC2626), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Milk from this animal must NOT enter the bulk tank until ${_withdrawalEndDate}.',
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
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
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
                    Border(bottom: BorderSide(color: const Color(0xFFF3F4F6)))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.health_and_safety,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Diagnosis & Condition',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF111827))),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: _buildTextInputRow(
                'Diagnosis / Condition',
                'e.g., Mastitis, Lameness, Respiratory Infection',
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
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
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
                    Border(bottom: BorderSide(color: const Color(0xFFF3F4F6)))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.schedule,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Administration Details',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF111827))),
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
                            'Date',
                            _treatmentDate == null
                                ? 'Select date'
                                : DateFormat('dd/MM/yyyy')
                                    .format(_treatmentDate!),
                            Icons.calendar_today,
                            _selectTreatmentDate)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildDateTimeInput(
                            'Time',
                            _treatmentTime == null
                                ? 'Select time'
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
                            'Route',
                            _selectedAdministrationRoute,
                            _administrationRoutes,
                            Icons.route,
                            (value) => setState(
                                () => _selectedAdministrationRoute = value!))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildDropdownRow(
                            'Frequency',
                            _selectedFrequency,
                            _frequencies,
                            Icons.repeat,
                            (value) =>
                                setState(() => _selectedFrequency = value!))),
                  ],
                ),
                const SizedBox(height: 12),
                _buildDropdownRow(
                    'Duration',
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
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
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
                    Border(bottom: BorderSide(color: const Color(0xFFF3F4F6)))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.follow_the_signs,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Follow-up',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF111827))),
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
                          const Text('Requires Follow-up',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF111827))),
                          const SizedBox(height: 4),
                          Text(_requiresFollowup ? 'Yes' : 'No',
                              style: TextStyle(
                                  fontSize: 14,
                                  color: _requiresFollowup
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF6B7280))),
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
                      'Next Treatment Date',
                      _nextTreatmentDate == null
                          ? 'Select date'
                          : DateFormat('dd/MM/yyyy')
                              .format(_nextTreatmentDate!),
                      Icons.calendar_today,
                      _selectNextTreatmentDate),
                  const SizedBox(height: 12),
                  _buildTextInputRow(
                      'Follow-up Instructions',
                      'e.g., Monitor temperature, Check wound daily',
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
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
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
                    Border(bottom: BorderSide(color: const Color(0xFFF3F4F6)))),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.notes,
                        size: 20, color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Additional Notes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF111827))),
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
                hintText:
                    'Enter any additional notes, observations, or special instructions...',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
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
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 18, color: const Color(0xFF6B7280))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF6B7280))),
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
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 18, color: const Color(0xFF6B7280))),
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
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6B7280))),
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
            border: Border.all(color: const Color(0xFFE5E7EB)),
            borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(6)),
                child: Icon(icon, size: 16, color: const Color(0xFF6B7280))),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF6B7280))),
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, color: Color(0xFF111827))),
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select an animal first'),
          backgroundColor: Color(0xFFEF4444)));
      return;
    }
    if (_medicationNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please enter medication name'),
          backgroundColor: Color(0xFFEF4444)));
      return;
    }
    if (_diagnosisController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please enter diagnosis/condition'),
          backgroundColor: Color(0xFFEF4444)));
      return;
    }
    if (_treatmentDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select treatment date'),
          backgroundColor: Color(0xFFEF4444)));
      return;
    }
    if (_treatmentTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select treatment time'),
          backgroundColor: Color(0xFFEF4444)));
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
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(35)),
                child: const Icon(Icons.check,
                    color: Color(0xFF16A34A), size: 36)),
            const SizedBox(height: 20),
            const Text('Treatment Saved Successfully!',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B))),
            const SizedBox(height: 8),
            Text('Treatment record for $animal has been saved.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
            const SizedBox(height: 8),
            Text('Treatment Type: $type',
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2563EB))),
            const SizedBox(height: 8),
            Text('Medication: $medName',
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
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
            child: const Text('Return to Health',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String errorMessage) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(35)),
                child: const Icon(Icons.error,
                    color: Color(0xFFDC2626), size: 36)),
            const SizedBox(height: 20),
            const Text('Save Failed',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B))),
            const SizedBox(height: 12),
            Text(
                errorMessage.length > 100
                    ? '${errorMessage.substring(0, 100)}...'
                    : errorMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel',
                  style: TextStyle(color: Color(0xFF6B7280)))),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _submitTreatment();
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3B82F6)),
            child: const Text('Retry', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
