import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:dfms/screens/health/add_treatment_screen.dart';
import 'package:dfms/screens/health/report_issue_screen.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io' if (dart.library.html) 'package:universal_io/io.dart' as io;

import '../utils/constants.dart';
import '../utils/global_farm_data.dart';
import 'add_cow_screen.dart';
import '../services/cow_operation_service.dart';
import '../widgets/note_dialog.dart';
import '../services/cow_profile_service.dart';

class CowProfileScreen extends StatefulWidget {
  final String cowId;
  const CowProfileScreen({super.key, required this.cowId});

  @override
  State<CowProfileScreen> createState() => _CowProfileScreenState();
}

class _CowProfileScreenState extends State<CowProfileScreen> {
  List<Map<String, dynamic>> _milkRecords = [];
  bool _milkLoading = true;
  bool _milkError = false;

  List<Map<String, dynamic>> _healthRecords = [];
  bool _healthLoading = true;
  bool _healthError = false;

  List<Map<String, dynamic>> _feedRecords = [];
  bool _feedLoading = true;
  bool _feedError = false;

  // ── Lineage & additional profile data ─────────────────────────────────────
  String? _damTag;      // mother's tag number
  String? _damId;       // mother's cow ID (for navigation)
  List<Map<String, dynamic>> _vaccinations = [];
  List<Map<String, dynamic>> _movementNotes = [];

  final GlobalKey _pageKey = GlobalKey();

  String _activeTab = 'overview';
  bool _loading = true;
  Map<String, dynamic>? _cow;

  List<Map<String, dynamic>> _blocks = [];

  final List<_TabData> _tabs = [
    _TabData(id: 'overview', label: 'Overview', icon: Icons.description),
    _TabData(id: 'milk', label: 'Milk', icon: Icons.water_drop),
    _TabData(id: 'health', label: 'Health', icon: Icons.favorite),
    _TabData(id: 'feed', label: 'Feed', icon: Icons.restaurant),
  ];

  double _responsiveFontSize(double baseSize, BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    if (width > 800) return baseSize * 1.1;
    return baseSize;
  }

  @override
  void initState() {
    super.initState();
    _fetchCow();
    _fetchBlocks();
  }

  String _getBlockName(String? blockId) {
    if (blockId == null || blockId.isEmpty) return 'N/A';
    final block = _blocks.firstWhere(
      (b) => b['id'] == blockId,
      orElse: () => {'block_name': 'No block assigned'},
    );
    return block['block_name'] ?? 'No block assigned';
  }

  Future<void> _fetchCow() async {
    try {
      final data = await CowProfileService.getCow(widget.cowId);
      setState(() {
        _cow = _mapCowData(data);
        _loading = false;
      });
      _fetchMilkRecords();
      _fetchHealthRecords();
      _fetchFeedRecords();
      _fetchVaccinations();
      _fetchMovementNotes();
      // Look up parent cow (dam) tag if parent_cow_id exists
      final parentId = data['parent_cow_id']?.toString();
      if (parentId != null && parentId.isNotEmpty) {
        _fetchDamInfo(parentId);
      }
    } catch (e) {
      setState(() {
        _loading = false;
        _cow = null;
      });
      debugPrint("Cow fetch error: $e");
    }
  }

  Future<void> _fetchDamInfo(String parentId) async {
    try {
      final parentData = await CowProfileService.getCow(parentId);
      final tag = parentData['tag_number']?.toString() ?? '';
      if (mounted && tag.isNotEmpty) {
        setState(() {
          _damId = parentId;
          _damTag = tag;
          _cow!['dam'] = tag;
        });
      }
    } catch (e) {
      debugPrint("Dam info fetch error: $e");
    }
  }

  Future<void> _fetchVaccinations() async {
    try {
      final cowId = _cow?['id'] ?? widget.cowId;
      final records = await CowProfileService.getVaccinations(cowId);
      if (mounted) setState(() => _vaccinations = records);
    } catch (e) {
      debugPrint("Vaccinations fetch error: $e");
    }
  }

  Future<void> _fetchMovementNotes() async {
    try {
      final notes = await CowProfileService.getOperationNotes(widget.cowId);
      if (mounted) setState(() => _movementNotes = notes);
    } catch (e) {
      debugPrint("Movement notes fetch error: $e");
      // Movement log silently fails — static fallback shown in UI
    }
  }

  Future<void> _fetchBlocks() async {
    try {
      final blocks = await CowProfileService.getBlocks();
      setState(() {
        _blocks = blocks;
        if (_cow != null) {
          _cow!['block'] = _getBlockName(_cow!['block_id']);
        }
      });
    } catch (e) {
      debugPrint("Blocks fetch error: $e");
    }
  }

  Future<void> _fetchHealthRecords() async {
    try {
      if (_cow == null) return;
      final tag = _cow!['tag'];
      final response = await CowProfileService.getHealthRecords(tag);
      response.sort((a, b) {
        final dateA = DateTime.tryParse(a['treatment_date'] ?? '');
        final dateB = DateTime.tryParse(b['treatment_date'] ?? '');
        if (dateA == null || dateB == null) return 0;
        return dateB.compareTo(dateA);
      });
      setState(() {
        _healthRecords = response;
        _healthLoading = false;
      });
    } catch (e) {
      debugPrint("Health fetch error: $e");
      setState(() { _healthLoading = false; _healthError = true; });
    }
  }
  Future<void> _fetchMilkRecords() async {
    try {
      final records = await CowProfileService.getMilkRecords(widget.cowId);
      records.sort((a, b) {
        final dateA = DateTime.tryParse(a['entry_date'] ?? a['date'] ?? '');
        final dateB = DateTime.tryParse(b['entry_date'] ?? b['date'] ?? '');
        if (dateA == null || dateB == null) return 0;
        return dateB.compareTo(dateA);
      });
      setState(() {
        _milkRecords = records;
        _milkLoading = false;
      });
    } catch (e) {
      debugPrint("Milk fetch error: $e");
      setState(() { _milkLoading = false; _milkError = true; });
    }
  }

  Future<void> _fetchFeedRecords() async {
  try {
    final records = await CowProfileService.getFeedRecords(widget.cowId);
    // Sort by entry date descending
    records.sort((a, b) {
      final dateA = DateTime.tryParse(a['entry_date'] ?? '');
      final dateB = DateTime.tryParse(b['entry_date'] ?? '');
      if (dateA == null || dateB == null) return 0;
      return dateB.compareTo(dateA);
    });
    setState(() {
      _feedRecords = records;
      _feedLoading = false;
    });
  } catch (e) {
    debugPrint("Feed fetch error: $e");
    setState(() { _feedLoading = false; _feedError = true; });
  }
}
  // ================= FIXED FEED FETCHING =================
  // Transforms the flat API feed records into the expected { entry_date, items: [...] } format
  // Future<void> _fetchFeedRecords() async {
  //   try {
  //     final rawResponse = await CowProfileService.getFeedRecords(widget.cowId);
  //     // rawResponse already comes from the service, but we ensure transformation here
  //     final List<Map<String, dynamic>> transformed = [];

  //     for (var record in rawResponse) {
  //       final items = <Map<String, dynamic>>[];
  //       void addItem(String feedName, dynamic morningVal, dynamic eveningVal,
  //           String unit) {
  //         double morning = _parseDouble(morningVal);
  //         double evening = _parseDouble(eveningVal);
  //         if (morning > 0 || evening > 0) {
  //           items.add({
  //             'feed_name': feedName,
  //             'morning_quantity': morning,
  //             'evening_quantity': evening,
  //             'unit': unit,
  //           });
  //         }
  //       }

