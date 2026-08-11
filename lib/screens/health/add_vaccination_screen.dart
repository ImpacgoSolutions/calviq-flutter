// lib/screens/health/add_vaccination_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dfms/services/cow_api_service.dart';
import 'package:dfms/models/cow_model.dart';
import 'package:dfms/models/block_model.dart';
import '../../utils/constants.dart';
import '../../services/auth/api_client.dart';
import '../../widgets/animal_picker_scanner.dart';

class AddVaccinationScreen extends StatefulWidget {
  const AddVaccinationScreen({super.key});

  @override
  State<AddVaccinationScreen> createState() => _AddVaccinationScreenState();
}

class _AddVaccinationScreenState extends State<AddVaccinationScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _vaccineNameController = TextEditingController();
  final TextEditingController _diseaseController = TextEditingController();
  final TextEditingController _manufacturerController = TextEditingController();
  final TextEditingController _batchNumberController = TextEditingController();
  final TextEditingController _dosageController = TextEditingController();
  final TextEditingController _routeController = TextEditingController();
  final TextEditingController _remarksController = TextEditingController();
  final TextEditingController _animalSearchController = TextEditingController();

  String? _selectedVaccineType;
  String? _selectedAnimalCategory;
  String? _selectedAdministrator;
  String _selectedStatus = 'Scheduled';

  DateTime? _scheduledDate;
  DateTime? _administeredDate;
  DateTime? _nextDueDate;

  List<Block> _allBlocks = [];
  List<Map<String, dynamic>> _allAnimals = [];
  List<String> _selectedBlocks = [];
  List<Map<String, dynamic>> _selectedAnimals = [];
  List<Map<String, dynamic>> _searchResults = [];

  bool _boosterRequired = false;
  bool _hasSideEffects = false;
  bool _loadingBlocks = true;
  bool _loadingAnimals = true;
  bool _submitting = false;

  final List<String> _vaccineTypes = [
    'Live Vaccine',
    'Killed Vaccine',
    'Toxoid',
    'Subunit Vaccine',
    'DNA Vaccine',
    'Vector Vaccine'
  ];

  final List<String> _animalCategories = [
    'All Animals',
    'Adult Cows',
    'Calves (0-6 months)',
    'Calves (6-12 months)',
    'Heifers',
    'Bulls',
    'Pregnant Cows',
    'Lactating Cows'
  ];

  final List<String> _administrators = [
    'Dr. Sharma',
    'Dr. Patel',
    'Dr. Singh',
    'Dr. Verma',
    'Farm Staff',
    'External Vet'
  ];

  final List<String> _statusOptions = [
    'Scheduled',
    'Administered',
    'Missed',
    'Cancelled'
  ];

  @override
  void initState() {
    super.initState();
    _animalSearchController.addListener(_onAnimalSearchChanged);
    _loadData();
  }

  @override
  void dispose() {
    _vaccineNameController.dispose();
    _diseaseController.dispose();
    _manufacturerController.dispose();
    _batchNumberController.dispose();
    _dosageController.dispose();
    _routeController.dispose();
    _remarksController.dispose();
    _animalSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    await Future.wait([_loadBlocks(), _loadAnimals()]);
  }

  Future<void> _loadBlocks() async {
    final blocks = await CowApiService.getBlocks();
    if (!mounted) return;
    setState(() {
      _allBlocks = blocks;
      _loadingBlocks = false;
    });
  }

  Future<void> _loadAnimals() async {
    try {
      setState(() => _loadingAnimals = true);
      final cowsFuture = CowApiService.getCows();
      final calvesFuture = _fetchCalves();
      final results = await Future.wait([cowsFuture, calvesFuture]);
      final cows = results[0] as List<CowData>;
      final calves = results[1] as List<Map<String, dynamic>>;

      final List<Map<String, dynamic>> cowMaps = cows.map((cow) {
        String blockName = _allBlocks
            .firstWhere((b) => b.id == cow.blockId,
                orElse: () => Block(
                    id: '', name: 'No block assigned', animalCount: 0, capacity: 0))
            .name;
        if (cow.blockId.isEmpty) blockName = 'No Block';
        return {
          'id': cow.id,
          'tagNumber': cow.tagNumber,
          'breed': cow.breed,
          'age': cow.age,
          'status': cow.status,
          'blockId': cow.blockId,
          'blockName': blockName,
          'isCalf': false
        };
      }).toList();

      setState(() {
        _allAnimals = [...cowMaps, ...calves];
        _searchResults = List.from(_allAnimals);
        _loadingAnimals = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingAnimals = false);
    }
  }

  Future<List<Map<String, dynamic>>> _fetchCalves() async {
    try {
      final response = await ApiClient.get('/calves');
      final List<dynamic> data = response is List ? response : [];
      return data.map((calf) {
        String blockName = _allBlocks
            .firstWhere((b) => b.id == calf['block_id']?.toString(),
                orElse: () => Block(
                    id: '', name: 'No block assigned', animalCount: 0, capacity: 0))
            .name;
        if (calf['block_id'] == null || calf['block_id'].toString().isEmpty) {
          blockName = 'No Block';
        }
        return {
          'id': calf['id']?.toString() ?? '',
          'tagNumber': calf['tag_number']?.toString() ?? 'N/A',
          'breed': calf['breed']?.toString() ?? 'Calf',
          'age': calf['age'] != null ? int.tryParse(calf['age'].toString()) : 0,
          'status': calf['status']?.toString() ?? 'Calf',
          'blockId': calf['block_id']?.toString() ?? '',
          'blockName': blockName,
          'isCalf': true
        };
      }).toList();
    } catch (_) {
      return [];
    }
  }


  void _onAnimalSearchChanged() {
    final query = _animalSearchController.text.toLowerCase().trim();
    if (query.isEmpty) {
      setState(() => _searchResults = List.from(_allAnimals));
      return;
    }
    setState(() {
      _searchResults = _allAnimals.where((animal) {
        final tag = animal['tagNumber'].toString().toLowerCase();
        final breed = animal['breed'].toString().toLowerCase();
        final status = animal['status'].toString().toLowerCase();
        final age = animal['age'].toString();
        return tag.contains(query) ||
            breed.contains(query) ||
            status.contains(query) ||
            age.contains(query);
      }).toList();
    });
  }

  void _toggleAnimalSelection(Map<String, dynamic> animal) {
    setState(() {
      if (_selectedAnimals.contains(animal))
        _selectedAnimals.remove(animal);
      else
        _selectedAnimals.add(animal);
    });
  }

  void _toggleBlockSelection(String blockName) {
    setState(() {
      if (_selectedBlocks.contains(blockName))
        _selectedBlocks.remove(blockName);
      else
        _selectedBlocks.add(blockName);
    });
  }

  Future<void> _selectDate(
      BuildContext context, Function(DateTime) onSelected) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(
          data: ThemeData.light().copyWith(
              colorScheme: const ColorScheme.light(
                  primary: Color(0xFF15803D), onPrimary: Colors.white)),
          child: child!),
    );
    if (picked != null) onSelected(picked);
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate()) {
      if (_scheduledDate == null) {
        _showSnackBar('Please select scheduled date');
        return;
      }
      setState(() => _submitting = true);

      try {
        final List<Map<String, dynamic>> cowsToSend = [];
        final List<Map<String, dynamic>> calvesToSend = [];

        for (var animal in _selectedAnimals) {
          if (animal['isCalf'] == true) {
            calvesToSend.add(
                {'calf_id': animal['id'], 'calf_tag': animal['tagNumber']});
          } else {
            cowsToSend
                .add({'cow_id': animal['id'], 'cow_tag': animal['tagNumber']});
          }
        }

        final vaccinationData = {
          'vaccineName': _vaccineNameController.text.trim(),
          'disease': _diseaseController.text.trim(),
          'vaccineType': _selectedVaccineType,
          'animalCategory': _selectedAnimalCategory,
          'manufacturer': _manufacturerController.text.trim().isEmpty
              ? null
              : _manufacturerController.text.trim(),
          'batchNumber': _batchNumberController.text.trim().isEmpty
              ? null
              : _batchNumberController.text.trim(),
          'dosage': _dosageController.text.trim().isEmpty
              ? null
              : _dosageController.text.trim(),
          'route': _routeController.text.trim().isEmpty
              ? null
              : _routeController.text.trim(),
          'scheduledDate': DateFormat('yyyy-MM-dd').format(_scheduledDate!),
          'administeredDate': _administeredDate != null
              ? DateFormat('yyyy-MM-dd').format(_administeredDate!)
              : null,
          'nextDueDate': _nextDueDate != null
              ? DateFormat('yyyy-MM-dd').format(_nextDueDate!)
              : null,
          'administrator': _selectedAdministrator,
          'status': _selectedStatus,
          'blocks': _selectedBlocks,
          'cows': cowsToSend.isNotEmpty ? cowsToSend : null,
          'calves': calvesToSend.isNotEmpty ? calvesToSend : null,
          'boosterRequired': _boosterRequired,
          'hasSideEffects': _hasSideEffects,
          'remarks': _remarksController.text.trim().isEmpty
              ? null
              : _remarksController.text.trim(),
        };
        vaccinationData.removeWhere(
            (key, value) => value == null || (value is List && value.isEmpty));

        // Save values needed for dialog BEFORE clearing
        final savedVaccineName = _vaccineNameController.text;
        final savedScheduled = _scheduledDate!;
        final savedAnimalCount = _selectedAnimals.length;
        final savedBlockCount = _selectedBlocks.length;

        final result = await ApiClient.post(ApiConstants.vaccinations, vaccinationData);

        if (!mounted) return;

        if (result is Map && result['queued'] == true) {
          _clearForm();
          setState(() => _submitting = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Saved offline — will sync when reconnected'),
            backgroundColor: Color(0xFF92400E),
            duration: Duration(seconds: 4),
          ));
        } else {
          _clearForm();
          await _showSuccessDialog({}, savedVaccineName,
              savedScheduled, savedAnimalCount, savedBlockCount);
        }
      } catch (e) {
        if (mounted) _showErrorDialog('Failed to save vaccination. Please try again.');
      } finally {
        if (mounted) setState(() => _submitting = false);
      }
    }
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  // ================================
  // CLEAR FORM — resets ALL fields
  // ================================
  void _clearForm() {
    _formKey.currentState?.reset();
    setState(() {
      _selectedVaccineType = null;
      _selectedAnimalCategory = null;
      _selectedAdministrator = null;
      _selectedStatus = 'Scheduled';
      _scheduledDate = null;
      _administeredDate = null;
      _nextDueDate = null;
      _selectedBlocks.clear();
      _selectedAnimals.clear();
      _boosterRequired = false;
      _hasSideEffects = false;
    });
    _vaccineNameController.clear();
    _diseaseController.clear();
    _manufacturerController.clear();
    _batchNumberController.clear();
    _dosageController.clear();
    _routeController.clear();
    _remarksController.clear();
    _animalSearchController.clear();
    _searchResults = List.from(_allAnimals);
  }

  void _openAnimalSelectionModal() {
    _animalSearchController.clear();
    _searchResults = List.from(_allAnimals);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                color: Colors.black.withOpacity(0.4),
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
                                topRight: Radius.circular(20))),
                        child: Column(
                          children: [
                            Container(
                                width: 40,
                                height: 5,
                                margin:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                    color: Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(2.5))),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 10),
                              child: Row(children: [
                                const Expanded(
                                  child: Text('Select Animals',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF1E293B))),
                                ),
                                IconButton(
                                    icon: const Icon(Icons.qr_code_scanner),
                                    onPressed: _scanAnimalQR),
                                IconButton(
                                    icon: const Icon(Icons.close),
                                    onPressed: () => Navigator.pop(context)),
                              ]),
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
                                        controller: _animalSearchController,
                                        autofocus: true,
                                        onChanged: (_) {
                                          _onAnimalSearchChanged();
                                          setModalState(() {});
                                        },
                                        decoration: InputDecoration(
                                          hintText:
                                              'Search by tag, breed, status...',
                                          border: InputBorder.none,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 16, vertical: 16),
                                          suffixIcon: _animalSearchController
                                                  .text.isNotEmpty
                                              ? IconButton(
                                                  icon: const Icon(Icons.clear),
                                                  onPressed: () {
                                                    _animalSearchController
                                                        .clear();
                                                    _onAnimalSearchChanged();
                                                    setModalState(() {});
                                                  })
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Divider(height: 1),
                            Expanded(
                              child: _searchResults.isEmpty
                                  ? const Center(
                                      child: Text("No animals found"))
                                  : ListView.builder(
                                      controller: scrollController,
                                      itemCount: _searchResults.length,
                                      itemBuilder: (context, index) {
                                        final animal = _searchResults[index];
                                        final isSelected =
                                            _selectedAnimals.contains(animal);
                                        return _buildAnimalListItem(
                                            animal, isSelected, () {
                                          setModalState(() =>
                                              _toggleAnimalSelection(animal));
                                          setState(() {});
                                        });
                                      },
                                    ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: () => Navigator.pop(context),
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF15803D),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14)),
                                  child: const Text('Confirm Selection',
                                      style: TextStyle(color: Colors.white)),
                                ),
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
      Map<String, dynamic> animal, bool isSelected, VoidCallback onTap) {
    final isCalf = animal['isCalf'] == true;
    final statusColor = _getStatusColor(animal['status']);
    return ListTile(
      leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8)),
          child: Center(
              child: Icon(isCalf ? Icons.egg : Icons.pets,
                  color: statusColor, size: 20))),
      title: Row(children: [
        Flexible(
          child: Text(animal['tagNumber'],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF111827))),
        ),
        const SizedBox(width: 8),
        if (isCalf)
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(4)),
              child: const Text('Calf',
                  style: TextStyle(
                      fontSize: 10,
                      color: Color(0xFFD97706),
                      fontWeight: FontWeight.w600))),
      ]),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${animal['breed']} • ${animal['age'] ?? "N/A"} years',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        const SizedBox(height: 2),
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: statusColor.withOpacity(0.3))),
            child: Text(animal['status'],
                style: TextStyle(
                    fontSize: 10,
                    color: statusColor,
                    fontWeight: FontWeight.w600))),
      ]),
      trailing: Checkbox(
          value: isSelected,
          onChanged: (_) => onTap(),
          activeColor: const Color(0xFF15803D)),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'lactating':
        return const Color(0xFF16A34A);
      case 'pregnant':
        return const Color(0xFF8B5CF6);
      case 'dry':
        return const Color(0xFFF59E0B);
      case 'calf':
        return const Color(0xFF3B82F6);
      case 'sick':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF6B7280);
    }
  }

  Future<void> _scanAnimalQR() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()),
    );
    if (result == null || !mounted) return;
    // Convert snake_case scanner result to camelCase format used by this screen
    final animal = {
      'id': result['id'],
      'tagNumber': result['tag_number'],
      'breed': result['breed'],
      'age': int.tryParse(result['age']?.toString() ?? '0') ?? 0,
      'status': result['status'],
      'blockId': result['block_id'],
      'blockName': result['block_name'],
      'isCalf': result['is_calf'],
    };
    setState(() {
      if (!_selectedAnimals.any((a) => a['id'] == animal['id'])) {
        _selectedAnimals.add(animal);
      }
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Added: ${result['tag_number']}'),
        backgroundColor: const Color(0xFF16A34A),
      ));
    }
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
        title: const Text('Add Vaccination',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B))),
        actions: [
          IconButton(
              icon: const Icon(Icons.save, color: Color(0xFF15803D)),
              onPressed: _submitting ? null : _submitForm)
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSectionCard(title: 'Basic Information', children: [
                _buildFormField(
                    controller: _vaccineNameController,
                    label: 'Vaccine Name*',
                    hintText: 'e.g., FMD Vaccine',
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null),
                const SizedBox(height: 12),
                _buildFormField(
                    controller: _diseaseController,
                    label: 'Disease/Pathogen*',
                    hintText: 'e.g., Foot & Mouth Disease',
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null),
                const SizedBox(height: 12),
                _buildDropdown(
                    label: 'Vaccine Type*',
                    value: _selectedVaccineType,
                    hintText: 'Select',
                    items: _vaccineTypes,
                    onChanged: (v) => setState(() => _selectedVaccineType = v),
                    validator: (v) => v == null ? 'Required' : null),
                const SizedBox(height: 12),
                _buildDropdown(
                    label: 'Animal Category*',
                    value: _selectedAnimalCategory,
                    hintText: 'Select',
                    items: _animalCategories,
                    onChanged: (v) =>
                        setState(() => _selectedAnimalCategory = v),
                    validator: (v) => v == null ? 'Required' : null),
              ]),
              const SizedBox(height: 16),
              _buildSectionCard(title: 'Vaccine Details', children: [
                _buildFormField(
                    controller: _manufacturerController,
                    label: 'Manufacturer',
                    hintText: 'e.g., Indian Immunologicals'),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: _buildFormField(
                          controller: _batchNumberController,
                          label: 'Batch Number',
                          hintText: 'e.g., BATCH-001')),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _buildFormField(
                          controller: _dosageController,
                          label: 'Dosage',
                          hintText: 'e.g., 2ml')),
                ]),
                const SizedBox(height: 12),
                _buildFormField(
                    controller: _routeController,
                    label: 'Route of Administration',
                    hintText: 'e.g., Intramuscular'),
              ]),
              const SizedBox(height: 16),
              _buildSectionCard(title: 'Schedule Dates', children: [
                _buildDateField(
                    label: 'Scheduled Date*',
                    date: _scheduledDate,
                    hintText: 'Select date',
                    onTap: () => _selectDate(
                        context, (d) => setState(() => _scheduledDate = d)),
                    validator: (_) =>
                        _scheduledDate == null ? 'Required' : null),
                const SizedBox(height: 12),
                _buildDateField(
                    label: 'Administered Date',
                    date: _administeredDate,
                    hintText: 'Select date',
                    onTap: () => _selectDate(
                        context, (d) => setState(() => _administeredDate = d))),
                const SizedBox(height: 12),
                _buildDateField(
                    label: 'Next Due Date',
                    date: _nextDueDate,
                    hintText: 'Select date',
                    onTap: () => _selectDate(
                        context, (d) => setState(() => _nextDueDate = d))),
              ]),
              const SizedBox(height: 16),
              _buildSectionCard(title: 'Administration Details', children: [
                _buildDropdown(
                    label: 'Administered By',
                    value: _selectedAdministrator,
                    hintText: 'Select',
                    items: _administrators,
                    onChanged: (v) =>
                        setState(() => _selectedAdministrator = v)),
                const SizedBox(height: 12),
                _buildDropdown(
                    label: 'Status*',
                    value: _selectedStatus,
                    hintText: 'Select',
                    items: _statusOptions,
                    onChanged: (v) => setState(() => _selectedStatus = v!),
                    validator: (v) => v == null ? 'Required' : null),
              ]),
              const SizedBox(height: 16),
              _buildSectionCard(title: 'Target Animals', children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Text('Select Blocks',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    if (_loadingBlocks)
                      const Padding(
                          padding: EdgeInsets.only(left: 8),
                          child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2)))
                  ]),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _allBlocks.map((block) {
                      final isSelected = _selectedBlocks.contains(block.name);
                      return FilterChip(
                        label: Text(block.name),
                        selected: isSelected,
                        onSelected: (_) => _toggleBlockSelection(block.name),
                        selectedColor: const Color(0xFF15803D).withOpacity(0.1),
                        backgroundColor: const Color(0xFFF9FAFB),
                        labelStyle: TextStyle(
                            color: isSelected
                                ? const Color(0xFF15803D)
                                : const Color(0xFF6B7280)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                                color: isSelected
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFFE5E7EB))),
                      );
                    }).toList(),
                  ),
                  if (_selectedBlocks.isNotEmpty)
                    Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                            'Selected: ${_selectedBlocks.length} block(s)',
                            style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF15803D),
                                fontWeight: FontWeight.w600))),
                ]),
                const SizedBox(height: 16),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Text('Select Individual Animals (Optional)',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    if (_loadingAnimals)
                      const Padding(
                          padding: EdgeInsets.only(left: 8),
                          child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2)))
                  ]),
                  const SizedBox(height: 8),
                  if (_selectedAnimals.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _selectedAnimals.map((animal) {
                        final isCalf = animal['isCalf'] == true;
                        return Chip(
                          label: Text(animal['tagNumber']),
                          onDeleted: () => _toggleAnimalSelection(animal),
                          deleteIcon: const Icon(Icons.close, size: 16),
                          backgroundColor:
                              const Color(0xFF15803D).withOpacity(0.1),
                          labelStyle: const TextStyle(color: Color(0xFF15803D)),
                          avatar:
                              isCalf ? const Icon(Icons.egg, size: 16) : null,
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: _openAnimalSelectionModal,
                    child: Container(
                      decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE5E7EB))),
                      child: Row(children: [
                        const Padding(
                            padding: EdgeInsets.only(left: 16),
                            child:
                                Icon(Icons.search, color: Color(0xFF9CA3AF))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                              _selectedAnimals.isEmpty
                                  ? 'Tap to search and select animals...'
                                  : '${_selectedAnimals.length} animal(s) selected',
                              style: TextStyle(
                                  fontSize: 14,
                                  color: _selectedAnimals.isEmpty
                                      ? const Color(0xFF9CA3AF)
                                      : const Color(0xFF111827),
                                  fontWeight: _selectedAnimals.isEmpty
                                      ? FontWeight.normal
                                      : FontWeight.w600)),
                        )),
                        if (_loadingAnimals)
                          const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2)))
                        else
                          const Padding(
                              padding: EdgeInsets.only(right: 12),
                              child: Icon(Icons.arrow_drop_down,
                                  size: 24, color: Color(0xFF9CA3AF))),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                      onPressed: _scanAnimalQR,
                      icon: const Icon(Icons.qr_code, size: 16),
                      label: const Text('Scan QR'),
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          side: const BorderSide(color: Color(0xFFE5E7EB)))),
                ]),
              ]),
              const SizedBox(height: 16),
              _buildSectionCard(title: 'Additional Information', children: [
                SwitchListTile(
                    title: const Text('Booster Dose Required'),
                    value: _boosterRequired,
                    onChanged: (v) => setState(() => _boosterRequired = v),
                    contentPadding: EdgeInsets.zero),
                SwitchListTile(
                    title: const Text('Reported Side Effects'),
                    value: _hasSideEffects,
                    onChanged: (v) => setState(() => _hasSideEffects = v),
                    contentPadding: EdgeInsets.zero),
                const SizedBox(height: 12),
                _buildFormField(
                    controller: _remarksController,
                    label: 'Remarks/Notes',
                    hintText: 'Any additional notes...',
                    maxLines: 3),
              ]),
              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: _submitting
                    ? const Center(
                        child:
                            CircularProgressIndicator(color: Color(0xFF15803D)))
                    : ElevatedButton(
                        onPressed: _submitForm,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF15803D),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12))),
                        child: const Text('Save Vaccination Schedule',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard(
      {required String title, required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 4,
                offset: const Offset(0, 2))
          ]),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
                width: 4,
                height: 16,
                decoration: BoxDecoration(
                    color: const Color(0xFF15803D),
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 8),
            Text(title,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827)))
          ]),
          const SizedBox(height: 16),
          ...children,
        ]),
      ),
    );
  }

  Widget _buildFormField(
      {required TextEditingController controller,
      required String label,
      required String hintText,
      int maxLines = 1,
      TextInputType keyboardType = TextInputType.text,
      String? Function(String?)? validator}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF374151))),
      const SizedBox(height: 8),
      TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFF15803D))),
            filled: true,
            fillColor: Colors.white),
        validator: validator,
      ),
    ]);
  }

  Widget _buildDropdown(
      {required String label,
      required String? value,
      required String hintText,
      required List<String> items,
      required Function(String?) onChanged,
      String? Function(String?)? validator}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF374151))),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFF15803D))),
            filled: true,
            fillColor: Colors.white),
        items: items
            .map((item) => DropdownMenuItem(value: item, child: Text(item)))
            .toList(),
        onChanged: onChanged,
        validator: validator,
      ),
    ]);
  }

  Widget _buildDateField(
      {required String label,
      required DateTime? date,
      required String hintText,
      required VoidCallback onTap,
      String? Function(String?)? validator}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF374151))),
      const SizedBox(height: 8),
      InkWell(
        onTap: onTap,
        child: IgnorePointer(
          child: TextFormField(
            controller: TextEditingController(
                text:
                    date != null ? DateFormat('dd/MM/yyyy').format(date) : ''),
            decoration: InputDecoration(
                hintText: hintText,
                hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFF15803D))),
                filled: true,
                fillColor: Colors.white,
                suffixIcon: const Icon(Icons.calendar_today,
                    color: Color(0xFF6B7280), size: 20)),
            validator: validator,
          ),
        ),
      ),
    ]);
  }

  Future<void> _showSuccessDialog(
      Map<String, dynamic> responseData,
      String vaccineName,
      DateTime scheduledDate,
      int animalCount,
      int blockCount) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.check, color: Color(0xFF15803D))),
          const SizedBox(width: 12),
          const Flexible(
            child: Text('Vaccination Added',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Vaccination schedule has been added successfully.',
              style: TextStyle(color: Color(0xFF64748B))),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0))),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Vaccine:',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                Text(vaccineName,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B)))
              ]),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Scheduled Date:',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                Text(DateFormat('dd/MM/yyyy').format(scheduledDate),
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B)))
              ]),
              if (animalCount > 0) ...[
                const SizedBox(height: 4),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Selected Animals:',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xFF64748B))),
                      Text('$animalCount animals',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B)))
                    ])
              ],
              if (blockCount > 0) ...[
                const SizedBox(height: 4),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Selected Blocks:',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xFF64748B))),
                      Text('$blockCount blocks',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B)))
                    ])
              ],
            ]),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Add Another',
                  style: TextStyle(color: Color(0xFF64748B)))),
          ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF15803D)),
              child: const Text('View Schedule',
                  style: TextStyle(color: Colors.white))),
        ],
      ),
    );
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.error, color: Color(0xFFDC2626))),
          const SizedBox(width: 12),
          const Text('Submission Failed',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))
        ]),
        content: Text(
            message.length > 100 ? '${message.substring(0, 100)}...' : message,
            style: const TextStyle(color: Color(0xFF64748B))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel',
                  style: TextStyle(color: Color(0xFF6B7280)))),
          ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _submitForm();
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6)),
              child:
                  const Text('Retry', style: TextStyle(color: Colors.white))),
        ],
      ),
    );
  }
}
