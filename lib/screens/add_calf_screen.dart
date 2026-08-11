import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/cow_api_service.dart';
import '../services/auth/api_client.dart';
import '../models/block_model.dart';
import '../utils/constants.dart';

class AddCalfScreen extends StatefulWidget {
  final String? editCalfId;
  final Map<String, dynamic>? editData;

  const AddCalfScreen({Key? key, this.editCalfId, this.editData}) : super(key: key);

  @override
  State<AddCalfScreen> createState() => _AddCalfScreenState();
}

class _AddCalfScreenState extends State<AddCalfScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _tagNumberController = TextEditingController();
  final TextEditingController _serialNumberController = TextEditingController();
  String? _selectedBreed;
  final TextEditingController _birthDateController = TextEditingController();
  String? _selectedGender;
  String? _selectedParentCowId;
  final TextEditingController _notesController = TextEditingController();

  List<Block> _blocks = [];
  Block? _selectedBlock;
  bool _isLoadingBlocks = true;

  List<Map<String, dynamic>> _parentCows = [];
  bool _isLoadingParentCows = true;

  static const List<String> _breedOptions = [
    'Holstein Friesian', 'Jersey', 'Brown Swiss', 'Guernsey',
    'Ayrshire', 'Sahiwal', 'Gir', 'Red Sindhi', 'Crossbred',
  ];

  bool get _isEditMode => widget.editCalfId != null;

  @override
  void initState() {
    super.initState();
    _loadBlocks();
    _loadParentCows();
    _prefillEditData();
  }

  void _prefillEditData() {
    final d = widget.editData;
    if (d == null) return;
    _tagNumberController.text = d['tag_number']?.toString() ?? '';
    _serialNumberController.text = d['serial_number']?.toString() ?? '';
    _notesController.text = d['notes']?.toString() ?? '';
    _selectedBreed = d['breed']?.toString();
    _selectedGender = d['gender']?.toString();
    _selectedParentCowId = d['parent_cow_id']?.toString();
    final rawDate = d['birth_date']?.toString() ?? '';
    if (rawDate.isNotEmpty) {
      try {
        final parsed = DateTime.tryParse(rawDate);
        if (parsed != null) {
          _birthDateController.text = DateFormat('dd/MM/yyyy').format(parsed);
        } else {
          _birthDateController.text = rawDate;
        }
      } catch (_) {
        _birthDateController.text = rawDate;
      }
    }
  }

  @override
  void dispose() {
    _tagNumberController.dispose();
    _serialNumberController.dispose();
    _birthDateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadBlocks() async {
    try {
      final blocks = await CowApiService.getBlocks();
      if (!mounted) return;
      setState(() {
        _blocks = blocks;
        _isLoadingBlocks = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingBlocks = false);
    }
  }

  Future<void> _loadParentCows() async {
    try {
      final cows = await CowApiService.getAdultCows();
      if (!mounted) return;
      setState(() {
        _parentCows = cows;
        _isLoadingParentCows = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingParentCows = false);
    }
  }

  String? _formatDateForApi(String value) {
    if (value.isEmpty) return null;
    try {
      return DateFormat('yyyy-MM-dd').format(DateFormat('dd/MM/yyyy').parse(value));
    } catch (_) {
      return null;
    }
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() =>
          _birthDateController.text = DateFormat('dd/MM/yyyy').format(picked));
    }
  }

  Future<void> _submitForm() async {
    if (_selectedBlock == null && _blocks.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select a block'),
          backgroundColor: Colors.red));
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final Map<String, dynamic> payload = {
      'tag_number': _tagNumberController.text.trim(),
      'breed': _selectedBreed,
      'birth_date': _formatDateForApi(_birthDateController.text.trim()),
      'gender': _selectedGender,
      if (_selectedBlock != null) 'block_id': _selectedBlock!.id,
      'is_active': true,
    };
    if (_serialNumberController.text.trim().isNotEmpty) {
      payload['serial_number'] = _serialNumberController.text.trim();
    }
    if (_notesController.text.trim().isNotEmpty) {
      payload['notes'] = _notesController.text.trim();
    }
    if (_selectedParentCowId != null && _selectedParentCowId!.isNotEmpty) {
      payload['parent_cow_id'] = _selectedParentCowId;
    }

    try {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      dynamic result;
      if (_isEditMode) {
        result = await ApiClient.put(
            '${ApiConstants.calves}/${widget.editCalfId}', payload);
      } else {
        result = await CowApiService.addCalf(payload);
      }

      if (!mounted) return;
      Navigator.pop(context); // close loader

      final isQueued = result is Map && result['queued'] == true;
      final label = _isEditMode ? 'Calf updated successfully!' : 'Calf added successfully!';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isQueued ? 'Saved offline — will sync when reconnected' : label),
          backgroundColor: isQueued ? const Color(0xFF92400E) : Colors.green,
          duration: Duration(seconds: isQueued ? 4 : 2)));
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);

      String errorMsg = e.toString();
      if (errorMsg.contains('409')) {
        errorMsg = 'Tag number already exists. Please use a unique tag number.';
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_isEditMode
              ? 'Failed to update calf: $errorMsg'
              : 'Failed to add calf: $errorMsg'),
          backgroundColor: Colors.red));
    }
  }

  double _rfs(double base) {
    final w = MediaQuery.of(context).size.width;
    if (w > 1200) return base * 1.1;
    if (w < 600) return base * 0.9;
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 800;
    final hp = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(_isEditMode ? 'Edit Calf' : 'Add New Calf',
            style: TextStyle(
                fontSize: _rfs(20),
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E293B))),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(hp),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Calf Details',
                      style: TextStyle(
                          fontSize: _rfs(24),
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E293B))),
                  const SizedBox(height: 8),
                  Text('Enter the details of the new calf',
                      style: TextStyle(
                          fontSize: _rfs(14), color: const Color(0xFF64748B))),
                  const SizedBox(height: 24),

                  _sectionHeader('Basic Information'),
                  const SizedBox(height: 16),
                  _formField(
                    controller: _tagNumberController,
                    label: 'Tag Number*',
                    hint: 'e.g., CALF-2024-001',
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Please enter tag number' : null,
                  ),
                  const SizedBox(height: 16),
                  _formField(
                    controller: _serialNumberController,
                    label: 'Serial Number',
                    hint: 'e.g., FARM-CALF-001',
                  ),
                  const SizedBox(height: 16),
                  _dropdown(
                    label: 'Breed*',
                    value: _selectedBreed,
                    hint: 'Select breed',
                    items: _breedOptions,
                    onChanged: (v) => setState(() => _selectedBreed = v),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Please select breed' : null,
                  ),
                  const SizedBox(height: 16),
                  _dateField(
                    controller: _birthDateController,
                    label: 'Date of Birth*',
                    hint: 'DD/MM/YYYY',
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Please select birth date' : null,
                  ),
                  const SizedBox(height: 16),
                  _dropdown(
                    label: 'Gender*',
                    value: _selectedGender,
                    hint: 'Select gender',
                    items: const ['Male', 'Female'],
                    onChanged: (v) => setState(() => _selectedGender = v),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Please select gender' : null,
                  ),
                  const SizedBox(height: 24),

                  _sectionHeader('Farm Allocation'),
                  const SizedBox(height: 16),
                  _isLoadingBlocks
                      ? const Center(child: CircularProgressIndicator())
                      : _blocks.isEmpty
                          ? Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                border: Border.all(color: const Color(0xFFFDE68A)),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(children: [
                                Icon(Icons.wifi_off, size: 16, color: Color(0xFF92400E)),
                                SizedBox(width: 8),
                                Expanded(child: Text('No blocks loaded yet — connect to internet once to cache block data',
                                    style: TextStyle(fontSize: 13, color: Color(0xFF92400E)))),
                              ]),
                            )
                          : DropdownButtonFormField<Block>(
                              value: _selectedBlock,
                              decoration: InputDecoration(
                                labelText: 'Block*',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide:
                                        const BorderSide(color: Color(0xFFE2E8F0))),
                                enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide:
                                        const BorderSide(color: Color(0xFFE2E8F0))),
                                focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide:
                                        const BorderSide(color: Color(0xFF166534))),
                                fillColor: Colors.white,
                                filled: true,
                              ),
                              items: _blocks
                                  .map((b) => DropdownMenuItem(
                                      value: b, child: Text(b.name)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedBlock = v),
                              validator: (v) =>
                                  v == null ? 'Please select block' : null,
                            ),
                  const SizedBox(height: 24),

                  _sectionHeader('Parent Information'),
                  const SizedBox(height: 16),
                  if (!_isLoadingParentCows) _parentCowDropdown(),
                  if (_isLoadingParentCows) const SizedBox.shrink(),
                  const SizedBox(height: 24),

                  _sectionHeader('Additional Notes'),
                  const SizedBox(height: 16),
                  _formField(
                    controller: _notesController,
                    label: 'Notes',
                    hint: 'Any additional information...',
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                  ),
                  const SizedBox(height: 32),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _submitForm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF166534),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: Text('Add Calf to Farm',
                          style: TextStyle(
                              fontSize: _rfs(16),
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _parentCowDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Dam (Mother)',
            style: TextStyle(
                fontSize: _rfs(14),
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E293B))),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _selectedParentCowId,
          decoration: InputDecoration(
            hintText: 'Select mother cow (optional)',
            hintStyle: TextStyle(
                fontSize: _rfs(14), color: const Color(0xFF94A3B8)),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF166534))),
            fillColor: Colors.white,
            filled: true,
          ),
          items: [
            DropdownMenuItem<String>(
              value: null,
              child: Text('None',
                  style: TextStyle(
                      fontSize: _rfs(14),
                      color: const Color(0xFF94A3B8))),
            ),
            ..._parentCows.map((c) => DropdownMenuItem<String>(
                  value: c['id']?.toString(),
                  child: Text(
                      c['tag_number']?.toString() ??
                          c['id']?.toString() ??
                          'Unknown',
                      style: TextStyle(fontSize: _rfs(14))),
                )),
          ],
          onChanged: (v) => setState(() => _selectedParentCowId = v),
        ),
      ],
    );
  }

  Widget _sectionHeader(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF166534).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(title,
          style: TextStyle(
              fontSize: _rfs(16),
              fontWeight: FontWeight.w700,
              color: const Color(0xFF166534))),
    );
  }

  Widget _formField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: _rfs(14),
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E293B))),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
                fontSize: _rfs(14), color: const Color(0xFF94A3B8)),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF166534))),
            fillColor: Colors.white,
            filled: true,
          ),
          validator: validator,
        ),
      ],
    );
  }

  Widget _dateField({
    required TextEditingController controller,
    required String label,
    required String hint,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: _rfs(14),
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E293B))),
        const SizedBox(height: 8),
        InkWell(
          onTap: _selectDate,
          child: IgnorePointer(
            child: TextFormField(
              controller: controller,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(
                    fontSize: _rfs(14), color: const Color(0xFF94A3B8)),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF166534))),
                fillColor: Colors.white,
                filled: true,
                suffixIcon:
                    const Icon(Icons.calendar_today, color: Color(0xFF64748B)),
              ),
              validator: validator,
            ),
          ),
        ),
      ],
    );
  }

  Widget _dropdown({
    required String label,
    required String? value,
    required String hint,
    required List<String> items,
    required Function(String?) onChanged,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: _rfs(14),
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E293B))),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: value,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
                fontSize: _rfs(14), color: const Color(0xFF94A3B8)),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF166534))),
            fillColor: Colors.white,
            filled: true,
          ),
          items: items
              .map((i) => DropdownMenuItem(
                  value: i,
                  child: Text(i, style: TextStyle(fontSize: _rfs(14)))))
              .toList(),
          onChanged: onChanged,
          validator: validator,
        ),
      ],
    );
  }
}
