// import 'dart:ui';

// enum CowStatus { lactating, pregnant, dry, calf, sick }

// // models/cow_model.dart
// class CowData {
//   final String id;
//   final String tagNumber;
//   final String breed;
//   final String status;
//   final String blockId;
//   final int lactationCount;
//   final String? serialNumber;
//   final int? age;

//   // Calf‑specific fields (only used when isCalf == true)
//   final bool isCalf;
//   final DateTime? birthDate;
//   final String? gender;
//   final String? parentCowId;

//   CowData({
//     required this.id,
//     required this.tagNumber,
//     required this.breed,
//     required this.status,
//     required this.blockId,
//     required this.lactationCount,
//     this.serialNumber,
//     this.age,
//     this.isCalf = false,
//     this.birthDate,
//     this.gender,
//     this.parentCowId,
//   });

//   factory CowData.fromJson(Map<String, dynamic> json) {
//     // SAFE PARSING with null checks and type conversions
//     return CowData(
//       id: json['id']?.toString() ?? '',
//       tagNumber: json['tag_number']?.toString() ?? '',
//       breed: json['breed']?.toString() ?? 'Unknown',
//       status: json['status']?.toString() ?? 'Unknown',
//       blockId: json['block_id']?.toString() ?? '',
//       lactationCount: _parseToInt(json['lactation_count']),
//       serialNumber: json['serial_number']?.toString(),
//       age: _parseToIntNullable(json['age']),
//     );
//   }
//   factory CowData.fromCalfJson(Map<String, dynamic> json) {
//     return CowData(
//       id: json['id']?.toString() ?? '',
//       tagNumber: json['tag_number']?.toString() ?? '',
//       breed: json['breed']?.toString() ?? 'Unknown',
//       status: 'Calf', // force status for filtering
//       blockId: json['block_id']?.toString() ?? '',
//       lactationCount: 0, // calves have no lactation
//       serialNumber: json['serial_number']?.toString(),
//       age: null,
//       isCalf: true,
//       birthDate: json['birth_date'] != null
//           ? DateTime.tryParse(json['birth_date'])
//           : null,
//       gender: json['gender']?.toString(),
//       parentCowId: json['parent_cow_id']?.toString(),
//     );
//   }

//   // Helper method to safely parse to int
//   static int _parseToInt(dynamic value) {
//     if (value == null) return 0;
//     if (value is int) return value;
//     if (value is String) return int.tryParse(value) ?? 0;
//     if (value is double) return value.toInt();
//     if (value is num) return value.toInt();
//     return 0;
//   }

//   // Helper method to safely parse to int? (nullable)
//   static int? _parseToIntNullable(dynamic value) {
//     if (value == null) return null;
//     if (value is int) return value;
//     if (value is String) return int.tryParse(value);
//     if (value is double) return value.toInt();
//     if (value is num) return value.toInt();
//     return null;
//   }

//   // Helper method to get status color
//   Color get statusColor {
//     switch (status.toLowerCase()) {
//       case 'lactating':
//         return const Color(0xFF059669);
//       case 'pregnant':
//         return const Color(0xFF7C3AED);
//       case 'dry':
//         return const Color(0xFFF59E0B);
//       case 'calf':
//         return const Color(0xFF3B82F6);
//       case 'sick':
//         return const Color(0xFFDC2626);
//       default:
//         return const Color(0xFF6B7280);
//     }
//   }

//   // Helper method to get status emoji
//   String get statusEmoji {
//     switch (status.toLowerCase()) {
//       case 'lactating':
//         return '🥛';
//       case 'pregnant':
//         return '🤰';
//       case 'dry':
//         return '🌵';
//       case 'calf':
//         return '🐄';
//       case 'sick':
//         return '🤒';
//       default:
//         return '🐮';
//     }
//   }

//   // Helper method to get block name (you'll need to map block_id to block_name)
//   String get blockName {
//     return blockId.isNotEmpty
//         ? 'Block ${blockId.substring(0, 8)}...'
//         : 'Unknown Block';
//   }
// }

