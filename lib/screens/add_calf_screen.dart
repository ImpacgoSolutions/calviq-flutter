import 'package:flutter/material.dart';
import 'package:calviq/widgets/parent_cow_picker_field.dart';
import 'package:intl/intl.dart';
import '../services/cow_api_service.dart';
import '../services/auth/api_client.dart';
import '../models/block_model.dart';
import '../utils/constants.dart';
import '../widgets/ocr_scan_button.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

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


  static const List<String> _breedOptions = [
    'Holstein Friesian', 'Jersey', 'Brown Swiss', 'Guernsey',
    'Ayrshire', 'Sahiwal', 'Gir', 'Red Sindhi', 'Crossbred',
  ];

  bool get _isEditMode => widget.editCalfId != null;

  @override
  void initState() {
    super.initState();
    _loadBlocks();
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

  /// Apply OCR-extracted fields to form controllers / dropdowns.
  void _applyOcrFields(Map<String, String> f) {
    setState(() {
      if (f['tag_number']    != null) _tagNumberController.text    = f['tag_number']!;
      if (f['serial_number'] != null) _serialNumberController.text = f['serial_number']!;
      if (f['birth_date']    != null) _birthDateController.text    = f['birth_date']!;

      if (f['breed'] != null && _breedOptions.contains(f['breed'])) {
        _selectedBreed = f['breed'];
      }
      if (f['gender'] != null && (f['gender'] == 'Male' || f['gender'] == 'Female')) {
        _selectedGender = f['gender'];
      }
    });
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('add_cow_please_select_block'.tr()),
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
      final label = _isEditMode ? 'add_calf_updated'.tr() : 'add_calf_added'.tr();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isQueued ? 'add_calf_saved_offline'.tr() : label),
          backgroundColor: isQueued ? const Color(0xFF92400E) : Colors.green,
          duration: Duration(seconds: isQueued ? 4 : 2)));
      if (!mounted) return;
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
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(_isEditMode ? 'add_calf_edit_title'.tr() : 'add_calf_title'.tr(),
            style: TextStyle(
                fontSize: _rfs(20),
                fontWeight: FontWeight.w700,
                color: context.textPrimary)),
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
                  Text('add_calf_details_section'.tr(),
                      style: TextStyle(
                          fontSize: _rfs(24),
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary)),
                  const SizedBox(height: 8),
                  Text('add_calf_details_subtitle'.tr(),
                      style: TextStyle(
                          fontSize: _rfs(14), color: context.textSecondary)),
                  const SizedBox(height: 24),

                  // OCR scan banner (hidden in edit mode)
                  if (!_isEditMode) ...[
                    OcrScanButton(
                      type: 'calf',
                      onExtracted: _applyOcrFields,
                    ),
                    const SizedBox(height: 24),
                  ],

                  _sectionHeader('add_cow_tag_number'),
                  const SizedBox(height: 16),
                  _formField(
                    controller: _tagNumberController,
                    labelKey: 'add_calf_tag',
                    hintKey: 'add_cow_tag_number',
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'add_cow_enter_tag'.tr() : null,
                  ),
                  const SizedBox(height: 16),
                  _formField(
                    controller: _serialNumberController,
                    labelKey: 'add_calf_serial',
                    hintKey: 'add_cow_serial_number',
                  ),
                  const SizedBox(height: 16),
                  _dropdown(
                    labelKey: 'add_calf_breed',
                    value: _selectedBreed,
                    hintKey: 'add_calf_select_breed',
                    items: _breedOptions,
                    onChanged: (v) => setState(() => _selectedBreed = v),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'add_cow_select_breed'.tr() : null,
                  ),
                  const SizedBox(height: 16),
                  _dateField(
                    controller: _birthDateController,
                    labelKey: 'add_calf_dob',
                    hintKey: 'add_cow_date_format',
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'health_please_select_date'.tr() : null,
                  ),
                  const SizedBox(height: 16),
                  _dropdown(
                    labelKey: 'add_calf_gender',
                    value: _selectedGender,
                    hintKey: 'add_calf_select_gender',
                    items: const ['Male', 'Female'],
                    onChanged: (v) => setState(() => _selectedGender = v),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'add_cow_select_gender'.tr() : null,
                  ),
                  const SizedBox(height: 24),

                  _sectionHeader('add_calf_block'),
                  const SizedBox(height: 16),
                  _isLoadingBlocks
                      ? const Center(child: CircularProgressIndicator())
                      : _blocks.isEmpty
                          ? Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: context.warningBgColor,
                                border: Border.all(color: context.warningBorderColor),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(children: [
                                const Icon(Icons.wifi_off, size: 16, color: Color(0xFF92400E)),
                                const SizedBox(width: 8),
                                Expanded(child: Text('entry_no_blocks_cached'.tr(),
                                    style: const TextStyle(fontSize: 13, color: Color(0xFF92400E)))),
                              ]),
                            )
                          : DropdownButtonFormField<Block>(
                              value: _selectedBlock,
                              decoration: InputDecoration(
                                labelText: 'add_calf_block'.tr(),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide:
                                        BorderSide(color: context.borderColor)),
                                enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide:
                                        BorderSide(color: context.borderColor)),
                                focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide:
                                        const BorderSide(color: Color(0xFF166534))),
                                fillColor: context.inputFillColor,
                                filled: true,
                              ),
                              items: _blocks
                                  .map((b) => DropdownMenuItem(
                                      value: b, child: Text(b.name)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedBlock = v),
                              validator: (v) =>
                                  v == null ? 'add_cow_please_select_block'.tr() : null,
                            ),
                  const SizedBox(height: 24),

                  _sectionHeader('add_calf_dam'),
                  const SizedBox(height: 16),
                  _parentCowDropdown(),
                  const SizedBox(height: 24),

                  _sectionHeader('add_calf_notes'),
                  const SizedBox(height: 16),
                  _formField(
                    controller: _notesController,
                    labelKey: 'add_calf_notes',
                    hintKey: 'add_calf_notes_hint',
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
                      child: Text('add_calf_save_btn'.tr(),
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
        Text('add_calf_dam'.tr(),
            style: TextStyle(
                fontSize: _rfs(14),
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
        const SizedBox(height: 8),
        // Searchable picker (30 at a time, server search) instead of a
        // dropdown holding every adult cow of the farm.
        ParentCowPickerField(
          selectedId: _selectedParentCowId,
          fontSize: _rfs(14),
          onChanged: (id) => setState(() => _selectedParentCowId = id),
        ),
      ],
    );
  }

  Widget _sectionHeader(String titleKey) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF166534).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(titleKey.tr(),
          style: TextStyle(
              fontSize: _rfs(16),
              fontWeight: FontWeight.w700,
              color: const Color(0xFF166534))),
    );
  }

  Widget _formField({
    required TextEditingController controller,
    required String labelKey,
    required String hintKey,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(labelKey.tr(),
            style: TextStyle(
                fontSize: _rfs(14),
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hintKey.tr(),
            hintStyle: TextStyle(
                fontSize: _rfs(14), color: const Color(0xFF94A3B8)),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: context.borderColor)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: context.borderColor)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF166534))),
            fillColor: context.inputFillColor,
            filled: true,
          ),
          validator: validator,
        ),
      ],
    );
  }

  Widget _dateField({
    required TextEditingController controller,
    required String labelKey,
    required String hintKey,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(labelKey.tr(),
            style: TextStyle(
                fontSize: _rfs(14),
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
        const SizedBox(height: 8),
        InkWell(
          onTap: _selectDate,
          child: IgnorePointer(
            child: TextFormField(
              controller: controller,
              decoration: InputDecoration(
                hintText: hintKey.tr(),
                hintStyle: TextStyle(
                    fontSize: _rfs(14), color: const Color(0xFF94A3B8)),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: context.borderColor)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: context.borderColor)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF166534))),
                fillColor: context.inputFillColor,
                filled: true,
                suffixIcon:
                    Icon(Icons.calendar_today, color: context.textSecondary),
              ),
              validator: validator,
            ),
          ),
        ),
      ],
    );
  }

  Widget _dropdown({
    required String labelKey,
    required String? value,
    required String hintKey,
    required List<String> items,
    required Function(String?) onChanged,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(labelKey.tr(),
            style: TextStyle(
                fontSize: _rfs(14),
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: value,
          decoration: InputDecoration(
            hintText: hintKey.tr(),
            hintStyle: TextStyle(
                fontSize: _rfs(14), color: const Color(0xFF94A3B8)),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: context.borderColor)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: context.borderColor)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF166534))),
            fillColor: context.inputFillColor,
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