  //       addItem('Concentrate', record['morning_concentrate'],
  //           record['evening_concentrate'], 'kg');
  //       addItem('Dry Grass', record['morning_dry_grass'],
  //           record['evening_dry_grass'], 'kg');
  //       addItem('Green Grass', record['morning_green_grass'],
  //           record['evening_green_grass'], 'kg');
  //       addItem(
  //           'Maize', record['morning_maize'], record['evening_maize'], 'kg');
  //       addItem('Protein', record['morning_protein'], record['evening_protein'],
  //           'kg');
  //       addItem('Mineral', record['morning_mineral'], record['evening_mineral'],
  //           'g');
  //       // Add other fields if needed (RM, Oil Cakes, Salts, Calcium, Jaggery, etc.)
  //       addItem('RM', record['morning_rm'], record['evening_rm'], 'kg');
  //       addItem('Oil Cakes', record['morning_oil_cakes'],
  //           record['evening_oil_cakes'], 'kg');
  //       addItem('Salts', record['morning_salts'], record['evening_salts'], 'g');
  //       if (record['calcium'] != null && _parseDouble(record['calcium']) > 0) {
  //         items.add({
  //           'feed_name': 'Calcium',
  //           'morning_quantity': _parseDouble(record['calcium']),
  //           'evening_quantity': 0.0,
  //           'unit': 'g'
  //         });
  //       }
  //       if (record['magnesium'] != null &&
  //           _parseDouble(record['magnesium']) > 0) {
  //         items.add({
  //           'feed_name': 'Magnesium',
  //           'morning_quantity': _parseDouble(record['magnesium']),
  //           'evening_quantity': 0.0,
  //           'unit': 'g'
  //         });
  //       }
  //       if (record['jaggery'] != null && _parseDouble(record['jaggery']) > 0) {
  //         items.add({
  //           'feed_name': 'Jaggery',
  //           'morning_quantity': _parseDouble(record['jaggery']),
  //           'evening_quantity': 0.0,
  //           'unit': 'kg'
  //         });
  //       }
  //       if (record['mustard_oil'] != null &&
  //           _parseDouble(record['mustard_oil']) > 0) {
  //         items.add({
  //           'feed_name': 'Mustard Oil',
  //           'morning_quantity': _parseDouble(record['mustard_oil']),
  //           'evening_quantity': 0.0,
  //           'unit': 'L'
  //         });
  //       }

  //       if (items.isNotEmpty) {
  //         transformed.add({
  //           'id': record['id'],
  //           'entry_date': record['entry_date'],
  //           'created_at': record['created_at'],
  //           'items': items,
  //         });
  //       }
  //     }

  //     transformed.sort((a, b) {
  //       final dateA = DateTime.tryParse(a['entry_date'] ?? '');
  //       final dateB = DateTime.tryParse(b['entry_date'] ?? '');
  //       if (dateA == null || dateB == null) return 0;
  //       return dateB.compareTo(dateA);
  //     });

  //     setState(() {
  //       _feedRecords = transformed;
  //       _feedLoading = false;
  //     });
  //   } catch (e) {
  //     debugPrint("Feed fetch error: $e");
  //     setState(() {
  //       _feedLoading = false;
  //     });
  //   }
  // }

  // ================= DATA MAPPING =================
  Map<String, dynamic> _mapCowData(Map<String, dynamic> data) {
    String getString(String key) => data[key]?.toString() ?? 'N/A';

    String formatDate(dynamic dateValue) {
      if (dateValue == null) return 'N/A';
      try {
        if (dateValue is String) {
          final date = DateTime.tryParse(dateValue);
          if (date != null) return '${date.day}/${date.month}/${date.year}';
        }
        return dateValue.toString();
      } catch (e) {
        return dateValue.toString();
      }
    }

    String calculateAge() {
      if (data['date_of_birth'] != null) {
        try {
          final birth = DateTime.parse(data['date_of_birth']);
          final now = DateTime.now();
          final years = now.year - birth.year;
          final months = now.month - birth.month;
          if (months < 0) return '${years - 1} Years ${12 + months} Months';
          return '$years Years $months Months';
        } catch (e) {
          return data['date_of_birth'].toString();
        }
      } else if (data['age'] != null) {
        return '${data['age']} Years';
      }
      return 'N/A';
    }

    // ── Calving countdown ──────────────────────────────────────────────────────
    String calvingCountdown() {
      final rawDelivery = data['expected_delivery_date'];
      if (rawDelivery == null) return 'N/A';
      try {
        final deliveryDate = DateTime.parse(rawDelivery.toString());
        final today = DateTime.now();
        final diff = deliveryDate.difference(today).inDays;
        if (diff < 0) return 'Overdue by ${(-diff)} days';
        if (diff == 0) return 'Today!';
        return '$diff days remaining';
      } catch (_) {
        return 'N/A';
      }
    }

    return {
      'id': getString('id'),
      'tag': getString('tag_number'),
      'serial': getString('serial_number'),
      'breed': getString('breed'),
      'age': calculateAge(),
      'status': _capitalizeFirst(getString('status')),
      'lactation': data['lactation_count'] ?? 0,
      'block_id': data['block_id']?.toString() ?? '',
      'block': data['block_name'] != null
          ? '${data['block_name']}'
          : (data['block_id'] != null ? 'Block ${data['block_id']}' : 'N/A'),
      'milkAvg': data['average_milk_production'] != null
          ? '${double.parse(data['average_milk_production'].toString()).toStringAsFixed(1)} L'
          : 'N/A',
      'lastMilked': formatDate(data['last_milked_date']),
      'purchaseDate': formatDate(data['purchase_date']),
      'purchaseArea': getString('purchase_area'),
      'sellerName': getString('seller_name'),
      'sellerContact': getString('seller_contact'),
      'insurancePurchase': formatDate(data['insurance_purchase_date']),
      'insuranceExpiry': formatDate(data['insurance_expiry_date']),
      'insurance': data['insurance_expiry_date'] != null
          ? 'Valid until ${formatDate(data['insurance_expiry_date'])}'
          : 'Not Insured',
      'claimValue':
          data['claim_value'] != null ? '₹${data['claim_value']}' : 'N/A',
      'premiumValue':
          data['premium_value'] != null ? '₹${data['premium_value']}' : 'N/A',
      'notes': getString('notes'),
      'pregnancyMonth': data['pregnancy_month'] != null
          ? '${data['pregnancy_month']} months'
          : 'N/A',
      'deliveryDate': formatDate(data['delivery_date']),
      'expectedDelivery': formatDate(data['expected_delivery_date']),
      'hasCalf': data['has_calf'] == true ? 'Yes' : 'No',
      'calfGender': 'N/A',
      'calfAge': 'N/A',
      'isNewborn': 'No',
      'raw_age': data['age'],
      'raw_lactation_count': data['lactation_count'],
      'raw_pregnancy_month': data['pregnancy_month'],
      'raw_has_calf': data['has_calf'],
      'raw_calf_gender': null,
      'raw_calf_age': null,
      'raw_is_newborn': null,
      'raw_purchase_date': data['purchase_date'],
      'raw_expected_delivery_date': data['expected_delivery_date'],
      'raw_delivery_date': data['delivery_date'],
      'raw_insurance_purchase_date': data['insurance_purchase_date'],
      'raw_insurance_expiry_date': data['insurance_expiry_date'],
      'raw_claim_value': data['claim_value'],
      'raw_premium_value': data['premium_value'],
      'healthScore': data['health_score']?.toString() ?? 'N/A',
      'medicalHistory': 'N/A',
      'feedType': 'N/A',
      'dailyFeed': 'N/A',
      'bodyCondition': 'N/A',
      'origin': getString('purchase_area'),
      'identification': 'Ear Tag',
      'dateOfJoin': formatDate(data['purchase_date']),
      'lastVaccination': 'N/A',
      'nextVaccination': 'N/A',
      'weight': 'N/A',
      'calvingHistory': '${data['lactation_count'] ?? 0} calves',
      'lastCalving': formatDate(data['delivery_date']),
      'pregnancyStatus':
          data['pregnancy_month'] != null ? 'Pregnant' : 'Not Pregnant',
      'expectedCalving': formatDate(data['expected_delivery_date']),
      'calvingCountdown': calvingCountdown(),
      'sire': 'N/A',
      'dam': 'N/A',
      'birthDate': formatDate(data['date_of_birth']),
      // raw parent cow id for dam lookup
      'raw_parent_cow_id': data['parent_cow_id']?.toString() ?? '',
    };
  }