// // Extension for parsing lists safely
// extension SafeListParsing on List<dynamic>? {
//   List<T> safeMap<T>(T Function(Map<String, dynamic>) fromJson) {
//     if (this == null) return [];
//     try {
//       return this!.map((item) {
//         if (item is Map<String, dynamic>) {
//           return fromJson(item);
//         }
//         return fromJson({});
//       }).toList();
//     } catch (e) {
//       print('Error parsing list: $e');
//       return [];
//     }
//   }
// }

// lib/models/cow_model.dart
// DAIRYPRO HERD MANAGEMENT V2 — PRODUCTION MODEL (FIXED)
//
// FIXES from v2.0:
//   ✅ Added 'gender' field (used by calf_detail_screen, calf_profile_screen)
//   ✅ Added 'parentCowId' field (used by calf_detail_screen)
//   ✅ blockName now returns String (not String?) — fixes type assignment error
//   ✅ fromCalfJson maps gender and parentCowId
//   ✅ All existing screen dependencies satisfied

import 'dart:ui';

class CowData {
  // === EXISTING FIELDS (unchanged) ===
  final String id;
  final String tagNumber;
  final String breed;
  final String status;
  final String blockId;
  final int lactationCount;
  final String? serialNumber;
  final int? age;
  final bool hasCalf;
  final String? pregnancyMonth;
  final DateTime? deliveryDate;
  final DateTime? expectedDeliveryDate;
  final DateTime? insurancePurchaseDate;
  final DateTime? insuranceExpiryDate;
  final double? claimValue;
  final double? premiumValue;
  final String? notes;
  final String? purchaseDate;
  final String? purchaseArea;
  final String? sellerName;
  final String? sellerContact;

  // === FIELDS USED BY EXISTING SCREENS (were missing in v2.0) ===
  final String? gender;         // calf_detail_screen, calf_profile_screen
  final String? parentCowId;    // calf_detail_screen — parent_cow_id FK

  // === NEW: Lineage (Slide 4 - Digital Cow Profiles) ===
  final String? damTag;
  final String? sireTag;
  final String? maternalGrandsire;
  final String? eidTag;
  final String? nationalId;
  final DateTime? birthDate;
  final String? colorMarkings;
  final String? photoUrl;

  // === NEW: BCS & Weight (Slide 4 - Body Condition Scoring) ===
  final double? currentBcs;
  final DateTime? lastBcsDate;
  final double? currentWeightKg;
  final DateTime? lastWeighDate;

  // === NEW: Reproduction state (Slide 4 - Reproduction Management) ===
  final DateTime? lastHeatDate;
  final DateTime? lastServiceDate;
  final String? lastServiceBull;
  final int serviceCount;
  final bool pregnancyConfirmed;
  final DateTime? pregnancyCheckDate;

  // === NEW: Location (Slide 4 - Movement & Location Log) ===
  final String? currentPaddock;
  final String? currentShed;
  final double? lastLatitude;
  final double? lastLongitude;
  final DateTime? lastLocationUpdate;

  // === NEW: Herd group ===
  final String? herdGroup;

  // === NEW: Exit tracking ===
  final DateTime? exitDate;
  final String? exitReason;
  final String? exitBuyer;
  final double? exitPrice;

  // === COMPUTED (from cow_full_profile VIEW) ===
  final int? daysInMilk;
  final int? daysOpen;
  final int? daysToCalving;
  final int? ageMonths;
  final String? _blockName; // internal nullable, exposed as non-null via getter

  // blockName getter — returns String (never null) to satisfy existing screen code
  String get blockName => _blockName ?? 'No block assigned';

  CowData({
    required this.id,
    required this.tagNumber,
    required this.breed,
    required this.status,
    required this.blockId,
    required this.lactationCount,
    this.serialNumber, this.age, this.hasCalf = false,
    this.pregnancyMonth, this.deliveryDate, this.expectedDeliveryDate,
    this.insurancePurchaseDate, this.insuranceExpiryDate,
    this.claimValue, this.premiumValue, this.notes,
    this.purchaseDate, this.purchaseArea, this.sellerName, this.sellerContact,
    this.gender, this.parentCowId,
    this.damTag, this.sireTag, this.maternalGrandsire,
    this.eidTag, this.nationalId, this.birthDate, this.colorMarkings, this.photoUrl,
    this.currentBcs, this.lastBcsDate, this.currentWeightKg, this.lastWeighDate,
    this.lastHeatDate, this.lastServiceDate, this.lastServiceBull,
    this.serviceCount = 0, this.pregnancyConfirmed = false, this.pregnancyCheckDate,
    this.currentPaddock, this.currentShed,
    this.lastLatitude, this.lastLongitude, this.lastLocationUpdate,
    this.herdGroup, this.exitDate, this.exitReason, this.exitBuyer, this.exitPrice,
    this.daysInMilk, this.daysOpen, this.daysToCalving, this.ageMonths,
    String? blockName,
  }) : _blockName = blockName;

