import 'package:flutter/material.dart';
import 'package:calviq/widgets/parent_cow_picker_field.dart';
import 'package:intl/intl.dart';
import '../services/cow_api_service.dart';
import '../models/block_model.dart';
import '../widgets/ocr_scan_button.dart';
import '../widgets/animal_picker_scanner.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class AddCowScreen extends StatefulWidget {
  final Map<String, dynamic>? cowData;
  final bool isEditMode;

  const AddCowScreen({
    Key? key,
    this.cowData,
    this.isEditMode = false,
  }) : super(key: key);

  @override
  State<AddCowScreen> createState() => _AddCowScreenState();
}

class _AddCowScreenState extends State<AddCowScreen> {
  @override
  void initState() {
    super.initState();
    _loadBlocks();
    if (widget.isEditMode && widget.cowData != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _prefillForm();
      });
    }
  }

  final _formKey = GlobalKey<FormState>();

  // ── Cow fields ──────────────────────────────────────────────────────────────
  final TextEditingController _serialNumberController = TextEditingController();
  final TextEditingController _tagNumberController = TextEditingController();
  String? _selectedBreed;
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _birthDateController = TextEditingController();
  String? _selectedParentCowId;
  final TextEditingController _purchaseDateController = TextEditingController();
  final TextEditingController _purchaseAreaController = TextEditingController();
  final TextEditingController _sellerNameController = TextEditingController();
  final TextEditingController _sellerContactController =
      TextEditingController();
  final TextEditingController _lactationCountController =
      TextEditingController();
  String? _selectedStatus;
  String? _selectedPregnancyMonth;
  final TextEditingController _deliveryDateController = TextEditingController();
  final TextEditingController _expectedDeliveryDateController =
      TextEditingController();

  // ── Calf inline fields ───────────────────────────────────────────────────────
  bool _hasCalf = false; // toggle that reveals calf section
  final TextEditingController _calfSerialController = TextEditingController();
  final TextEditingController _calfTagController = TextEditingController();
  String? _calfBreed;
  final TextEditingController _calfBirthDateController =
      TextEditingController();
  String? _calfGender;
  final TextEditingController _calfNotesController = TextEditingController();

  // ── Parent cow list (for calf's mother reference in edit mode) ───────────────


  final TextEditingController _insurancePurchaseDateController =
      TextEditingController();
  final TextEditingController _insuranceExpiryDateController =
      TextEditingController();
  final TextEditingController _claimValueController = TextEditingController();
  final TextEditingController _premiumValueController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  // ── Dropdown options ─────────────────────────────────────────────────────────
  final List<String> _breedOptions = [
    'Holstein Friesian',
    'Jersey',
    'Brown Swiss',
    'Guernsey',
    'Ayrshire',
    'Sahiwal',
    'Gir',
    'Red Sindhi',
    'Crossbred'
  ];
  final List<String> _statusOptions = [
    'Lactating',
    'Pregnant',
    'Dry',
    'Open',
    'Sick'
  ];
  final List<String> _pregnancyMonths = [
    '1 Month',
    '2 Months',
    '3 Months',
    '4 Months',
    '5 Months',
    '6 Months',
    '7 Months',
    '8 Months',
    '9 Months'
  ];
  final List<String> _genderOptions = ['Male', 'Female'];

  // ── Block ────────────────────────────────────────────────────────────────────
  List<Block> _blocks = [];
  Block? _selectedBlockObj;
  bool _isLoadingBlocks = true;
  bool _submitting = false;

  // ============================================================================
  // Helpers
  // ============================================================================

  void _prefillForm() {
    final data = widget.cowData!;
    _serialNumberController.text = data['serial'] ?? '';
    _tagNumberController.text = data['tag'] ?? '';
    _selectedBreed = data['breed'];

    String ageValue = data['age'] ?? '';
    if (data['raw_age'] != null) {
      final rawAge = data['raw_age'];
      ageValue = rawAge is int ? '$rawAge years' : rawAge.toString();
    }
    _ageController.text = ageValue != 'N/A' ? ageValue : '';

    // Birth date
    _tryParseDate(data['raw_birth_date'] ?? data['birth_date'], _birthDateController);

    // Parent cow (dam)
    final parentId = data['raw_parent_cow_id']?.toString() ?? '';
    if (parentId.isNotEmpty) {
      setState(() => _selectedParentCowId = parentId);
    }

    if (data['raw_lactation_count'] != null) {
      _lactationCountController.text = data['raw_lactation_count'].toString();
    } else {
      _lactationCountController.text = data['lactation'].toString() != 'N/A'
          ? data['lactation'].toString()
          : '';
    }

    String statusValue = data['status'] ?? '';
    if (statusValue.isNotEmpty && statusValue != 'N/A') {
      _selectedStatus =
          statusValue[0].toUpperCase() + statusValue.substring(1).toLowerCase();
    }

    if (data['raw_pregnancy_month'] != null) {
      final month = data['raw_pregnancy_month'].toString();
      if (month.isNotEmpty && month != 'N/A' && month != 'null') {
        final monthNum = int.tryParse(month) ?? 0;
        _selectedPregnancyMonth = '$monthNum Month${monthNum > 1 ? 's' : ''}';
      }
    }

    _tryParseDate(
        data['raw_expected_delivery_date'], _expectedDeliveryDateController);
    _tryParseDate(data['raw_delivery_date'], _deliveryDateController);
    _tryParseDate(data['raw_purchase_date'], _purchaseDateController);
    _tryParseDate(
        data['raw_insurance_purchase_date'], _insurancePurchaseDateController);
    _tryParseDate(
        data['raw_insurance_expiry_date'], _insuranceExpiryDateController);
    _purchaseAreaController.text = data['purchaseArea'] ?? '';
    _sellerNameController.text = data['sellerName'] ?? '';
    _sellerContactController.text = data['sellerContact'] ?? '';

    _setMoneyField(_claimValueController, data['raw_claim_value']);
    _setMoneyField(_premiumValueController, data['raw_premium_value']);
    _notesController.text = data['notes'] ?? '';

    // Prefill calf section if cow has_calf
    if (data['has_calf'] == true) {
      _hasCalf = true;
      _calfGender = data['calf_gender'];
    }

    setState(() {});
  }

  void _tryParseDate(dynamic raw, TextEditingController ctrl) {
    if (raw == null) return;
    try {
      final date = DateTime.parse(raw.toString());
      ctrl.text = DateFormat('dd/MM/yyyy').format(date);
    } catch (_) {}
  }

  void _setMoneyField(TextEditingController ctrl, dynamic value) {
    if (value != null &&
        value.toString() != 'N/A' &&
        value.toString() != 'null') {
      ctrl.text = value.toString();
    }
  }

  Future<void> _loadBlocks() async {
    try {
      final blocks = await CowApiService.getBlocks();
      if (!mounted) return;
      setState(() {
        _blocks = blocks;
        _isLoadingBlocks = false;
      });
      if (widget.isEditMode && widget.cowData != null) {
        final blockId = widget.cowData!['block_id']?.toString();
        if (blockId != null && blockId.isNotEmpty && blockId != 'N/A') {
          try {
            setState(() =>
                _selectedBlockObj = _blocks.firstWhere((b) => b.id == blockId));
          } catch (_) {}
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingBlocks = false);
    }
  }



  int? _parseAge(String value) {
    if (value.isEmpty) return null;
    final yearsMatch = RegExp(r'(\d+)\s*(?:years?|yrs?)', caseSensitive: false)
        .firstMatch(value);
    if (yearsMatch != null) return int.tryParse(yearsMatch.group(1)!);
    final monthsMatch =
        RegExp(r'(\d+)\s*(?:months?|mos?)', caseSensitive: false)
            .firstMatch(value);
    if (monthsMatch != null) {
      final months = int.tryParse(monthsMatch.group(1)!);
      return months != null ? (months / 12).round() : null;
    }
    return int.tryParse(value);
  }

  String? _formatDateForApi(String value) {
    if (value.isEmpty) return null;
    try {
      return DateFormat('yyyy-MM-dd')
          .format(DateFormat('dd/MM/yyyy').parse(value));
    } catch (_) {
      return null;
    }
  }

  /// Apply OCR-extracted fields to form controllers / dropdowns.
  void _applyOcrFields(Map<String, String> f) {
    setState(() {
      if (f['tag_number']    != null) _tagNumberController.text    = f['tag_number']!;
      if (f['serial_number'] != null) _serialNumberController.text = f['serial_number']!;
      if (f['age']           != null) _ageController.text          = f['age']!;
      if (f['birth_date']    != null) _birthDateController.text    = f['birth_date']!;
      if (f['lactation_count'] != null) _lactationCountController.text = f['lactation_count']!;
      if (f['purchase_date'] != null) _purchaseDateController.text = f['purchase_date']!;
      if (f['purchase_area'] != null) _purchaseAreaController.text = f['purchase_area']!;
      if (f['seller_name']   != null) _sellerNameController.text   = f['seller_name']!;
      if (f['seller_contact'] != null) _sellerContactController.text = f['seller_contact']!;
      if (f['insurance_purchase_date'] != null) _insurancePurchaseDateController.text = f['insurance_purchase_date']!;
      if (f['insurance_expiry_date']   != null) _insuranceExpiryDateController.text   = f['insurance_expiry_date']!;
      if (f['claim_value']   != null) _claimValueController.text   = f['claim_value']!;
      if (f['premium_value'] != null) _premiumValueController.text = f['premium_value']!;

      // Dropdowns — only apply if value is a valid option
      if (f['breed'] != null && _breedOptions.contains(f['breed'])) {
        _selectedBreed = f['breed'];
      }
      if (f['status'] != null && _statusOptions.contains(f['status'])) {
        _selectedStatus = f['status'];
      }
      if (f['pregnancy_month'] != null) {
        final pm = f['pregnancy_month']!;
        final idx = _pregnancyMonths.indexWhere((e) => e == pm);
        if (idx >= 0) _selectedPregnancyMonth = _pregnancyMonths[idx];
      }
    });
  }

  Future<void> _selectDate(
      BuildContext context, TextEditingController controller,
      {DateTime? initialDate}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => controller.text = DateFormat('dd/MM/yyyy').format(picked));
    }
  }

 Future<void> _submitForm() async {
  if (_submitting) return;
  setState(() => _submitting = true);
  try {
  // ── Block validation (only required when blocks are available) ─
  if (_selectedBlockObj == null && _blocks.isNotEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('add_cow_please_select_block'.tr()),
        backgroundColor: Colors.red));
    return;
  }

  // ── Calf required field validation (before form validate) ──
  if (_hasCalf) {
    if (_calfTagController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('add_cow_enter_tag'.tr()),
          backgroundColor: Colors.red));
      return;
    }
    if (_calfBirthDateController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('add_calf_dob'.tr()),
          backgroundColor: Colors.red));
      return;
    }
  }

  if (!_formKey.currentState!.validate()) return;

  // ── Build cow payload ──────────────────────────────────────
  final Map<String, dynamic> cowPayload = {
    "serial_number":        _serialNumberController.text.trim().isEmpty ? null : _serialNumberController.text.trim(),
    "tag_number":           _tagNumberController.text.trim(),
    "breed":                _selectedBreed,
    "block_id":             _selectedBlockObj?.id,
    "age":                  _parseAge(_ageController.text.trim()),
    "birth_date":           _formatDateForApi(_birthDateController.text.trim()),
    "parent_cow_id":        (_selectedParentCowId != null && _selectedParentCowId!.isNotEmpty) ? _selectedParentCowId : null,
    "lactation_count":      _lactationCountController.text.trim().isEmpty ? null : int.tryParse(_lactationCountController.text.trim()),
    "status":               _selectedStatus,
    "pregnancy_month":      _selectedPregnancyMonth != null ? int.tryParse(_selectedPregnancyMonth!.split(' ')[0]) : null,
    "delivery_date":        _formatDateForApi(_deliveryDateController.text.trim()),
    "expected_delivery_date": _formatDateForApi(_expectedDeliveryDateController.text.trim()),
    "purchase_date":        _formatDateForApi(_purchaseDateController.text.trim()),
    "purchase_area":        _purchaseAreaController.text.trim().isEmpty ? null : _purchaseAreaController.text.trim(),
    "seller_name":          _sellerNameController.text.trim().isEmpty ? null : _sellerNameController.text.trim(),
    "seller_contact":       _sellerContactController.text.trim().isEmpty ? null : _sellerContactController.text.trim(),
    "insurance_purchase_date": _formatDateForApi(_insurancePurchaseDateController.text.trim()),
    "insurance_expiry_date":   _formatDateForApi(_insuranceExpiryDateController.text.trim()),
    "claim_value":          _claimValueController.text.trim().isEmpty ? null : double.tryParse(_claimValueController.text.replaceAll(RegExp(r'[^0-9.]'), '')),
    "premium_value":        _premiumValueController.text.trim().isEmpty ? null : double.tryParse(_premiumValueController.text.replaceAll(RegExp(r'[^0-9.]'), '')),
    "notes":                _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
    "has_calf":             _hasCalf,
    "is_active":            true,
  };
  // Strip nulls before sending
  cowPayload.removeWhere((_, v) => v == null);

  // ── Build calf payload (only if toggle is on) ──────────────
  Map<String, dynamic>? calfPayload;
  if (_hasCalf) {
    calfPayload = {
      "tag_number":    _calfTagController.text.trim(),
      "serial_number": _calfSerialController.text.trim().isEmpty ? null : _calfSerialController.text.trim(),
      "breed":         _calfBreed ?? _selectedBreed,
      "birth_date":    _formatDateForApi(_calfBirthDateController.text.trim()),
      "gender":        _calfGender,
      "block_id":      _selectedBlockObj?.id,
      "notes":         _calfNotesController.text.trim().isEmpty ? null : _calfNotesController.text.trim(),
      "is_active":     true,
    };
    calfPayload.removeWhere((_, v) => v == null);
  }

  try {
    if (!mounted) return;

    // Show loader
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    if (widget.isEditMode && widget.cowData != null) {
      // ── EDIT MODE ────────────────────────────────────────────
      final cowId =
          widget.cowData!['id']?.toString() ??
          widget.cowData!['_id']?.toString() ??
          widget.cowData!['cowId']?.toString() ??
          '';

      if (cowId.isEmpty) throw Exception("Cow ID not found for update");

      // Pass calf separately so updateCow() can handle it correctly
      await CowApiService.updateCow(cowId, {
        ...cowPayload,
        if (calfPayload != null) 'calf': calfPayload,
      });

    } else {
      // ── ADD MODE ─────────────────────────────────────────────
      // Embed calf in cow payload so both are created atomically (works offline too)
      if (_hasCalf && calfPayload != null) {
        cowPayload['calf'] = calfPayload;
      }
      final String newCowId = await CowApiService.addCow(cowPayload);

      if (newCowId == 'offline_pending') {
        if (!mounted) return;
        Navigator.pop(context); // close loader
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('add_cow_saved_offline'.tr()),
          backgroundColor: const Color(0xFF92400E),
          duration: const Duration(seconds: 4),
        ));
        Navigator.pop(context, true);
        return;
      }
    }

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context); // close loader

    messenger.showSnackBar(SnackBar(
      content: Text(widget.isEditMode
          ? 'add_cow_updated'.tr()
          : 'add_cow_added'.tr()),
      backgroundColor: Colors.green,
    ));

    Navigator.pop(context, true); // return to previous screen with refresh signal

  } catch (e) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context); // close loader

    // Parse backend error message if available
    String errorMsg = e.toString();
    if (errorMsg.contains('409')) {
      errorMsg = "Tag number already exists. Please use a unique tag number.";
    } else if (errorMsg.contains('tag_number')) {
      errorMsg = "Tag number is required or already in use.";
    } else if (errorMsg.contains('birth_date')) {
      errorMsg = "Calf birth date is required.";
    }

    messenger.showSnackBar(SnackBar(
      content: Text('add_cow_failed'.tr(args: [errorMsg])),
      backgroundColor: Colors.red,
    ));
  }
  } finally {
    if (mounted) setState(() => _submitting = false);
  }
}
  double _responsiveFontSize(double baseSize, BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width > 1200) return baseSize * 1.1;
    if (width < 600) return baseSize * 0.9;
    return baseSize;
  }

  @override
  void dispose() {
    _serialNumberController.dispose();
    _tagNumberController.dispose();
    _ageController.dispose();
    _birthDateController.dispose(); // ← NEW
    _purchaseDateController.dispose();
    _purchaseAreaController.dispose();
    _sellerNameController.dispose();
    _sellerContactController.dispose();
    _lactationCountController.dispose();
    _deliveryDateController.dispose();
    _expectedDeliveryDateController.dispose();
    _insurancePurchaseDateController.dispose();
    _insuranceExpiryDateController.dispose();
    _claimValueController.dispose();
    _premiumValueController.dispose();
    _notesController.dispose();
    _calfSerialController.dispose();
    _calfTagController.dispose();
    _calfBirthDateController.dispose();
    _calfNotesController.dispose();
    super.dispose();
  }

  // ============================================================================
  // Build
  // ============================================================================

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 800;
    final horizontalPadding = isDesktop ? 32.0 : 16.0;
    final verticalSpacing = isDesktop ? 24.0 : 16.0;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.isEditMode ? 'cow_profile_edit'.tr() : 'dashboard_add_cow'.tr(),
          style: TextStyle(
              fontSize: _responsiveFontSize(20, context),
              fontWeight: FontWeight.w700,
              color: context.textPrimary),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(horizontalPadding),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Text(
                    widget.isEditMode
                        ? 'cow_profile_edit'.tr()
                        : 'dashboard_add_cow_desc'.tr(),
                    style: TextStyle(
                        fontSize: _responsiveFontSize(24, context),
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.isEditMode
                        ? 'cow_profile_move_subtitle'.tr(args: [''])
                        : 'dashboard_add_cow_desc'.tr(),
                    style: TextStyle(
                        fontSize: _responsiveFontSize(14, context),
                        color: context.textSecondary),
                  ),
                  SizedBox(height: verticalSpacing),

                  // OCR scan banner (hidden in edit mode)
                  if (!widget.isEditMode) ...[
                    OcrScanButton(
                      type: 'cow',
                      onExtracted: _applyOcrFields,
                    ),
                    SizedBox(height: verticalSpacing),
                  ],

                  // Basic Information
                  _buildSectionHeader('cow_profile_basic_info'.tr()),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _serialNumberController,
                    label: 'add_cow_serial_number'.tr(),
                    hintText: 'e.g., FARM-2024-001',
                    validator: (v) => v == null || v.isEmpty
                        ? 'add_cow_enter_tag'.tr()
                        : null,
                  ),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _tagNumberController,
                    label: 'add_cow_tag_number'.tr(),
                    hintText: 'e.g., UK-2024-001',
                    validator: (v) => v == null || v.isEmpty
                        ? 'add_cow_enter_tag'.tr()
                        : null,
                  ),
                  const SizedBox(height: 16),
                  _buildDropdown(
                    label: 'add_cow_breed'.tr(),
                    value: _selectedBreed,
                    hintText: 'add_cow_select_breed'.tr(),
                    items: _breedOptions,
                    onChanged: (v) => setState(() => _selectedBreed = v),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'add_cow_select_breed'.tr() : null,
                  ),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _ageController,
                    label: 'add_cow_age'.tr(),
                    hintText: 'e.g., 4 years or 48 months',
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'add_cow_enter_tag'.tr();
                      if (!RegExp(r'^\d+\s*(?:years?|yrs?|months?|mos?)?$',
                              caseSensitive: false)
                          .hasMatch(v)) {
                        return 'Enter valid age (e.g., "4 years" or "6 months")';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  // Date of Birth (optional)
                  _buildDateField(
                    controller: _birthDateController,
                    label: 'add_cow_dob'.tr(),
                    hintText: 'add_cow_date_format'.tr(),
                    onTap: () => _selectDate(context, _birthDateController),
                  ),
                  const SizedBox(height: 16),
                  // Dam (Mother) selector
                  Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'add_calf_dam'.tr(),
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(14, context),
                                  fontWeight: FontWeight.w600,
                                  color: context.textPrimary),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  // Searchable picker (server search, 30 at a time) instead
                                  // of a dropdown holding every adult cow of the farm.
                                  child: ParentCowPickerField(
                                    selectedId: _selectedParentCowId,
                                    excludeId: widget.cowData?['id']?.toString(),
                                    fontSize: _responsiveFontSize(14, context),
                                    onChanged: (id) => setState(() => _selectedParentCowId = id),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.qr_code_scanner),
                                  tooltip: 'Scan dam tag',
                                  onPressed: () async {
                                    final result = await Navigator.of(context).push<Map<String, dynamic>>(
                                      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
                                    if (result != null) {
                                      // Same rule as the picker list (/cows/adults): an active
                                      // cow that is not a calf, and not the cow being edited.
                                      final id = result['id']?.toString() ?? '';
                                      final isCow = result['is_calf'] != true && result['type']?.toString() != 'calf';
                                      final notCalfStatus = result['status']?.toString() != 'Calf';
                                      if (id.isNotEmpty && isCow && notCalfStatus &&
                                          id != widget.cowData?['id']?.toString()) {
                                        setState(() { _selectedParentCowId = id; });
                                      }
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                  SizedBox(height: verticalSpacing),

                  // Purchase Details
                  _buildSectionHeader('add_cow_purchase_date'.tr()),
                  const SizedBox(height: 16),
                  _buildDateField(
                    controller: _purchaseDateController,
                    label: 'add_cow_purchase_date'.tr(),
                    hintText: 'add_cow_date_format'.tr(),
                    onTap: () => _selectDate(context, _purchaseDateController),
                    validator: (v) => v == null || v.isEmpty
                        ? 'health_please_select_date'.tr()
                        : null,
                  ),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _purchaseAreaController,
                    label: 'add_cow_purchase_area'.tr(),
                    hintText: 'e.g., Punjab, India',
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildFormField(
                          controller: _sellerNameController,
                          label: 'add_cow_seller_name'.tr(),
                          hintText: 'e.g., John Doe',
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildFormField(
                          controller: _sellerContactController,
                          label: 'add_cow_seller_contact'.tr(),
                          hintText: 'e.g., +91 9876543210',
                          keyboardType: TextInputType.phone,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: verticalSpacing),

                  // Reproduction Status
                  _buildSectionHeader('cow_profile_reproduction'.tr()),
                  const SizedBox(height: 16),
                  _buildDropdown(
                    label: 'add_cow_status'.tr(),
                    value: _selectedStatus,
                    hintText: 'add_cow_select_status'.tr(),
                    items: _statusOptions,
                    onChanged: (v) {
                      setState(() {
                        _selectedStatus = v;
                        if (v != 'Pregnant') _selectedPregnancyMonth = null;
                        if (v != 'Lactating') _deliveryDateController.clear();
                      });
                    },
                    validator: (v) =>
                        v == null || v.isEmpty ? 'add_cow_select_status'.tr() : null,
                  ),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _lactationCountController,
                    label: 'add_cow_lactation_count'.tr(),
                    hintText: 'e.g., 3',
                    keyboardType: TextInputType.number,
                  ),
                  if (_selectedStatus == 'Pregnant') ...[
                    const SizedBox(height: 16),
                    _buildDropdown(
                      label: 'add_cow_pregnancy_month'.tr(),
                      value: _selectedPregnancyMonth,
                      hintText: 'add_cow_select_month'.tr(),
                      items: _pregnancyMonths,
                      onChanged: (v) =>
                          setState(() => _selectedPregnancyMonth = v),
                    ),
                    const SizedBox(height: 16),
                    _buildDateField(
                      controller: _expectedDeliveryDateController,
                      label: 'add_cow_expected_delivery'.tr(),
                      hintText: 'add_cow_date_format'.tr(),
                      onTap: () =>
                          _selectDate(context, _expectedDeliveryDateController),
                    ),
                  ],
                  if (_selectedStatus == 'Lactating') ...[
                    const SizedBox(height: 16),
                    _buildDateField(
                      controller: _deliveryDateController,
                      label: 'add_cow_expected_delivery'.tr(),
                      hintText: 'add_cow_date_format'.tr(),
                      onTap: () =>
                          _selectDate(context, _deliveryDateController),
                      validator: (v) => v == null || v.isEmpty
                          ? 'health_please_select_date'.tr()
                          : null,
                    ),
                  ],
                  SizedBox(height: verticalSpacing),

                  // Calf Details Toggle
                  _buildSectionHeader('add_calf_details_section'.tr()),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: context.cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'add_calf_details_subtitle'.tr(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(14, context),
                                  fontWeight: FontWeight.w600,
                                  color: context.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'dashboard_add_calf_desc'.tr(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(12, context),
                                  color: context.textSecondary),
                            ),
                          ],
                        )),
                        Switch(
                          value: _hasCalf,
                          activeColor: const Color(0xFF166534),
                          onChanged: (val) {
                            setState(() {
                              _hasCalf = val;
                              if (!val) {
                                _calfSerialController.clear();
                                _calfTagController.clear();
                                _calfBirthDateController.clear();
                                _calfNotesController.clear();
                                _calfBreed = null;
                                _calfGender = null;
                              }
                            });
                          },
                        ),
                      ],
                    ),
                  ),

                  // Animated Calf Section
                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 300),
                    crossFadeState: _hasCalf
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    firstChild: const SizedBox.shrink(),
                    secondChild: Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF166534).withOpacity(0.04),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: const Color(0xFF166534).withOpacity(0.2)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.pets,
                                    color: Color(0xFF166634), size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  'add_calf_title'.tr(),
                                  style: TextStyle(
                                      fontSize:
                                          _responsiveFontSize(14, context),
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF166634)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _buildFormField(
                              controller: _calfTagController,
                              label: 'add_calf_tag'.tr(),
                              hintText: 'e.g., CALF-2024-001',
                              validator: _hasCalf
                                  ? (v) => v == null || v.isEmpty
                                      ? 'add_cow_enter_tag'.tr()
                                      : null
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            _buildFormField(
                              controller: _calfSerialController,
                              label: 'add_calf_serial'.tr(),
                              hintText: 'e.g., FARM-CALF-001',
                            ),
                            const SizedBox(height: 16),
                            _buildDropdown(
                              label: 'add_calf_breed'.tr(),
                              value: _calfBreed,
                              hintText: 'add_calf_select_breed'.tr(),
                              items: _breedOptions,
                              onChanged: (v) => setState(() => _calfBreed = v),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildDateField(
                                    controller: _calfBirthDateController,
                                    label: 'add_calf_dob'.tr(),
                                    hintText: 'add_cow_date_format'.tr(),
                                    onTap: () => _selectDate(
                                        context, _calfBirthDateController),
                                    validator: _hasCalf
                                        ? (v) => v == null || v.isEmpty
                                            ? 'health_please_select_date'.tr()
                                            : null
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildDropdown(
                                    label: 'add_calf_gender'.tr(),
                                    value: _calfGender,
                                    hintText: 'add_calf_select_gender'.tr(),
                                    items: _genderOptions,
                                    onChanged: (v) =>
                                        setState(() => _calfGender = v),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _buildFormField(
                              controller: _calfNotesController,
                              label: 'add_calf_notes'.tr(),
                              hintText: 'add_calf_notes_hint'.tr(),
                              maxLines: 3,
                              keyboardType: TextInputType.multiline,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: verticalSpacing),

                  // Insurance Details
                  _buildSectionHeader('add_cow_purchase_area'.tr()),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildDateField(
                          controller: _insurancePurchaseDateController,
                          label: 'add_cow_purchase_date'.tr(),
                          hintText: 'add_cow_date_format'.tr(),
                          onTap: () => _selectDate(
                              context, _insurancePurchaseDateController),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildDateField(
                          controller: _insuranceExpiryDateController,
                          label: 'add_cow_expected_delivery'.tr(),
                          hintText: 'add_cow_date_format'.tr(),
                          onTap: () => _selectDate(
                              context, _insuranceExpiryDateController),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildFormField(
                          controller: _claimValueController,
                          label: 'finance_income_month'.tr(),
                          hintText: 'e.g., 50000',
                          keyboardType: TextInputType.number,
                          validator: (v) {
                            if (v != null && v.isNotEmpty) {
                              final parsed = double.tryParse(
                                  v.replaceAll(RegExp(r'[^0-9.]'), ''));
                              if (parsed == null || parsed < 0)
                                return 'Enter valid amount';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildFormField(
                          controller: _premiumValueController,
                          label: 'finance_expenses_month'.tr(),
                          hintText: 'e.g., 5000',
                          keyboardType: TextInputType.number,
                          validator: (v) {
                            if (v != null && v.isNotEmpty) {
                              final parsed = double.tryParse(
                                  v.replaceAll(RegExp(r'[^0-9.]'), ''));
                              if (parsed == null || parsed < 0)
                                return 'Enter valid amount';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: verticalSpacing),

                  // Farm Allocation
                  _buildSectionHeader('add_cow_block'.tr()),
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
                              value: _selectedBlockObj,
                              decoration:
                                  InputDecoration(labelText: 'add_cow_block'.tr()),
                              items: _blocks
                                  .map((block) => DropdownMenuItem<Block>(
                                        value: block,
                                        child: Text(block.name),
                                      ))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedBlockObj = v),
                              validator: (v) =>
                                  v == null ? 'add_cow_please_select_block'.tr() : null,
                            ),
                  SizedBox(height: verticalSpacing),

                  // Additional Notes
                  _buildSectionHeader('add_cow_notes'.tr()),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _notesController,
                    label: 'add_cow_notes'.tr(),
                    hintText: 'add_cow_notes_hint'.tr(),
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                  ),
                  const SizedBox(height: 32),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _submitting ? null : _submitForm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF166534),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: Text(
                        widget.isEditMode
                            ? 'add_cow_save_btn'.tr()
                            : 'add_cow_save_btn'.tr(),
                        style: TextStyle(
                            fontSize: _responsiveFontSize(16, context),
                            fontWeight: FontWeight.w600),
                      ),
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

  // ============================================================================
  // Widget builders
  // ============================================================================

  Widget _buildSectionHeader(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF166534).withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        title,
        style: TextStyle(
            fontSize: _responsiveFontSize(16, context),
            fontWeight: FontWeight.w700,
            color: const Color(0xFF166534)),
      ),
    );
  }

  Widget _buildFormField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: _responsiveFontSize(14, context),
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(
                fontSize: _responsiveFontSize(14, context),
                color: const Color(0xFF94A3B8)),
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

  Widget _buildDateField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    required VoidCallback onTap,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: _responsiveFontSize(14, context),
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
        const SizedBox(height: 8),
        InkWell(
          onTap: onTap,
          child: IgnorePointer(
            child: TextFormField(
              controller: controller,
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(
                    fontSize: _responsiveFontSize(14, context),
                    color: const Color(0xFF94A3B8)),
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

  Widget _buildDropdown({
    required String label,
    required String? value,
    required String hintText,
    required List<String> items,
    required Function(String?) onChanged,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: _responsiveFontSize(14, context),
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: value,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(
                fontSize: _responsiveFontSize(14, context),
                color: const Color(0xFF94A3B8)),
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
              .map((item) => DropdownMenuItem(
                  value: item,
                  child: Text(item,
                      style: TextStyle(
                          fontSize: _responsiveFontSize(14, context)))))
              .toList(),
          onChanged: onChanged,
          validator: validator,
        ),
      ],
    );
  }
}
