import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/cow_api_service.dart';
import '../models/block_model.dart';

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
    _loadParentCows();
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
  List<Map<String, dynamic>> _parentCows = [];
  bool _isLoadingParentCows = true;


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
  

  Future<void> _loadParentCows() async {
    try {
      final adultCows = await CowApiService.getAdultCows();
      if (!mounted) return;
      setState(() {
        _parentCows = adultCows;
        _isLoadingParentCows = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingParentCows = false);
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
  // ── Block validation (only required when blocks are available) ─
  if (_selectedBlockObj == null && _blocks.isNotEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Please select a block"),
        backgroundColor: Colors.red));
    return;
  }

  // ── Calf required field validation (before form validate) ──
  if (_hasCalf) {
    if (_calfTagController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please enter calf tag number"),
          backgroundColor: Colors.red));
      return;
    }
    if (_calfBirthDateController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please select calf birth date"),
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
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Saved offline — will sync when reconnected'),
          backgroundColor: Color(0xFF92400E),
          duration: Duration(seconds: 4),
        ));
        Navigator.pop(context, true);
        return;
      }
    }

    if (!mounted) return;
    Navigator.pop(context); // close loader

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(widget.isEditMode
          ? "Animal updated successfully!"
          : "Animal added successfully!"),
      backgroundColor: Colors.green,
    ));

    Navigator.pop(context, true); // return to previous screen with refresh signal

  } catch (e) {
    if (!mounted) return;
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

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text("Operation failed: $errorMsg"),
      backgroundColor: Colors.red,
    ));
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
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.isEditMode ? 'Edit Animal' : 'Add New Animal',
          style: TextStyle(
              fontSize: _responsiveFontSize(20, context),
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1E293B)),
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
                        ? 'Edit Animal Details'
                        : 'Animal Details',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(24, context),
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E293B)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.isEditMode
                        ? 'Update the details of the animal'
                        : 'Enter the complete details of the new animal',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(14, context),
                        color: const Color(0xFF64748B)),
                  ),
                  SizedBox(height: verticalSpacing),

                  // Basic Information
                  _buildSectionHeader('Basic Information'),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _serialNumberController,
                    label: 'Serial Number*',
                    hintText: 'e.g., FARM-2024-001',
                    validator: (v) => v == null || v.isEmpty
                        ? 'Please enter serial number'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _tagNumberController,
                    label: 'Tag Number (Registration)*',
                    hintText: 'e.g., UK-2024-001',
                    validator: (v) => v == null || v.isEmpty
                        ? 'Please enter tag number'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  _buildDropdown(
                    label: 'Breed*',
                    value: _selectedBreed,
                    hintText: 'Select breed',
                    items: _breedOptions,
                    onChanged: (v) => setState(() => _selectedBreed = v),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Please select breed' : null,
                  ),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _ageController,
                    label: 'Age*',
                    hintText: 'e.g., 4 years or 48 months',
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Please enter age';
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
                    label: 'Date of Birth',
                    hintText: 'DD/MM/YYYY',
                    onTap: () => _selectDate(context, _birthDateController),
                  ),
                  const SizedBox(height: 16),
                  // Dam (Mother) selector
                  _isLoadingParentCows
                      ? const SizedBox.shrink()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Dam (Mother)',
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(14, context),
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1E293B)),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              value: _selectedParentCowId,
                              decoration: InputDecoration(
                                hintText: 'Select mother cow (optional)',
                                hintStyle: TextStyle(
                                    fontSize: _responsiveFontSize(14, context),
                                    color: const Color(0xFF94A3B8)),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                        color: Color(0xFFE2E8F0))),
                                enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                        color: Color(0xFFE2E8F0))),
                                focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                        color: Color(0xFF166534))),
                                fillColor: Colors.white,
                                filled: true,
                              ),
                              items: [
                                DropdownMenuItem<String>(
                                  value: null,
                                  child: Text('None',
                                      style: TextStyle(
                                          fontSize:
                                              _responsiveFontSize(14, context),
                                          color: const Color(0xFF94A3B8))),
                                ),
                                ..._parentCows
                                    .where((c) =>
                                        c['id']?.toString() !=
                                        widget.cowData?['id']?.toString())
                                    .map((c) => DropdownMenuItem<String>(
                                          value: c['id']?.toString(),
                                          child: Text(
                                            c['tag_number']?.toString() ??
                                                c['id']?.toString() ??
                                                'Unknown',
                                            style: TextStyle(
                                                fontSize: _responsiveFontSize(
                                                    14, context)),
                                          ),
                                        ))
                                    .toList(),
                              ],
                              onChanged: (v) =>
                                  setState(() => _selectedParentCowId = v),
                            ),
                          ],
                        ),
                  SizedBox(height: verticalSpacing),

                  // Purchase Details
                  _buildSectionHeader('Purchase Details'),
                  const SizedBox(height: 16),
                  _buildDateField(
                    controller: _purchaseDateController,
                    label: 'Purchase Date*',
                    hintText: 'DD/MM/YYYY',
                    onTap: () => _selectDate(context, _purchaseDateController),
                    validator: (v) => v == null || v.isEmpty
                        ? 'Please select purchase date'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _purchaseAreaController,
                    label: 'Purchase Area',
                    hintText: 'e.g., Punjab, India',
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildFormField(
                          controller: _sellerNameController,
                          label: 'Seller Name',
                          hintText: 'e.g., John Doe',
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildFormField(
                          controller: _sellerContactController,
                          label: 'Seller Contact',
                          hintText: 'e.g., +91 9876543210',
                          keyboardType: TextInputType.phone,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: verticalSpacing),

                  // Reproduction Status
                  _buildSectionHeader('Reproduction Status'),
                  const SizedBox(height: 16),
                  _buildDropdown(
                    label: 'Status*',
                    value: _selectedStatus,
                    hintText: 'Select status',
                    items: _statusOptions,
                    onChanged: (v) {
                      setState(() {
                        _selectedStatus = v;
                        if (v != 'Pregnant') _selectedPregnancyMonth = null;
                        if (v != 'Lactating') _deliveryDateController.clear();
                      });
                    },
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Please select status' : null,
                  ),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _lactationCountController,
                    label: 'Lactation Count',
                    hintText: 'e.g., 3',
                    keyboardType: TextInputType.number,
                  ),
                  if (_selectedStatus == 'Pregnant') ...[
                    const SizedBox(height: 16),
                    _buildDropdown(
                      label: 'Pregnancy Month',
                      value: _selectedPregnancyMonth,
                      hintText: 'Select month',
                      items: _pregnancyMonths,
                      onChanged: (v) =>
                          setState(() => _selectedPregnancyMonth = v),
                    ),
                    const SizedBox(height: 16),
                    _buildDateField(
                      controller: _expectedDeliveryDateController,
                      label: 'Expected Delivery Date',
                      hintText: 'DD/MM/YYYY',
                      onTap: () =>
                          _selectDate(context, _expectedDeliveryDateController),
                    ),
                  ],
                  if (_selectedStatus == 'Lactating') ...[
                    const SizedBox(height: 16),
                    _buildDateField(
                      controller: _deliveryDateController,
                      label: 'Delivery Date*',
                      hintText: 'DD/MM/YYYY',
                      onTap: () =>
                          _selectDate(context, _deliveryDateController),
                      validator: (v) => v == null || v.isEmpty
                          ? 'Please select delivery date'
                          : null,
                    ),
                  ],
                  SizedBox(height: verticalSpacing),

                  // Calf Details Toggle
                  _buildSectionHeader('Calf Details'),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Does this cow have a calf?',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(14, context),
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1E293B)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Toggle to add calf information',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(12, context),
                                  color: const Color(0xFF64748B)),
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
                                    color: Color(0xFF166534), size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  'Calf Information',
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
                              label: 'Calf Tag Number*',
                              hintText: 'e.g., CALF-2024-001',
                              validator: _hasCalf
                                  ? (v) => v == null || v.isEmpty
                                      ? 'Please enter calf tag number'
                                      : null
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            _buildFormField(
                              controller: _calfSerialController,
                              label: 'Calf Serial Number',
                              hintText: 'e.g., FARM-CALF-001',
                            ),
                            const SizedBox(height: 16),
                            _buildDropdown(
                              label: 'Calf Breed',
                              value: _calfBreed,
                              hintText: 'Inherits cow breed if not set',
                              items: _breedOptions,
                              onChanged: (v) => setState(() => _calfBreed = v),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildDateField(
                                    controller: _calfBirthDateController,
                                    label: 'Birth Date*',
                                    hintText: 'DD/MM/YYYY',
                                    onTap: () => _selectDate(
                                        context, _calfBirthDateController),
                                    validator: _hasCalf
                                        ? (v) => v == null || v.isEmpty
                                            ? 'Please select birth date'
                                            : null
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildDropdown(
                                    label: 'Gender',
                                    value: _calfGender,
                                    hintText: 'Select gender',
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
                              label: 'Calf Notes',
                              hintText: 'Any notes about the calf...',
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
                  _buildSectionHeader('Insurance Details'),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildDateField(
                          controller: _insurancePurchaseDateController,
                          label: 'Purchase Date',
                          hintText: 'DD/MM/YYYY',
                          onTap: () => _selectDate(
                              context, _insurancePurchaseDateController),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildDateField(
                          controller: _insuranceExpiryDateController,
                          label: 'Expiry Date',
                          hintText: 'DD/MM/YYYY',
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
                          label: 'Claim Value',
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
                          label: 'Premium Value',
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
                  _buildSectionHeader('Farm Allocation'),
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
                              value: _selectedBlockObj,
                              decoration:
                                  const InputDecoration(labelText: 'Block*'),
                              items: _blocks
                                  .map((block) => DropdownMenuItem<Block>(
                                        value: block,
                                        child: Text(block.name),
                                      ))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedBlockObj = v),
                              validator: (v) =>
                                  v == null ? 'Please select block' : null,
                            ),
                  SizedBox(height: verticalSpacing),

                  // Additional Notes
                  _buildSectionHeader('Additional Notes'),
                  const SizedBox(height: 16),
                  _buildFormField(
                    controller: _notesController,
                    label: 'Notes',
                    hintText: 'Any additional information...',
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                  ),
                  const SizedBox(height: 32),

                  // Submit Button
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
                      child: Text(
                        widget.isEditMode
                            ? 'Update Animal'
                            : 'Add Animal to Farm',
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
                color: const Color(0xFF1E293B))),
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
                color: const Color(0xFF1E293B))),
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
                color: const Color(0xFF1E293B))),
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