  factory CowData.fromJson(Map<String, dynamic> j) {
    return CowData(
      id: j['id']?.toString() ?? '',
      tagNumber: j['tag_number']?.toString() ?? '',
      breed: j['breed']?.toString() ?? 'Unknown',
      status: j['status']?.toString() ?? 'Unknown',
      blockId: j['block_id']?.toString() ?? '',
      lactationCount: _toInt(j['lactation_count']),
      serialNumber: j['serial_number']?.toString(),
      age: _toIntN(j['age']),
      hasCalf: j['has_calf'] == true,
      pregnancyMonth: j['pregnancy_month']?.toString(),
      deliveryDate: _d(j['delivery_date']),
      expectedDeliveryDate: _d(j['expected_delivery_date']),
      insurancePurchaseDate: _d(j['insurance_purchase_date']),
      insuranceExpiryDate: _d(j['insurance_expiry_date']),
      claimValue: _toDoubleN(j['claim_value']),
      premiumValue: _toDoubleN(j['premium_value']),
      notes: j['notes']?.toString(),
      purchaseDate: j['purchase_date']?.toString(),
      purchaseArea: j['purchase_area']?.toString(),
      sellerName: j['seller_name']?.toString(),
      sellerContact: j['seller_contact']?.toString(),
      // Fields used by existing screens
      gender: j['gender']?.toString(),
      parentCowId: j['parent_cow_id']?.toString(),
      // New v2 fields
      damTag: j['dam_tag']?.toString(),
      sireTag: j['sire_tag']?.toString(),
      maternalGrandsire: j['maternal_grandsire']?.toString(),
      eidTag: j['eid_tag']?.toString(),
      nationalId: j['national_id']?.toString(),
      birthDate: _d(j['birth_date']),
      colorMarkings: j['color_markings']?.toString(),
      photoUrl: j['photo_url']?.toString(),
      currentBcs: _toDoubleN(j['current_bcs']),
      lastBcsDate: _d(j['last_bcs_date']),
      currentWeightKg: _toDoubleN(j['current_weight_kg']),
      lastWeighDate: _d(j['last_weigh_date']),
      lastHeatDate: _d(j['last_heat_date']),
      lastServiceDate: _d(j['last_service_date']),
      lastServiceBull: j['last_service_bull']?.toString(),
      serviceCount: _toInt(j['service_count']),
      pregnancyConfirmed: j['pregnancy_confirmed'] == true,
      pregnancyCheckDate: _d(j['pregnancy_check_date']),
      currentPaddock: j['current_paddock']?.toString(),
      currentShed: j['current_shed']?.toString(),
      lastLatitude: _toDoubleN(j['last_latitude']),
      lastLongitude: _toDoubleN(j['last_longitude']),
      lastLocationUpdate: _d(j['last_location_update']),
      herdGroup: j['herd_group']?.toString(),
      exitDate: _d(j['exit_date']),
      exitReason: j['exit_reason']?.toString(),
      exitBuyer: j['exit_buyer']?.toString(),
      exitPrice: _toDoubleN(j['exit_price']),
      // Computed from VIEW
      daysInMilk: _toIntN(j['days_in_milk']),
      daysOpen: _toIntN(j['days_open']),
      daysToCalving: _toIntN(j['days_to_calving']),
      ageMonths: _toIntN(j['age_months']),
      blockName: j['block_name']?.toString(),
    );
  }