  String _capitalizeFirst(String text) {
    if (text.isEmpty || text == 'N/A') return text;
    return text[0].toUpperCase() + text.substring(1).toLowerCase();
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString).toLocal();
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
    }
  }

  // ================= SHARE OPTIONS =================
  void _showShareOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.5,
          minChildSize: 0.3,
          maxChildSize: 0.8,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  color: Colors.white),
              child: Column(
                children: [
                  Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(top: 8, bottom: 16),
                      decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(2))),
                  Text('Share Cow Profile',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(18, context),
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E293B))),
                  const SizedBox(height: 8),
                  Text('Share details of ${_cow?['tag'] ?? 'Cow'}',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(14, context),
                          color: const Color(0xFF64748B))),
                  const SizedBox(height: 24),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      shrinkWrap: true,
                      children: [
                        _buildShareOption(
                            icon: Icons.picture_as_pdf,
                            label: 'Share as PDF',
                            onTap: () {
                              Navigator.pop(context);
                              _shareAsPDF();
                            }),
                        const SizedBox(height: 12),
                        _buildShareOption(
                            icon: Icons.share,
                            label: 'Share as Image',
                            onTap: () {
                              Navigator.pop(context);
                              _shareAsImage();
                            }),
                        const SizedBox(height: 12),
                        _buildShareOption(
                            icon: Icons.print,
                            label: 'Print Profile',
                            onTap: () {
                              Navigator.pop(context);
                              _printProfile();
                            }),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8))),
                        child: Text('Cancel',
                            style: TextStyle(
                                color: const Color(0xFF64748B),
                                fontWeight: FontWeight.w600,
                                fontSize: _responsiveFontSize(14, context))),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildShareOption(
      {required IconData icon,
      required String label,
      required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0))),
          child: Row(
            children: [
              Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, color: const Color(0xFF3B82F6), size: 20)),
              const SizedBox(width: 12),
              Text(label,
                  style: TextStyle(
                      fontSize: _responsiveFontSize(16, context),
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E293B))),
              const Spacer(),
              Icon(Icons.arrow_forward_ios,
                  size: 16, color: const Color(0xFF64748B)),
            ],
          ),
        ),
      ),
    );
  }

  String _extractNumericValue(String value) {
    if (value == 'N/A' || value.isEmpty) return '0';
    final RegExp regex = RegExp(r'[\d.]+');
    final match = regex.firstMatch(value);
    return match?.group(0) ?? '0';
  }

  double _parseToDouble(String value) {
    try {
      final numericStr = _extractNumericValue(value);
      return double.parse(numericStr);
    } catch (e) {
      return 0.0;
    }
  }

  // ================= PDF GENERATION =================
  Future<Uint8List> _generatePDF() async {
    if (_cow == null) throw Exception('No cow data available');
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Container(
            alignment: pw.Alignment.center,
            child: pw.Column(children: [
              pw.Text(globalFarmData['farm_name'] ?? 'Farm',
                  style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.green800)),
              pw.SizedBox(height: 8),
              pw.Text('Cow Profile Report',
                  style: pw.TextStyle(fontSize: 18, color: PdfColors.grey700)),
              pw.SizedBox(height: 16),
              pw.Divider(),
              pw.SizedBox(height: 16),
            ]),
          ),
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8))),
            child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Tag: ${_cow!['tag']}',
                            style: pw.TextStyle(
                                fontSize: 16, fontWeight: pw.FontWeight.bold)),
                        pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            decoration: pw.BoxDecoration(
                                color: _getPdfStatusColor(_cow!['status']),
                                borderRadius: const pw.BorderRadius.all(
                                    pw.Radius.circular(12))),
                            child: pw.Text(_cow!['status'],
                                style: pw.TextStyle(
                                    color: PdfColors.white, fontSize: 10))),
                      ]),
                  pw.SizedBox(height: 8),
                  pw.Text('Breed: ${_cow!['breed']}',
                      style: const pw.TextStyle(fontSize: 12)),
                  pw.Text('Age: ${_cow!['age']}',
                      style: const pw.TextStyle(fontSize: 12)),
                  pw.Text('Block: ${_cow!['block']}',
                      style: const pw.TextStyle(fontSize: 12)),
                ]),
          ),
          pw.SizedBox(height: 24),
          pw.Row(children: [
            _buildPdfStatCard('Lactation', _cow!['lactation'].toString()),
            pw.SizedBox(width: 12),
            _buildPdfStatCard(
                'Daily Avg', _extractNumericValue(_cow!['milkAvg']) + ' L'),
            pw.SizedBox(width: 12),
            _buildPdfStatCard('Health', _cow!['healthScore']),
          ]),
          pw.SizedBox(height: 24),
          pw.Text('BASIC INFORMATION',
              style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green700)),
          pw.SizedBox(height: 8),
          _buildPdfDetailTable([
            ['Date of Join', _cow!['dateOfJoin']],
            ['Weight', _cow!['weight']],
            ['Body Condition', _cow!['bodyCondition']],
            ['Origin', _cow!['origin']],
          ]),
          pw.SizedBox(height: 16),
          pw.Text('REPRODUCTION',
              style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green700)),
          pw.SizedBox(height: 8),
          _buildPdfDetailTable([
            ['Lactation Number', _cow!['lactation'].toString()],
            ['Calving History', _cow!['calvingHistory']],
            ['Last Calving', _cow!['lastCalving']],
            ['Pregnancy Status', _cow!['pregnancyStatus']],
            ['Expected Calving', _cow!['expectedCalving']],
          ]),
          pw.SizedBox(height: 16),
          pw.Text('HEALTH & VACCINATION',
              style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green700)),
          pw.SizedBox(height: 8),
          _buildPdfDetailTable([
            ['Health Score', _cow!['healthScore']],
            ['Last Vaccination', _cow!['lastVaccination']],
            ['Next Vaccination', _cow!['nextVaccination']],
          ]),
          pw.SizedBox(height: 16),
          if (_milkRecords.isNotEmpty) ...[
            pw.Text('RECENT MILK RECORDS',
                style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.green700)),
            pw.SizedBox(height: 8),
            ..._milkRecords
                .take(5)
                .map((record) => pw.Container(
                      margin: const pw.EdgeInsets.only(bottom: 4),
                      child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                                _formatPdfDate(
                                    record['entry_date'] ?? record['date']),
                                style: const pw.TextStyle(fontSize: 11)),
                            pw.Text(
                                '${_parseToDouble((record['morning_milk'] ?? record['quantity']).toString()) + _parseToDouble((record['evening_milk'] ?? '0').toString())} L',
                                style: pw.TextStyle(
                                    fontSize: 11,
                                    fontWeight: pw.FontWeight.bold)),
                          ]),
                    ))
                .toList(),
            pw.SizedBox(height: 16),
          ],
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                    'Generated on: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
                    style: pw.TextStyle(fontSize: 8, color: PdfColors.grey500)),
                pw.Text('${globalFarmData['farm_name'] ?? 'Farm'} - Livestock Management System',
                    style: pw.TextStyle(fontSize: 8, color: PdfColors.grey500)),
              ]),
        ],
      ),
    );
    return pdf.save();
  }

  pw.Widget _buildPdfStatCard(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8))),
        child: pw.Column(children: [
          pw.Text(label,
              style: pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
          pw.SizedBox(height: 4),
          pw.Text(value,
              style:
                  pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        ]),
      ),
    );
  }

  pw.Widget _buildPdfDetailTable(List<List<String>> rows) {
    return pw.Container(
      decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4))),
      child: pw.Column(
        children: rows
            .map((row) => pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: pw.BoxDecoration(
                      border: pw.Border(
                          bottom: rows.last == row
                              ? pw.BorderSide.none
                              : pw.BorderSide(color: PdfColors.grey300))),
                  child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(row[0],
                            style: pw.TextStyle(
                                fontSize: 11, color: PdfColors.grey700)),
                        pw.Text(row[1],
                            style: pw.TextStyle(
                                fontSize: 11, fontWeight: pw.FontWeight.bold)),
                      ]),
                ))
            .toList(),
      ),
    );
  }

  PdfColor _getPdfStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'lactating':
        return PdfColors.green700;
      case 'pregnant':
        return PdfColors.purple700;
      case 'dry':
        return PdfColors.orange700;
      case 'calf':
        return PdfColors.blue700;
      case 'sick':
        return PdfColors.red700;
      default:
        return PdfColors.grey700;
    }
  }

  String _formatPdfDate(dynamic dateValue) {
    if (dateValue == null) return 'N/A';
    try {
      if (dateValue is String) {
        final date = DateTime.tryParse(dateValue);
        if (date != null) return DateFormat('dd/MM/yyyy').format(date);
      }
      return dateValue.toString();
    } catch (e) {
      return dateValue.toString();
    }
  }

  Future<void> _shareAsPDF() async {
    if (_cow == null) return;
    try {
      if (!context.mounted) return;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()));
      final pdfBytes = await _generatePDF();
      if (kIsWeb) {
        await Share.shareXFiles([
          XFile.fromData(pdfBytes,
              mimeType: 'application/pdf',
              name: 'cow_profile_${_cow!['tag']}.pdf')
        ], text: 'Cow Profile - ${_cow!['tag']}');
      } else {
        final tempDir = await getTemporaryDirectory();
        final file = io.File('${tempDir.path}/cow_profile_${_cow!['tag']}.pdf');
        await file.writeAsBytes(pdfBytes);
        await Share.shareXFiles([XFile(file.path)],
            text: 'Cow Profile - ${_cow!['tag']}');
      }
      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Unable to share PDF: $e'),
            backgroundColor: const Color(0xFFDC2626)));
      }
    }
  }

  Future<void> _shareAsImage() async {
    if (_cow == null) return;
    try {
      if (!context.mounted) return;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()));
      await Future.delayed(const Duration(milliseconds: 100));
      final imageBytes = await _capturePageImage();
      if (kIsWeb) {
        await Share.shareXFiles([
          XFile.fromData(imageBytes,
              mimeType: 'image/png', name: 'cow_profile_${_cow!['tag']}.png')
        ], text: 'Cow Profile - ${_cow!['tag']}');
      } else {
        final tempDir = await getTemporaryDirectory();
        final file = io.File('${tempDir.path}/cow_profile_${_cow!['tag']}.png');
        await file.writeAsBytes(imageBytes);
        await Share.shareXFiles([XFile(file.path)],
            text: 'Cow Profile - ${_cow!['tag']}');
      }
      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Unable to share image: $e'),
            backgroundColor: const Color(0xFFDC2626)));
      }
    }
  }

  Future<Uint8List> _capturePageImage() async {
    try {
      final boundary =
          _pageKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image =
          await boundary.toImage(pixelRatio: ui.window.devicePixelRatio);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('Failed to capture image');
      return byteData.buffer.asUint8List();
    } catch (e) {
      debugPrint('Screenshot error: $e');
      rethrow;
    }
  }

  Future<void> _printProfile() async {
    if (_cow == null) return;
    try {
      if (!context.mounted) return;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()));
      final pdfBytes = await _generatePDF();
      if (context.mounted) Navigator.pop(context);
      await Printing.layoutPdf(
          onLayout: (format) async => pdfBytes,
          name: 'Cow_Profile_${_cow!['tag']}.pdf');
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Unable to print: $e'),
            backgroundColor: const Color(0xFFDC2626)));
      }
    }
  }

  // ================= MENU OPTIONS =================
  void _showMenuOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          minChildSize: 0.3,
          maxChildSize: 0.8,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  color: Colors.white),
              child: Column(
                children: [
                  Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(top: 8, bottom: 16),
                      decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(2))),
                  Text('Cow Options',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(18, context),
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E293B))),
                  const SizedBox(height: 8),
                  Text('Actions for ${_cow?['tag'] ?? 'Cow'}',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(14, context),
                          color: const Color(0xFF64748B))),
                  const SizedBox(height: 24),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      shrinkWrap: true,
                      children: [
                        _buildMenuOption(
                            icon: Icons.edit,
                            label: 'Edit Profile',
                            onTap: () {
                              Navigator.pop(context);
                              _editCowProfile();
                            }),
                        const SizedBox(height: 12),
                        _buildMenuOption(
                            icon: Icons.delete,
                            label: 'Delete Cow',
                            color: const Color(0xFFEF4444),
                            onTap: () {
                              Navigator.pop(context);
                              _deleteCowWithNote();
                            }),
                        const SizedBox(height: 12),
                        _buildMenuOption(
                            icon: Icons.block,
                            label: 'Move to Different Block',
                            onTap: () {
                              Navigator.pop(context);
                              _moveToBlockWithNote();
                            }),
                        const SizedBox(height: 12),
                        _buildMenuOption(
                            icon: Icons.medical_services,
                            label: 'Add Health Record',
                            onTap: () {
                              Navigator.pop(context);
                              _addHealthRecord();
                            }),
                        const SizedBox(height: 12),
                        _buildMenuOption(
                            icon: Icons.flag,
                            label: 'Report Issue',
                            onTap: () {
                              Navigator.pop(context);
                              _reportIssue();
                            }),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8))),
                        child: Text('Cancel',
                            style: TextStyle(
                                color: const Color(0xFF64748B),
                                fontWeight: FontWeight.w600,
                                fontSize: _responsiveFontSize(14, context))),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMenuOption(
      {required IconData icon,
      required String label,
      VoidCallback? onTap,
      Color color = const Color(0xFF3B82F6)}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0))),
          child: Row(
            children: [
              Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, color: color, size: 20)),
              const SizedBox(width: 12),
              Text(label,
                  style: TextStyle(
                      fontSize: _responsiveFontSize(16, context),
                      fontWeight: FontWeight.w600,
                      color: color == const Color(0xFFEF4444)
                          ? color
                          : const Color(0xFF1E293B))),
              const Spacer(),
              Icon(Icons.arrow_forward_ios,
                  size: 16, color: const Color(0xFF64748B)),
            ],
          ),
        ),
      ),
    );
  }

  void _editCowProfile() {
    if (_cow == null) return;
    final Map<String, dynamic> cowDataForEdit = {
      'id': _cow!['id'],
      'tag': _cow!['tag'],
      'serial': _cow!['serial'],
      'breed': _cow!['breed'],
      'age': _cow!['age'],
      'lactation': _cow!['lactation'],
      'status': _cow!['status'],
      'block_id': _cow!['block_id'],
      'block_name': _cow!['block'],
      'purchaseArea': _cow!['purchaseArea'],
      'sellerName': _cow!['sellerName'],
      'sellerContact': _cow!['sellerContact'],
      'insurance': _cow!['insurance'],
      'claimValue': _cow!['claimValue'],
      'premiumValue': _cow!['premiumValue'],
      'notes': _cow!['notes'],
      'pregnancyMonth': _cow!['pregnancyMonth'],
      'deliveryDate': _cow!['deliveryDate'],
      'expectedDelivery': _cow!['expectedDelivery'],
      'hasCalf': _cow!['hasCalf'] == 'Yes',
      'calfGender': 'N/A',
      'calfAge': 'N/A',
      'isNewborn': false,
      'raw_age': _cow!['raw_age'],
      'raw_lactation_count': _cow!['raw_lactation_count'],
      'raw_pregnancy_month': _cow!['raw_pregnancy_month'],
      'raw_has_calf': _cow!['raw_has_calf'],
      'raw_calf_gender': null,
      'raw_calf_age': null,
      'raw_is_newborn': null,
      'raw_purchase_date': _cow!['raw_purchase_date'],
      'raw_expected_delivery_date': _cow!['raw_expected_delivery_date'],
      'raw_delivery_date': _cow!['raw_delivery_date'],
      'raw_insurance_purchase_date': _cow!['raw_insurance_purchase_date'],
      'raw_insurance_expiry_date': _cow!['raw_insurance_expiry_date'],
      'raw_claim_value': _cow!['raw_claim_value'],
      'raw_premium_value': _cow!['raw_premium_value'],
    };
    Navigator.push(
            context,
            MaterialPageRoute(
                builder: (context) =>
                    AddCowScreen(cowData: cowDataForEdit, isEditMode: true)))
        .then((updated) {
      if (updated == true) _fetchCow();
    });
  }

  void _deleteCowWithNote() {
    if (_cow == null) return;
    showDialog(
      context: context,
      builder: (context) => NoteDialog(
        title: 'Delete Cow',
        action: 'delete',
        cowTag: _cow!['tag'],
        onConfirm: (note) async {
          Navigator.pop(context);
          bool confirm = await showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                        title: const Text('Confirm Delete'),
                        content: Text(
                            'Are you sure you want to delete ${_cow!['tag']}?'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel')),
                          ElevatedButton(
                              onPressed: () => Navigator.pop(context, true),
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFEF4444)),
                              child: const Text('Delete')),
                        ],
                      )) ??
              false;
          if (confirm) _performDelete(note);
        },
      ),
    );
  }

  Future<void> _performDelete(String note) async {
    try {
      if (!context.mounted) return;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()));
      await CowOperationService.deleteCow(widget.cowId);
      if (note.isNotEmpty) {
        await CowOperationService.logOperationNote({
          'cow_id': widget.cowId,
          'cow_tag': _cow!['tag'],
          'operation_type': 'delete',
          'note': note,
          'timestamp': DateTime.now().toIso8601String()
        });
      }
      if (context.mounted) Navigator.pop(context);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${_cow!['tag']} deleted successfully'),
            backgroundColor: const Color(0xFF10B981)));
        context.pop();
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Delete failed: $e'),
            backgroundColor: const Color(0xFFDC2626)));
      }
    }
  }

  void _moveToBlockWithNote() {
    if (_cow == null || _blocks.isEmpty) return;
    String currentBlockId = _cow!['block_id'] ?? '';
    if (currentBlockId.isEmpty) currentBlockId = _cow!['blockId'] ?? '';
    String selectedBlockId = '';
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final availableBlocks =
              _blocks.where((block) => block['id'] != currentBlockId).toList();
          return AlertDialog(
            title: const Text('Move to Block'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.block, color: Color(0xFF3B82F6), size: 48),
              const SizedBox(height: 16),
              Text('Select new block for ${_cow!['tag']}',
                  style: TextStyle(
                      fontSize: _responsiveFontSize(14, context),
                      color: const Color(0xFF6B7280))),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedBlockId.isNotEmpty ? selectedBlockId : null,
                hint: const Text('Select a block'),
                decoration: const InputDecoration(
                    labelText: 'Select Block', border: OutlineInputBorder()),
                items: availableBlocks
                    .map<DropdownMenuItem<String>>((block) =>
                        DropdownMenuItem<String>(
                            value: block['id'],
                            child: Text(block['block_name'] ?? 'Unknown')))
                    .toList(),
                onChanged: (value) => setState(() => selectedBlockId = value!),
                validator: (value) => value == null || value.isEmpty
                    ? 'Please select a block'
                    : null,
              ),
              if (availableBlocks.isEmpty)
                Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('No other blocks available',
                        style: TextStyle(
                            color: Colors.red,
                            fontSize: _responsiveFontSize(12, context)))),
            ]),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: selectedBlockId.isEmpty
                    ? null
                    : () async {
                        Navigator.pop(context);
                        await _performMove(selectedBlockId, '');
                      },
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF3B82F6)),
                child: const Text('Move'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _performMove(String blockId, String note) async {
    try {
      if (!context.mounted) return;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()));
      final selectedBlock = _blocks.firstWhere(
          (block) => block['id'] == blockId,
          orElse: () => {'block_name': 'No block assigned'});
      await CowOperationService.moveCowToBlock(widget.cowId, blockId);
      if (context.mounted) Navigator.pop(context);
      await _fetchCow();
      await _fetchBlocks();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                '${_cow!['tag']} moved to ${selectedBlock['block_name']} successfully'),
            backgroundColor: const Color(0xFF10B981),
            duration: const Duration(seconds: 2)));
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Failed to move cow: $e'),
            backgroundColor: const Color(0xFFDC2626),
            duration: const Duration(seconds: 3)));
      }
    }
  }

  void _addHealthRecord() {
    Navigator.push(context,
            MaterialPageRoute(builder: (context) => AddTreatmentScreen()))
        .then((added) {
      if (added == true) _fetchHealthRecords();
    });
  }

  void _reportIssue() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ReportIssueScreen()),
    );
  }

  // ================= BUILD METHOD =================
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 800;
    final horizontalPadding = isDesktop ? 32.0 : 16.0;
    final verticalSpacing = isDesktop ? 24.0 : 16.0;

    if (_loading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const CircularProgressIndicator(color: Color(0xFF166534)),
          const SizedBox(height: 16),
          Text('Loading cow details...',
              style: TextStyle(
                  fontSize: _responsiveFontSize(16, context),
                  color: const Color(0xFF64748B))),
        ])),
      );
    }
    if (_cow == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
              onPressed: () => context.pop()),
          title: Text('Cow Profile',
              style: TextStyle(
                  color: const Color(0xFF1E293B),
                  fontSize: _responsiveFontSize(18, context))),
          backgroundColor: Colors.white,
        ),
        body: Center(
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.error_outline, size: 48, color: Color(0xFFDC2626)),
          const SizedBox(height: 16),
          Text('Cow not found',
              style: TextStyle(
                  fontSize: _responsiveFontSize(18, context),
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E293B))),
          const SizedBox(height: 8),
          Text('Unable to load cow details',
              style: TextStyle(
                  color: const Color(0xFF64748B),
                  fontSize: _responsiveFontSize(14, context))),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => context.pop(),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white),
            child: Text('Go Back',
                style: TextStyle(fontSize: _responsiveFontSize(14, context))),
          ),
        ])),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              children: [
                // App Bar
                Container(
                    color: Colors.white,
                    padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding, vertical: 8),
                    child: Row(children: [
                      SizedBox(
                          width: 48,
                          height: 48,
                          child: IconButton(
                              onPressed: () => context.pop(),
                              icon: Icon(Icons.arrow_back,
                                  color: AppColors.textSecondary, size: 20),
                              padding: EdgeInsets.zero)),
                      Expanded(
                          child: Center(
                              child: Text('Cow Profile',
                                  style: TextStyle(
                                      fontSize:
                                          _responsiveFontSize(18, context),
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                      overflow: TextOverflow.ellipsis),
                                  maxLines: 1))),
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(
                            width: 40,
                            height: 40,
                            child: DecoratedBox(
                                decoration: BoxDecoration(
                                    color: const Color(0xFFFAFAF9),
                                    borderRadius: BorderRadius.circular(20)),
                                child: IconButton(
                                    onPressed: _showShareOptions,
                                    icon: Icon(Icons.share,
                                        size: 18,
                                        color: AppColors.textSecondary),
                                    padding: EdgeInsets.zero))),
                        const SizedBox(width: 4),
                        SizedBox(
                            width: 40,
                            height: 40,
                            child: DecoratedBox(
                                decoration: BoxDecoration(
                                    color: const Color(0xFFFAFAF9),
                                    borderRadius: BorderRadius.circular(20)),
                                child: IconButton(
                                    onPressed: _showMenuOptions,
                                    icon: Icon(Icons.more_vert,
                                        size: 18,
                                        color: AppColors.textSecondary),
                                    padding: EdgeInsets.zero))),
                      ]),
                    ])),
                const Divider(height: 1, color: Color(0xFFE7E5E4)),
                Expanded(
                  child: RepaintBoundary(
                    key: _pageKey,
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      padding: EdgeInsets.only(
                          left: horizontalPadding,
                          right: horizontalPadding,
                          top: 16,
                          bottom: 8),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildProfileCard(context),
                            SizedBox(height: verticalSpacing),
                            SizedBox(
                              height: 56,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: const Color(0xFFE7E5E4),
                                        width: 1),
                                    boxShadow: [
                                      BoxShadow(
                                          color: Colors.black.withOpacity(0.05),
                                          blurRadius: 2,
                                          offset: const Offset(0, 1))
                                    ]),
                                child: Row(
                                    children: _tabs
                                        .map((tab) =>
                                            _buildTabButton(tab, context))
                                        .toList()),
                              ),
                            ),
                            SizedBox(height: verticalSpacing),
                            _buildTabContent(context),
                            const SizedBox(height: 16),
                          ]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCard(BuildContext context) {
    final statusColor = _getStatusColor(_cow!['status']);
    return DecoratedBox(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE7E5E4), width: 1),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 3,
                offset: const Offset(0, 1))
          ]),
      child: Column(
        children: [
          Container(
              height: 4,
              decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16)))),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                SizedBox(
                  width: 88,
                  height: 88,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: const Color(0xFFF5F5F4),
                        borderRadius: BorderRadius.circular(44),
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 8,
                              offset: const Offset(0, 2))
                        ]),
                    child: Center(
                        child: Text(
                            '#${_cow!['tag'].toString().substring(_cow!['tag'].length - 3)}',
                            style: TextStyle(
                                fontSize: _responsiveFontSize(22, context),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFD6D3D1)))),
                  ),
                ),
                const SizedBox(height: 14),
                Text(_cow!['tag'],
                    style: TextStyle(
                        fontSize: _responsiveFontSize(22, context),
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF292524))),
                const SizedBox(height: 4),
                Text('${_cow!['breed']} • ${_cow!['age']}',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(14, context),
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF78716C))),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: const Color(0xFFBBF7D0), width: 1)),
                        child: Text(_cow!['status'],
                            style: TextStyle(
                                fontSize: _responsiveFontSize(12, context),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF166534)))),
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: const Color(0xFFF5F5F4),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: const Color(0xFFE7E5E4), width: 1)),
                        child: Text(_getBlockName(_cow!['block_id']),
                            style: TextStyle(
                                fontSize: _responsiveFontSize(12, context),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF57534E)))),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.only(top: 14),
                  decoration: const BoxDecoration(
                      border:
                          Border(top: BorderSide(color: Color(0xFFF5F5F4)))),
                  child: Row(
                    children: [
                      Expanded(
                          child: Column(children: [
                        Text('LACTATION',
                            style: TextStyle(
                                fontSize: _responsiveFontSize(11, context),
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                                letterSpacing: 0.5)),
                        const SizedBox(height: 4),
                        Text('${_cow!['lactation']}',
                            style: TextStyle(
                                fontSize: _responsiveFontSize(18, context),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF292524)))
                      ])),
                      Container(
                          width: 1, height: 36, color: const Color(0xFFF5F5F4)),
                      Expanded(
                          child: Column(children: [
                        Text('DAILY AVG',
                            style: TextStyle(
                                fontSize: _responsiveFontSize(11, context),
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                                letterSpacing: 0.5)),
                        const SizedBox(height: 4),
                        Text(_cow!['milkAvg'],
                            style: TextStyle(
                                fontSize: _responsiveFontSize(18, context),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF292524)))
                      ])),
                      Container(
                          width: 1, height: 36, color: const Color(0xFFF5F5F4)),
                      Expanded(
                          child: Column(children: [
                        Text('HEALTH',
                            style: TextStyle(
                                fontSize: _responsiveFontSize(11, context),
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                                letterSpacing: 0.5)),
                        const SizedBox(height: 4),
                        Text(_cow!['healthScore'],
                            style: TextStyle(
                                fontSize: _responsiveFontSize(18, context),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF16A34A)))
                      ])),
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

  Widget _buildTabButton(_TabData tab, BuildContext context) {
    final isActive = _activeTab == tab.id;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _activeTab = tab.id),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 56,
            decoration: BoxDecoration(
                color: isActive ? const Color(0xFF1C1917) : Colors.transparent,
                borderRadius: BorderRadius.circular(8)),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(tab.icon,
                  size: 16,
                  color: isActive ? Colors.white : const Color(0xFF78716C)),
              const SizedBox(height: 4),
              Text(tab.label,
                  style: TextStyle(
                      fontSize: _responsiveFontSize(10, context),
                      fontWeight: FontWeight.w700,
                      color:
                          isActive ? Colors.white : const Color(0xFF78716C))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent(BuildContext context) {
    switch (_activeTab) {
      case 'overview':
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [_buildKeyDetails(context)]);
      case 'milk':
        return _buildMilkContent(context);
      case 'health':
        return _buildHealthContent(context);
      case 'feed':
        return _buildFeedContent(context);
      default:
        return Container(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Center(
                child: Text('Content for $_activeTab tab',
                    style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: _responsiveFontSize(14, context)))));
    }
  }

  // ================= MILK CONTENT =================
  Widget _buildMilkContent(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
              child: Text('Milk Production Records',
                  style: TextStyle(
                      fontSize: _responsiveFontSize(15, context),
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary),
                  overflow: TextOverflow.ellipsis)),
          GestureDetector(
            onTap: _addMilkRecord,
            child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: const Color(0xFFDBEAFE), width: 1)),
                child: Text('+ Add Record',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(11, context),
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF3B82F6)))),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFDBEAFE), width: 1)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: const Color(0xFFDBEAFE),
                    borderRadius: BorderRadius.circular(8)),
                child: Icon(Icons.water_drop,
                    color: const Color(0xFF2563EB), size: 20)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Daily Average: ${_cow!['milkAvg']}',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(14, context),
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E293B))),
                  Text('Last Milked: ${_cow!['lastMilked']}',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(12, context),
                          color: const Color(0xFF64748B))),
                ])),
            Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6),
                    borderRadius: BorderRadius.circular(6)),
                child: Text(_cow!['milkAvg'],
                    style: TextStyle(
                        fontSize: _responsiveFontSize(12, context),
                        fontWeight: FontWeight.w700,
                        color: Colors.white))),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      Text('Recent Milk Production',
          style: TextStyle(
              fontSize: _responsiveFontSize(13, context),
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary)),
      const SizedBox(height: 8),
      if (_milkLoading)
        Container(
            padding: const EdgeInsets.all(20),
            child: const Center(
                child: CircularProgressIndicator(color: Color(0xFF3B82F6)))),
      if (!_milkLoading && _milkRecords.isEmpty)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE7E5E4), width: 1)),
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Icon(_milkError ? Icons.wifi_off : Icons.water_drop_outlined,
                    size: 40, color: Colors.grey[400]),
                const SizedBox(height: 8),
                Text(_milkError ? 'Failed to load milk records' : 'No milk records found',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(14, context),
                        color: AppColors.textSecondary)),
                if (_milkError) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () { setState(() { _milkLoading = true; _milkError = false; }); _fetchMilkRecords(); },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Retry'),
                  ),
                ],
              ])),
        ),
      if (!_milkLoading && _milkRecords.isNotEmpty)
        ..._milkRecords.map((record) => _buildMilkRecordCard(record, context)),
    ]);
  }

  void _addMilkRecord() {
    context.push('/log-milk');
  }

  Widget _buildMilkRecordCard(
      Map<String, dynamic> record, BuildContext context) {
    final morningMilk =
        _parseToDouble(record['morning_milk']?.toString() ?? '0');
    final eveningMilk =
        _parseToDouble(record['evening_milk']?.toString() ?? '0');
    final totalMilk = morningMilk + eveningMilk;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E5E4), width: 1)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(18)),
              child: Center(
                  child: Icon(Icons.water_drop,
                      size: 18, color: const Color(0xFF0EA5E9)))),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Milk Production',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(14, context),
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary),
                    overflow: TextOverflow.ellipsis),
                Text(
                    record['entry_date'] != null
                        ? _formatDate(record['entry_date'].toString())
                        : 'No date',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(12, context),
                        color: AppColors.textSecondary)),
                if (totalMilk > 0)
                  Text(
                      'Morning: ${morningMilk.toStringAsFixed(1)}L • Evening: ${eveningMilk.toStringAsFixed(1)}L',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(11, context),
                          color: const Color(0xFF9CA3AF))),
              ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            constraints: BoxConstraints(minWidth: 56),
            decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFDBEAFE), width: 1)),
            child: Text(
                totalMilk > 0 ? '${totalMilk.toStringAsFixed(1)} L' : '0.0 L',
                style: TextStyle(
                    fontSize: _responsiveFontSize(10, context),
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2563EB)),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis),
          ),
        ]),
      ),
    );
  }

  // ================= FEED CONTENT =================
  Widget _buildFeedContent(BuildContext context) {
    if (_feedLoading) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(20), child: CircularProgressIndicator()));
    }
    if (_feedRecords.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(top: 20),
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Icon(_feedError ? Icons.wifi_off : Icons.restaurant,
              size: 48, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(_feedError ? 'Failed to load feed records' : 'No feed records found',
              style: TextStyle(
                  fontSize: _responsiveFontSize(16, context),
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E293B))),
          const SizedBox(height: 8),
          if (_feedError)
            TextButton.icon(
              onPressed: () { setState(() { _feedLoading = true; _feedError = false; }); _fetchFeedRecords(); },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry'),
            )
          else
            Text('Add feed consumption entries for this cow',
                style: TextStyle(
                    fontSize: _responsiveFontSize(14, context),
                    color: const Color(0xFF64748B))),
        ]),
      );
    }

    return Column(
      children: _feedRecords.map((record) {
        final items = record['items'] as List<dynamic>? ?? [];
        if (items.isEmpty) return const SizedBox.shrink();

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0))),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                DateFormat('dd/MM/yyyy')
                    .format(DateTime.parse(record['entry_date'])),
                style: TextStyle(
                    fontSize: _responsiveFontSize(14, context),
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1E293B)),
              ),
              const SizedBox(height: 12),
              ...items
                  .map((item) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(item['feed_name'] ?? 'Unknown',
                                  style: TextStyle(
                                      fontSize:
                                          _responsiveFontSize(13, context),
                                      fontWeight: FontWeight.w500)),
                            ),
                            Text(
                              '${(item['morning_quantity'] ?? 0).toStringAsFixed(1)} + ${(item['evening_quantity'] ?? 0).toStringAsFixed(1)} ${item['unit'] ?? 'kg'}',
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(13, context),
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF14532D)),
                            ),
                          ],
                        ),
                      ))
                  .toList(),
            ]),
          ),
        );
      }).toList(),
    );
  }

  // ================= KEY DETAILS & HEALTH =================
  Widget _buildKeyDetails(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E5E4), width: 1)),
      child: Column(
        children: [
          Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                  color: Color(0xFFFAFAF9),
                  border: Border(bottom: BorderSide(color: Color(0xFFF5F5F4)))),
              child: Row(children: [
                Text('Key Details',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(15, context),
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary))
              ])),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                // ── Basic Information ──────────────────────────────
                _buildDetailSection(context,
                    title: 'Basic Information',
                    details: [
                      _buildDetailRow(
                          context, 'Date of Join', _cow!['dateOfJoin'],
                          showDivider: false),
                      _buildDetailRow(context, 'Age', _cow!['age']),
                      if (_cow!['birthDate'] != 'N/A')
                        _buildDetailRow(
                            context, 'Date of Birth', _cow!['birthDate']),
                      _buildDetailRow(context, 'Breed', _cow!['breed']),
                      _buildDetailRow(
                          context, 'Block', _getBlockName(_cow!['block_id'])),
                      _buildDetailRow(
                          context, 'Serial Number', _cow!['serial']),
                      _buildDetailRow(context, 'Status', _cow!['status'],
                          isHighlighted: true),
                      // Dam (mother) — tappable if we resolved the tag
                      _buildDetailRow(
                          context,
                          'Dam (Mother)',
                          (_damTag != null && _damTag!.isNotEmpty)
                              ? _damTag!
                              : (_cow!['dam'] != 'N/A' ? _cow!['dam'] : 'N/A'),
                          onTap: (_damId != null && _damId!.isNotEmpty)
                              ? () {
                                  context.push('/cow/$_damId');
                                }
                              : null),
                    ]),
                const SizedBox(height: 16),

                // ── Milk Production ────────────────────────────────
                _buildDetailSection(context,
                    title: 'Milk Production',
                    details: [
                      _buildDetailRow(
                          context, 'Daily Average', _cow!['milkAvg'],
                          isHighlighted: true, showDivider: false),
                      _buildDetailRow(
                          context, 'Lactation Number', '${_cow!['lactation']}'),
                      _buildDetailRow(
                          context, 'Last Milked', _cow!['lastMilked']),
                    ]),
                const SizedBox(height: 16),

                // ── Reproduction ───────────────────────────────────
                _buildDetailSection(context, title: 'Reproduction', details: [
                  _buildDetailRow(
                      context, 'Pregnancy Status', _cow!['pregnancyStatus'],
                      showDivider: false),
                  if (_cow!['pregnancyStatus'] == 'Pregnant') ...[
                    _buildDetailRow(
                        context, 'Pregnancy Month', _cow!['pregnancyMonth']),
                    _buildDetailRow(
                        context, 'Expected Calving', _cow!['expectedCalving']),
                    if (_cow!['calvingCountdown'] != 'N/A')
                      _buildDetailRow(
                          context,
                          'Calving Countdown',
                          _cow!['calvingCountdown'],
                          isHighlighted: true),
                  ],
                  _buildDetailRow(
                      context, 'Last Calving', _cow!['lastCalving']),
                  _buildDetailRow(
                      context, 'Calving History', _cow!['calvingHistory']),
                  _buildDetailRow(context, 'Has Calf', _cow!['hasCalf'],
                      isHighlighted: _cow!['hasCalf'] == 'Yes'),
                ]),
                const SizedBox(height: 16),

                // ── Purchase Details ───────────────────────────────
                if (_hasAnyValue([
                  _cow!['purchaseDate'],
                  _cow!['purchaseArea'],
                  _cow!['sellerName'],
                  _cow!['sellerContact'],
                ])) ...[
                  _buildDetailSection(context,
                      title: 'Purchase Details',
                      details: [
                        if (_cow!['purchaseDate'] != 'N/A')
                          _buildDetailRow(
                              context, 'Purchase Date', _cow!['purchaseDate'],
                              showDivider: false),
                        if (_cow!['purchaseArea'] != 'N/A')
                          _buildDetailRow(
                              context, 'Purchase Area', _cow!['purchaseArea']),
                        if (_cow!['sellerName'] != 'N/A')
                          _buildDetailRow(
                              context, 'Seller Name', _cow!['sellerName']),
                        if (_cow!['sellerContact'] != 'N/A')
                          _buildDetailRow(context, 'Seller Contact',
                              _cow!['sellerContact']),
                      ]),
                  const SizedBox(height: 16),
                ],

                // ── Insurance ──────────────────────────────────────
                if (_hasAnyValue([
                  _cow!['insurancePurchase'],
                  _cow!['claimValue'],
                  _cow!['premiumValue'],
                ])) ...[
                  _buildDetailSection(context, title: 'Insurance', details: [
                    if (_cow!['insurancePurchase'] != 'N/A')
                      _buildDetailRow(
                          context, 'Purchase Date', _cow!['insurancePurchase'],
                          showDivider: false),
                    _buildDetailRow(context, 'Expiry', _cow!['insurance'],
                        isHighlighted: true),
                    if (_cow!['claimValue'] != 'N/A')
                      _buildDetailRow(
                          context, 'Claim Value', _cow!['claimValue']),
                    if (_cow!['premiumValue'] != 'N/A')
                      _buildDetailRow(
                          context, 'Premium Value', _cow!['premiumValue']),
                  ]),
                  const SizedBox(height: 16),
                ],

                // ── Vaccination ────────────────────────────────────
                _buildDetailSection(context,
                    title: 'Vaccination',
                    details: [
                      _buildDetailRow(
                          context,
                          'Last Vaccination',
                          _vaccinations.isNotEmpty
                              ? () {
                                  final last = _vaccinations.where((v) =>
                                    v['administered_date'] != null).toList();
                                  if (last.isEmpty) return 'N/A';
                                  last.sort((a, b) {
                                    final dA = DateTime.tryParse(a['administered_date'] ?? '') ?? DateTime(2000);
                                    final dB = DateTime.tryParse(b['administered_date'] ?? '') ?? DateTime(2000);
                                    return dB.compareTo(dA);
                                  });
                                  final d = DateTime.tryParse(last.first['administered_date'] ?? '');
                                  if (d == null) return 'N/A';
                                  return '${d.day}/${d.month}/${d.year}';
                                }()
                              : 'N/A',
                          showDivider: false),
                      _buildDetailRow(
                          context,
                          'Next Vaccination',
                          _vaccinations.isNotEmpty
                              ? () {
                                  final upcoming = _vaccinations.where((v) {
                                    final nd = DateTime.tryParse(v['next_due_date'] ?? '');
                                    return nd != null && nd.isAfter(DateTime.now());
                                  }).toList();
                                  if (upcoming.isEmpty) return 'N/A';
                                  upcoming.sort((a, b) {
                                    final dA = DateTime.tryParse(a['next_due_date'] ?? '') ?? DateTime(2100);
                                    final dB = DateTime.tryParse(b['next_due_date'] ?? '') ?? DateTime(2100);
                                    return dA.compareTo(dB);
                                  });
                                  final d = DateTime.tryParse(upcoming.first['next_due_date'] ?? '');
                                  if (d == null) return 'N/A';
                                  return '${d.day}/${d.month}/${d.year}';
                                }()
                              : 'N/A'),
                    ]),
                const SizedBox(height: 16),

                // ── Movement / Location History ────────────────────
                _buildDetailSection(context,
                    title: 'Location & Movement History',
                    details: [
                      if (_movementNotes.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12),
                          child: Row(children: [
                            Icon(Icons.info_outline,
                                size: 16,
                                color: AppColors.textSecondary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'No movement records yet. Movements will be logged here when the cow is moved between blocks.',
                                style: TextStyle(
                                    fontSize: _responsiveFontSize(12, context),
                                    color: AppColors.textSecondary),
                              ),
                            ),
                          ]),
                        )
                      else
                        ..._movementNotes.take(5).map((note) {
                          final ts = DateTime.tryParse(
                              note['timestamp']?.toString() ?? '');
                          final dateStr = ts != null
                              ? '${ts.day}/${ts.month}/${ts.year}'
                              : 'N/A';
                          final noteText =
                              note['note']?.toString() ?? 'Moved';
                          return _buildDetailRow(
                              context, dateStr, noteText,
                              showDivider:
                                  _movementNotes.indexOf(note) <
                                  _movementNotes.take(5).length - 1);
                        }).toList(),
                    ]),
                const SizedBox(height: 16),

                // ── Notes ──────────────────────────────────────────
                if (_cow!['notes'] != 'N/A' && _cow!['notes'].isNotEmpty)
                  _buildDetailSection(context, title: 'Notes', details: [
                    _buildNotesRow(context, _cow!['notes']),
                  ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _hasAnyValue(List<String> values) {
    return values.any((v) => v != 'N/A' && v.isNotEmpty);
  }

  Widget _buildNotesRow(BuildContext context, String notes) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          notes,
          style: TextStyle(
              fontSize: _responsiveFontSize(13, context),
              color: AppColors.textPrimary,
              height: 1.5),
        ),
      ),
    );
  }

  Widget _buildDetailSection(BuildContext context,
      {required String title, required List<Widget> details}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title,
          style: TextStyle(
              fontSize: _responsiveFontSize(13, context),
              fontWeight: FontWeight.w700,
              color: const Color(0xFF15803D),
              letterSpacing: 0.5)),
      const SizedBox(height: 8),
      Container(
          decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1)),
          child: Column(children: details)),
    ]);
  }

  Widget _buildDetailRow(BuildContext context, String label, String value,
      {bool isHighlighted = false, bool showDivider = true, VoidCallback? onTap}) {
    final valueWidget = Text(value,
        style: TextStyle(
            fontSize: _responsiveFontSize(13, context),
            fontWeight: FontWeight.w600,
            color: onTap != null
                ? const Color(0xFF2563EB)
                : isHighlighted
                    ? const Color(0xFF15803D)
                    : AppColors.textPrimary,
            decoration: onTap != null ? TextDecoration.underline : null),
        textAlign: TextAlign.right,
        overflow: TextOverflow.ellipsis);
    return Column(children: [
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(
                child: Text(label,
                    style: TextStyle(
                        fontSize: _responsiveFontSize(13, context),
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis)),
            Flexible(child: valueWidget),
          ]),
        ),
      ),
      if (showDivider)
        Container(
            height: 1,
            color: const Color(0xFFF1F5F9),
            margin: const EdgeInsets.symmetric(horizontal: 12)),
    ]);
  }

  Widget _buildHealthContent(BuildContext context) {
    if (_healthLoading) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(20), child: CircularProgressIndicator()));
    }
    if (_healthRecords.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Icon(_healthError ? Icons.wifi_off : Icons.medical_services_outlined,
              size: 48, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(_healthError ? 'Failed to load health records' : 'No health records found',
              style: TextStyle(
                  fontSize: _responsiveFontSize(16, context),
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E293B))),
          const SizedBox(height: 8),
          if (_healthError)
            TextButton.icon(
              onPressed: () { setState(() { _healthLoading = true; _healthError = false; }); _fetchHealthRecords(); },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry'),
            )
          else
            Text('Add a health record to track treatments',
                style: TextStyle(
                    fontSize: _responsiveFontSize(14, context),
                    color: const Color(0xFF64748B))),
        ]),
      );
    }
    return Column(
      children: _healthRecords
          .map((record) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0))),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(6)),
                            child: Text(record['treatment_type'] ?? 'Treatment',
                                style: TextStyle(
                                    fontSize: _responsiveFontSize(10, context),
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF2563EB))),
                          ),
                          const Spacer(),
                          Text(
                            record['treatment_date'] != null
                                ? DateFormat('dd/MM/yyyy').format(
                                    DateTime.parse(record['treatment_date']))
                                : 'N/A',
                            style: TextStyle(
                                fontSize: _responsiveFontSize(12, context),
                                color: const Color(0xFF64748B)),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        Text(record['medication_name'] ?? 'Medication',
                            style: TextStyle(
                                fontSize: _responsiveFontSize(16, context),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1E293B))),
                        const SizedBox(height: 4),
                        Text(record['diagnosis'] ?? 'Diagnosis',
                            style: TextStyle(
                                fontSize: _responsiveFontSize(14, context),
                                color: const Color(0xFF64748B))),
                        const SizedBox(height: 12),
                        Row(children: [
                          Icon(Icons.medical_services,
                              size: 14, color: const Color(0xFF9CA3AF)),
                          const SizedBox(width: 4),
                          Text(
                              '${record['dosage'] ?? 'N/A'} • ${record['administration_route'] ?? 'N/A'}',
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(12, context),
                                  color: const Color(0xFF9CA3AF))),
                        ]),
                      ]),
                ),
              ))
          .toList(),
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
}

class _TabData {
  final String id;
  final String label;
  final IconData icon;
  _TabData({required this.id, required this.label, required this.icon});
}