  factory CowData.fromCalfJson(Map<String, dynamic> j) {
    return CowData(
      id: j['id']?.toString() ?? '',
      tagNumber: j['tag_number']?.toString() ?? '',
      breed: j['breed']?.toString() ?? 'Unknown',
      status: 'Calf',
      blockId: j['block_id']?.toString() ?? '',
      lactationCount: 0,
      serialNumber: j['serial_number']?.toString(),
      notes: j['notes']?.toString(),
      gender: j['gender']?.toString(),
      parentCowId: j['parent_cow_id']?.toString(),
      birthDate: _d(j['birth_date']),
      sireTag: j['sire_tag']?.toString(),
      eidTag: j['eid_tag']?.toString(),
      nationalId: j['national_id']?.toString(),
      currentWeightKg: _toDoubleN(j['current_weight_kg']),
      lastWeighDate: _d(j['last_weigh_date']),
      currentPaddock: j['current_paddock']?.toString(),
      currentShed: j['current_shed']?.toString(),
      blockName: j['block_name']?.toString(),
    );
  }

  // === COMPUTED GETTERS ===
  int get parity => lactationCount;
  String get parityLabel {
    if (status == 'Calf') return 'Calf';
    if (parity == 0) return 'Heifer';
    return 'Lactation $parity';
  }

  bool get isLactating => status == 'Lactating';
  bool get isDry => status == 'Dry';
  bool get isPregnant => status == 'Pregnant';
  bool get isSick => status == 'Sick';
  bool get isOpen => status == 'Open';
  bool get isCalf => status == 'Calf';
  bool get bcsLow => (currentBcs ?? 3.0) < 2.5;
  bool get bcsHigh => (currentBcs ?? 3.0) > 4.0;
  bool get bcsOk => !bcsLow && !bcsHigh;

  Color get statusColor {
    switch (status) {
      case 'Lactating': return const Color(0xFF059669);
      case 'Pregnant': return const Color(0xFF7C3AED);
      case 'Dry': return const Color(0xFFF59E0B);
      case 'Calf': return const Color(0xFF3B82F6);
      case 'Sick': return const Color(0xFFDC2626);
      case 'Open': return const Color(0xFF6B7280);
      default: return const Color(0xFF6B7280);
    }
  }

  String get statusEmoji {
    switch (status) {
      case 'Lactating': return '🥛';
      case 'Pregnant': return '🤰';
      case 'Dry': return '🌵';
      case 'Calf': return '🐄';
      case 'Sick': return '🤒';
      case 'Open': return '🟢';
      default: return '🐮';
    }
  }

  // Helper parsers
  static int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  static int? _toIntN(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) {
      final m = RegExp(r'\d+').firstMatch(v);
      return m != null ? int.tryParse(m.group(0)!) : null;
    }
    return null;
  }

  static double? _toDoubleN(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  static DateTime? _d(dynamic v) {
    if (v == null) return null;
    if (v is DateTime) return v;
    if (v is String && v.isNotEmpty) {
      try { return DateTime.parse(v); } catch (_) {}
    }
    return null;
  }
}

// === HERD EVENT MODEL ===
class HerdEvent {
  final String id;
  final String? cowId;
  final String? calfId;
  final String eventType;
  final DateTime eventDate;
  final Map<String, dynamic> payload;
  final String? recordedByName;
  final String? notes;

  HerdEvent({
    required this.id,
    this.cowId,
    this.calfId,
    required this.eventType,
    required this.eventDate,
    this.payload = const {},
    this.recordedByName,
    this.notes,
  });

  factory HerdEvent.fromJson(Map<String, dynamic> j) => HerdEvent(
    id: j['id']?.toString() ?? '',
    cowId: j['cow_id']?.toString(),
    calfId: j['calf_id']?.toString(),
    eventType: j['event_type']?.toString() ?? '',
    eventDate: DateTime.tryParse(j['event_date']?.toString() ?? '') ?? DateTime.now(),
    payload: j['payload'] is Map ? Map<String, dynamic>.from(j['payload']) : {},
    recordedByName: j['recorded_by_name']?.toString(),
    notes: j['notes']?.toString(),
  );

  String get typeLabel {
    const labels = {
      'birth': 'Birth', 'calving': 'Calving', 'dry_off': 'Dry-off',
      'culling': 'Culling', 'sale': 'Sale', 'death': 'Death',
      'heat_detected': 'Heat Detected', 'ai_service': 'AI Service',
      'natural_service': 'Natural Service',
      'pregnancy_check_positive': 'Preg Check +ve',
      'pregnancy_check_negative': 'Preg Check -ve',
      'abortion': 'Abortion', 'bcs_scored': 'BCS Scored',
      'lameness_scored': 'Lameness Scored', 'weight_recorded': 'Weight Recorded',
      'movement': 'Movement', 'colostrum_given': 'Colostrum Given',
      'weaning': 'Weaning', 'group_change': 'Group Change',
      'status_change': 'Status Change',
    };
    return labels[eventType] ?? eventType;
  }
}

// === REPRODUCTION RECORD ===
class ReproductionRecord {
  final String id;
  final String cowId;
  final String recordType;
  final DateTime eventDate;
  final String? bullCode;
  final String? semenBatch;
  final String? technician;
  final int? serviceNumber;
  final String? pregResult;
  final int? pregDays;
  final int? calvingEase;
  final String? notes;

  ReproductionRecord({
    required this.id, required this.cowId, required this.recordType,
    required this.eventDate, this.bullCode, this.semenBatch, this.technician,
    this.serviceNumber, this.pregResult, this.pregDays, this.calvingEase,
    this.notes,
  });

  factory ReproductionRecord.fromJson(Map<String, dynamic> j) => ReproductionRecord(
    id: j['id']?.toString() ?? '',
    cowId: j['cow_id']?.toString() ?? '',
    recordType: j['record_type']?.toString() ?? '',
    eventDate: DateTime.tryParse(j['event_date']?.toString() ?? '') ?? DateTime.now(),
    bullCode: j['bull_code']?.toString(),
    semenBatch: j['semen_batch']?.toString(),
    technician: j['technician']?.toString(),
    serviceNumber: j['service_number'] is int ? j['service_number'] : null,
    pregResult: j['preg_result']?.toString(),
    pregDays: j['preg_days'] is int ? j['preg_days'] : null,
    calvingEase: j['calving_ease'] is int ? j['calving_ease'] : null,
    notes: j['notes']?.toString(),
  );
}

// === BCS RECORD ===
class BcsRecord {
  final String id;
  final String cowId;
  final DateTime scoreDate;
  final double bcsScore;
  final int? lamenessScore;
  final int? hygieneScore;
  final String? scorerName;
  final String? notes;

  BcsRecord({
    required this.id, required this.cowId, required this.scoreDate,
    required this.bcsScore, this.lamenessScore, this.hygieneScore,
    this.scorerName, this.notes,
  });

  factory BcsRecord.fromJson(Map<String, dynamic> j) => BcsRecord(
    id: j['id']?.toString() ?? '',
    cowId: j['cow_id']?.toString() ?? '',
    scoreDate: DateTime.tryParse(j['score_date']?.toString() ?? '') ?? DateTime.now(),
    bcsScore: (j['bcs_score'] is num
        ? j['bcs_score'].toDouble()
        : double.tryParse(j['bcs_score']?.toString() ?? '') ?? 3.0),
    lamenessScore: j['lameness_score'] is int ? j['lameness_score'] : null,
    hygieneScore: j['hygiene_score'] is int ? j['hygiene_score'] : null,
    scorerName: j['scorer_name']?.toString(),
    notes: j['notes']?.toString(),
  );
}

// === HERD GROUP ENUM ===
enum HerdGroup { milking, dry, pregnant, heifers, calves, sick, open }

extension HerdGroupX on HerdGroup {
  String get label {
    const l = {
      HerdGroup.milking: 'Milking', HerdGroup.dry: 'Dry',
      HerdGroup.pregnant: 'Pregnant', HerdGroup.heifers: 'Heifers',
      HerdGroup.calves: 'Calves', HerdGroup.sick: 'Sick',
      HerdGroup.open: 'Open',
    };
    return l[this]!;
  }

  String get apiKey {
    const k = {
      HerdGroup.milking: 'milking', HerdGroup.dry: 'dry',
      HerdGroup.pregnant: 'pregnant', HerdGroup.heifers: 'heifers',
      HerdGroup.calves: 'calves', HerdGroup.sick: 'sick',
      HerdGroup.open: 'open',
    };
    return k[this]!;
  }
}