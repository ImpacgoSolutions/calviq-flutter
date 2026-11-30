import 'package:calviq/services/auth/api_client.dart';
import 'package:calviq/services/farm_settings_service.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/utils/constants.dart';
import 'package:calviq/widgets/animal_picker_scanner.dart';
import 'package:calviq/widgets/animal_search_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';

class DailyEntryScreen extends StatefulWidget {
  const DailyEntryScreen({Key? key}) : super(key: key);

  @override
  State<DailyEntryScreen> createState() => _DailyEntryScreenState();
}

class _DailyEntryScreenState extends State<DailyEntryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ---------- Milk Production ---------
  String _selectedCow = '';
  DateTime _selectedDate = DateTime.now();
  double _morningMilk = 0;
  double _middayMilk  = 0;
  double _eveningMilk = 0;

  // Farm milking sessions — drives which session cards to show
  List<MilkingSession> _farmSessions = [];
  bool _sessionsLoaded = false;

  // Session display metadata (icon, color) keyed by session id
  static const _sessionMeta = {
    'morning': _SessionMeta('Morning', Icons.wb_sunny_outlined,   Color(0xFFF59E0B)),
    'midday':  _SessionMeta('Midday',  Icons.sunny,               Color(0xFFEA580C)),
    'evening': _SessionMeta('Evening', Icons.nights_stay_outlined, Color(0xFF8B5CF6)),
  };

  // Quality metrics (optional)
  final _sccCtrl     = TextEditingController();
  final _fatCtrl     = TextEditingController();
  final _proteinCtrl = TextEditingController();

  // ---------- Feed Consumption ----------
  String _selectedBlock = '';
  bool _sameFeedForAllCows = false;

  // All specific feed fields mapped to DB columns
  // NOTE: 'concentrate' removed — column does not exist in DB
  final Map<String, Map<String, double>> _feedValues = {
    'dry_grass': {'morning': 0, 'evening': 0},
    'green_grass': {'morning': 0, 'evening': 0},
    'rm': {'morning': 0, 'evening': 0},
    'maize': {'morning': 0, 'evening': 0},
    'protein': {'morning': 0, 'evening': 0},
    'oil_cakes': {'morning': 0, 'evening': 0},
    'mineral': {'morning': 0, 'evening': 0},
    'salts': {'morning': 0, 'evening': 0},
  };

  // Single-value feed fields (no morning/evening split)
  final Map<String, double> _singleFeedValues = {
    'calcium': 0,
    'magnesium': 0,
    'jaggery': 0,
    'mustard_oil': 0,
  };

  // Human-readable labels for each feed key
  static const Map<String, String> _feedLabels = {
    'dry_grass': 'Dry Grass',
    'green_grass': 'Green Grass',
    'rm': 'Rice/Roughage Mix (RM)',
    'maize': 'Maize',
    'protein': 'Protein',
    'oil_cakes': 'Oil Cakes',
    'mineral': 'Mineral',
    'salts': 'Salts',
  };

  static const Map<String, String> _singleFeedLabels = {
    'calcium': 'Calcium',
    'magnesium': 'Magnesium',
    'jaggery': 'Jaggery',
    'mustard_oil': 'Mustard Oil',
  };

  // ---------- Inventory Items (fetched from API) ----------
  List<Map<String, dynamic>> _inventoryItems = [];
  bool _isLoadingInventory = false;
  // Qty map: inventoryItemId → {morning, evening}
  final Map<String, Map<String, double>> _inventoryQty = {};

  bool _isSaving = false;
  bool _isLoadingCows = false;
  bool _isLoadingBlocks = false;

  List<Map<String, dynamic>> _cows = [];
  List<Map<String, dynamic>> _blocks = [];
  List<Map<String, dynamic>> _calves = [];
  bool _isLoadingCalves = false;

  // Responsive helpers
  double get _horizontalPadding {
    final width = MediaQuery.of(context).size.width;
    return width > 800 ? 32.0 : 16.0;
  }

  double _responsiveFontSize(double baseSize) {
    final width = MediaQuery.of(context).size.width;
    if (width > 800) return baseSize * 1.1;
    return baseSize;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {
          _selectedCow = '';
        });
      }
    });
    _fetchBlocks();
    _fetchInventoryItems();
    _loadFarmSessions();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _sccCtrl.dispose();
    _fatCtrl.dispose();
    _proteinCtrl.dispose();
    super.dispose();
  }

  // ================================
  // DATA FETCHING
  // ================================
  // Animals are picked from a server-side search sheet (30 at a time) instead
  // of downloading the whole herd into a dropdown. Picked / scanned animals
  // are kept in _cows / _calves for display and for the save (block_id).
  static Map<String, dynamic> _mapCowRow(Map<String, dynamic> cow) => {
        'id': cow['id']?.toString() ?? '',
        'tag_number': cow['tag_number']?.toString() ?? 'N/A',
        'serial_number': cow['serial_number']?.toString() ?? 'N/A',
        'breed': cow['breed']?.toString() ?? 'Unknown',
        'block_id': cow['block_id']?.toString() ?? '',
        'status': cow['status']?.toString() ?? 'Active',
      };

  static Map<String, dynamic> _mapCalfRow(Map<String, dynamic> calf) => {
        'id': calf['id']?.toString() ?? '',
        'tag_number': calf['tag_number']?.toString() ?? 'N/A',
        'serial_number': calf['serial_number']?.toString() ?? 'N/A',
        'breed': calf['breed']?.toString() ?? 'Calf',
        'block_id': calf['block_id']?.toString() ?? '',
        'status': calf['status']?.toString() ?? 'Active',
        'isCalf': true,
      };

  Future<void> _openAnimalPicker({required bool includeCalves}) async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => AnimalSearchSheet(
        includeCalves: includeCalves,
        selectedId: _selectedCow,
        mapCow: _mapCowRow,
        mapCalf: _mapCalfRow,
        displayName: _getAnimalDisplayName,
      ),
    );
    if (picked == null || !mounted) return;
    final id = picked['id']?.toString() ?? '';
    if (id.isEmpty) return;
    setState(() {
      if (picked['isCalf'] == true) {
        if (_calves.every((c) => c['id'] != id)) _calves.add(picked);
      } else {
        if (_cows.every((c) => c['id'] != id)) _cows.add(picked);
      }
      _selectedCow = id;
    });
  }

  Future<void> _fetchBlocks() async {
    setState(() => _isLoadingBlocks = true);
    try {
      final response = await ApiClient.get(ApiConstants.blocks);
      final List<dynamic> data = response is List ? response : [];
      setState(() {
        _blocks = data
            .map((b) => {
                  'id': b['id']?.toString() ?? '',
                  'block_name': b['block_name']?.toString() ?? 'Unknown',
                  'block_type': b['block_type']?.toString() ?? 'General',
                })
            .toList();
      });
    } catch (_) {
      _showSnackBar('dashboard_failed_to_load'.tr());
    } finally {
      setState(() => _isLoadingBlocks = false);
    }
  }

  Future<void> _fetchInventoryItems() async {
    setState(() => _isLoadingInventory = true);
    try {
      final response = await ApiClient.get(ApiConstants.inventory);
      final List<dynamic> data = response is List ? response : [];
      setState(() {
        _inventoryItems = data
            .map((item) => {
                  'id': item['id']?.toString() ?? '',
                  'name': item['name']?.toString() ?? 'Unknown',
                  'category': item['category']?.toString() ?? 'Feed',
                  'unit': item['unit']?.toString() ?? 'kg',
                  'current_stock': item['current_stock']?.toString() ?? '0',
                })
            .toList();
        for (final item in _inventoryItems) {
          final id = item['id'] as String;
          _inventoryQty.putIfAbsent(id, () => {'morning': 0, 'evening': 0});
        }
      });
    } catch (_) {
      _showSnackBar('dashboard_failed_to_load'.tr());
    } finally {
      setState(() => _isLoadingInventory = false);
    }
  }

  Future<void> _loadFarmSessions() async {
    final sessions = await FarmSettingsService.getMilkingSessions();
    if (mounted) {
      setState(() {
        _farmSessions = sessions;
        _sessionsLoaded = true;
      });
    }
  }

  // ================================
  // HELPERS
  // ================================

  /// Sum only the sessions this farm has configured.
  double get _configuredTotal {
    final ids = _farmSessions.map((s) => s.id).toSet();
    double total = 0;
    if (ids.contains('morning')) total += _morningMilk;
    if (ids.contains('midday'))  total += _middayMilk;
    if (ids.contains('evening')) total += _eveningMilk;
    return total;
  }

  /// Builds one input card per configured session — 2 cards for 2x, 3 for 3x.
  Widget _buildSessionCards() {
    final cards = <Widget>[];
    for (int i = 0; i < _farmSessions.length; i++) {
      final session = _farmSessions[i];
      final meta = _sessionMeta[session.id];
      if (meta == null) continue;
      double value;
      void Function(double) onChanged;
      switch (session.id) {
        case 'morning':
          value = _morningMilk;
          onChanged = (v) => setState(() => _morningMilk = v);
          break;
        case 'midday':
          value = _middayMilk;
          onChanged = (v) => setState(() => _middayMilk = v);
          break;
        case 'evening':
        default:
          value = _eveningMilk;
          onChanged = (v) => setState(() => _eveningMilk = v);
      }
      if (i > 0) cards.add(const SizedBox(width: 8));
      final sessionLabel = session.id == 'morning'
          ? 'entry_morning'.tr()
          : session.id == 'midday'
              ? 'entry_midday'.tr()
              : 'entry_evening'.tr();
      cards.add(Expanded(
        child: _buildInputCard(
          label: '$sessionLabel (L)',
          value: value,
          icon: meta.icon,
          color: meta.color,
          unit: 'L',
          onChanged: onChanged,
        ),
      ));
    }
    return Row(children: cards);
  }

  List<Map<String, dynamic>> get _feedAnimals => [..._cows, ..._calves];

  Future<void> _scanAnimalQR() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()),
    );
    if (result == null || !mounted) return;
    final id = result['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final isCalf = result['is_calf'] == true;
    final animalEntry = {
      'id': id,
      'tag_number': result['tag_number']?.toString() ?? 'N/A',
      'serial_number': 'N/A',
      'breed': result['breed']?.toString() ?? 'Unknown',
      'block_id': result['block_id']?.toString() ?? '',
      'status': result['status']?.toString() ?? 'Active',
      'isCalf': isCalf,
    };
    setState(() {
      if (isCalf) {
        if (_calves.every((c) => c['id'] != id)) _calves.add(animalEntry);
      } else {
        if (_cows.every((c) => c['id'] != id)) _cows.add(animalEntry);
      }
      _selectedCow = id;
    });
  }

  String _getAnimalDisplayName(Map<String, dynamic> animal) {
    String tag = animal['tag_number'] ?? 'N/A';
    String serial = animal['serial_number'] ?? 'N/A';
    String breed = animal['breed'] ?? 'Unknown';
    bool isCalf = animal['isCalf'] == true;
    return '$tag ($serial) - $breed${isCalf ? ' (Calf)' : ''}';
  }

  String _getBlockDisplayName(Map<String, dynamic> block) {
    String name = block['block_name'] ?? 'Unknown';
    String type = block['block_type'] ?? 'General';
    return '$name ($type)';
  }

  // ================================
  // BUILD
  // ================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              children: [
                _buildHeader(),
                _buildTabBar(),
                Expanded(child: _buildTabContent()),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _buildSaveButton(),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFF14532D),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      padding:
          EdgeInsets.fromLTRB(_horizontalPadding, 20, _horizontalPadding, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'entry_title'.tr(),
            style: TextStyle(
                fontSize: _responsiveFontSize(24),
                fontWeight: FontWeight.w700,
                color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            'entry_subtitle'.tr(),
            style: TextStyle(
                fontSize: _responsiveFontSize(14),
                color: Colors.white.withOpacity(0.9),
                fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 16),
          _buildDateSelector(),
        ],
      ),
    );
  }

  Widget _buildDateSelector() {
    return GestureDetector(
      onTap: () => _selectDate(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _selectedDate.toLocal().toString().split(' ')[0],
                style: TextStyle(
                    fontSize: _responsiveFontSize(14),
                    color: Colors.white,
                    fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(Icons.arrow_drop_down,
                color: Colors.white.withOpacity(0.8), size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      color: context.surfaceColor,
      child: TabBar(
        controller: _tabController,
        labelColor: const Color(0xFF14532D),
        unselectedLabelColor: context.textSecondary,
        indicatorColor: const Color(0xFF14532D),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorWeight: 3,
        labelStyle: TextStyle(
            fontSize: _responsiveFontSize(14), fontWeight: FontWeight.w600),
        tabs: [
          Tab(icon: const Icon(Icons.water_drop, size: 20), text: 'entry_milk_production'.tr()),
          Tab(
              icon: const Icon(Icons.agriculture, size: 20),
              text: 'entry_feed_consumption'.tr()),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    return TabBarView(
      controller: _tabController,
      children: [
        _buildMilkProductionTab(),
        _buildFeedConsumptionTab(),
      ],
    );
  }

  // ------------------------- Milk Production Tab -------------------------
  Widget _buildMilkProductionTab() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(_horizontalPadding),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4))
              ],
            ),
            child: Padding(
              padding: EdgeInsets.all(_horizontalPadding),
              child: Column(
                children: [
                  _buildCowSelectionCard(),
                  const SizedBox(height: 20),
                  _buildMilkInputSection(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMilkInputSection() {
    return Container(
      decoration: BoxDecoration(
        color: context.bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor, width: 1),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                    color: context.infoBgColor,
                    borderRadius: BorderRadius.circular(14)),
                child: const Center(
                  child: Text('1',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E40AF))),
                ),
              ),
              const SizedBox(width: 8),
              Text('entry_milk_production'.tr(),
                  style: TextStyle(
                      fontSize: _responsiveFontSize(15),
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary)),
            ],
          ),
          const SizedBox(height: 12),
          // ── Milking sessions — driven by farm settings ─────────────
          if (!_sessionsLoaded)
            const Center(child: Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: CircularProgressIndicator(
                strokeWidth: 2, color: Color(0xFF14532D)),
            ))
          else
            _buildSessionCards(),
          const SizedBox(height: 8),
          // ── Daily total (only configured sessions) ───────────────────
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.borderColor, width: 1),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('entry_daily_total'.tr(),
                    style: TextStyle(
                        fontSize: _responsiveFontSize(13),
                        fontWeight: FontWeight.w600,
                        color: context.textSecondary)),
                Text('${_configuredTotal.toStringAsFixed(1)} L',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(16),
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E40AF))),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // ── Quality Metrics (optional) ────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.isDark
                  ? const Color(0xFF15803D).withValues(alpha: 0.12)
                  : context.successBgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: context.isDark
                      ? const Color(0xFF15803D).withValues(alpha: 0.26)
                      : context.successBorderColor,
                  width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 28, height: 28,
                    decoration: BoxDecoration(
                      color: context.isDark
                          ? const Color(0xFF15803D).withValues(alpha: 0.2)
                          : context.successBorderColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.science_outlined,
                        size: 16, color: Color(0xFF15803D)),
                  ),
                  const SizedBox(width: 8),
                  Text('entry_quality_metrics'.tr(),
                      style: TextStyle(
                          fontSize: _responsiveFontSize(13),
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF15803D))),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _buildQualityField(
                      ctrl: _sccCtrl,
                      label: 'entry_scc'.tr(),
                      hint: 'entry_scc_hint'.tr(),
                      isInt: true)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildQualityField(
                      ctrl: _fatCtrl,
                      label: 'entry_fat'.tr(),
                      hint: 'entry_fat_hint'.tr())),
                  const SizedBox(width: 8),
                  Expanded(child: _buildQualityField(
                      ctrl: _proteinCtrl,
                      label: 'entry_protein'.tr(),
                      hint: 'entry_protein_hint'.tr())),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Copy yesterday's feed ────────────────────────────────────────────────
  bool _copyingYesterday = false;

  Future<void> _copyYesterdayFeed() async {
    if (_selectedCow.isEmpty) {
      _showSnackBar('Select an animal first');
      return;
    }
    setState(() => _copyingYesterday = true);
    try {
      final data = await ApiClient.get('/feed/last?cowId=$_selectedCow');
      if (data == null) {
        _showSnackBar('No previous feed entry found');
        return;
      }
      final entry = data as Map<String, dynamic>;
      setState(() {
        void _set(String key, String session, double val) {
          _feedValues[key]?[session] = val;
        }
        double _d(dynamic v) => (v == null) ? 0.0 : double.tryParse(v.toString()) ?? 0.0;

        _set('dry_grass',  'morning', _d(entry['morning_dry_grass']));
        _set('dry_grass',  'evening', _d(entry['evening_dry_grass']));
        _set('green_grass','morning', _d(entry['morning_green_grass']));
        _set('green_grass','evening', _d(entry['evening_green_grass']));
        _set('rm',         'morning', _d(entry['morning_rm']));
        _set('rm',         'evening', _d(entry['evening_rm']));
        _set('maize',      'morning', _d(entry['morning_maize']));
        _set('maize',      'evening', _d(entry['evening_maize']));
        _set('protein',    'morning', _d(entry['morning_protein']));
        _set('protein',    'evening', _d(entry['evening_protein']));
        _set('oil_cakes',  'morning', _d(entry['morning_oil_cakes']));
        _set('oil_cakes',  'evening', _d(entry['evening_oil_cakes']));
        _set('mineral',    'morning', _d(entry['morning_mineral']));
        _set('mineral',    'evening', _d(entry['evening_mineral']));
        _set('salts',      'morning', _d(entry['morning_salts']));
        _set('salts',      'evening', _d(entry['evening_salts']));

        _singleFeedValues['calcium']    = _d(entry['calcium']);
        _singleFeedValues['magnesium']  = _d(entry['magnesium']);
        _singleFeedValues['jaggery']    = _d(entry['jaggery']);
        _singleFeedValues['mustard_oil']= _d(entry['mustard_oil']);

        // dynamic inventory items
        final dynamicItems = (entry['dynamic_feeds'] as List? ?? []);
        for (final item in dynamicItems) {
          final id = item['inventoryItemId']?.toString() ?? '';
          if (id.isEmpty) continue;
          _inventoryQty.putIfAbsent(id, () => {'morning': 0.0, 'evening': 0.0});
          _inventoryQty[id]!['morning'] = _d(item['morning']);
          _inventoryQty[id]!['evening'] = _d(item['evening']);
        }
      });
      _showSnackBar('Yesterday\'s feed copied — adjust if needed');
    } catch (_) {
      _showSnackBar('Could not load previous feed entry');
    } finally {
      if (mounted) setState(() => _copyingYesterday = false);
    }
  }

  Widget _buildCopyYesterdayButton() {
    final canCopy = _selectedCow.isNotEmpty;
    return GestureDetector(
      onTap: (canCopy && !_copyingYesterday) ? _copyYesterdayFeed : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: canCopy
              ? const Color(0xFFF59E0B).withValues(alpha: 0.1)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: canCopy
                  ? const Color(0xFFF59E0B).withValues(alpha: 0.4)
                  : context.borderColor),
        ),
        child: Row(children: [
          _copyingYesterday
              ? const SizedBox(
                  width: 16, height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Color(0xFFF59E0B)))
              : Icon(Icons.copy_all_rounded,
                  size: 16,
                  color: canCopy
                      ? const Color(0xFFF59E0B)
                      : context.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              canCopy
                  ? 'Copy yesterday\'s feed values'
                  : 'Select an animal to copy yesterday\'s feed',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: canCopy
                      ? const Color(0xFFB45309)
                      : context.textSecondary),
            ),
          ),
          if (canCopy)
            Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: const Color(0xFFF59E0B)),
        ]),
      ),
    );
  }

  // ------------------------- Feed Consumption Tab -------------------------
  Widget _buildFeedConsumptionTab() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(_horizontalPadding),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4))
              ],
            ),
            child: Padding(
              padding: EdgeInsets.all(_horizontalPadding),
              child: Column(
                children: [
                  if (_sameFeedForAllCows) ...[
                    _buildBlockSelectionCard(),
                    const SizedBox(height: 16),
                  ],
                  _buildSameFeedToggle(),
                  const SizedBox(height: 20),
                  _buildCowSelectionCard(),
                  const SizedBox(height: 12),
                  _buildCopyYesterdayButton(),
                  const SizedBox(height: 8),
                  _buildAllFeedSections(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSameFeedToggle() {
    return Container(
      decoration: BoxDecoration(
        color: context.isDark
            ? const Color(0xFF15803D).withValues(alpha: 0.12)
            : context.successBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: context.isDark
                ? const Color(0xFF15803D).withValues(alpha: 0.26)
                : context.successBorderColor,
            width: 1.5),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Checkbox(
            value: _sameFeedForAllCows,
            onChanged: (value) {
              setState(() {
                _sameFeedForAllCows = value ?? false;
                if (_sameFeedForAllCows) {
                  _selectedCow = '';
                  _selectedBlock = '';
                } else {
                  _selectedBlock = '';
                }
              });
            },
            activeColor: const Color(0xFF14532D),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _sameFeedForAllCows
                      ? 'entry_same_feed_all'.tr()
                      : 'entry_individual_cow'.tr(),
                  style: TextStyle(
                      fontSize: _responsiveFontSize(14),
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF14532D)),
                ),
                Text(
                  _sameFeedForAllCows
                      ? 'entry_apply_block'.tr()
                      : 'entry_select_individual'.tr(),
                  style: TextStyle(
                      fontSize: _responsiveFontSize(12),
                      color: context.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------
  // All Feed Sections
  // -------------------------
  Widget _buildAllFeedSections() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Static feed items (DB columns) ──────────────────────────────────
        _buildSectionHeader(
            'entry_feed_morning_evening'.tr(), Icons.grass, const Color(0xFF16A34A)),
        const SizedBox(height: 12),
        ..._feedValues.entries.map((entry) {
          final key = entry.key;
          final label = _feedLabels[key] ?? key;
          return _buildMorningEveningFeedRow(key, label);
        }).toList(),

        const SizedBox(height: 24),

        // ── Supplement columns ───────────────────────────────────────────────
        _buildSectionHeader(
            'entry_supplements'.tr(), Icons.science, const Color(0xFF7C3AED)),
        const SizedBox(height: 12),
        ..._singleFeedValues.entries.map((entry) {
          final key = entry.key;
          final label = _singleFeedLabels[key] ?? key;
          return _buildSingleFeedRow(key, label);
        }).toList(),

        // ── Inventory Items (dynamic, from API) ─────────────────────────────
        if (_isLoadingInventory)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_inventoryItems.isNotEmpty) ...[
          const SizedBox(height: 24),
          _buildSectionHeader(
              'entry_inventory_items'.tr(), Icons.inventory_2, const Color(0xFF16A34A)),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'entry_inventory_subtitle'.tr(),
              style: TextStyle(
                  fontSize: _responsiveFontSize(12), color: context.textSecondary),
            ),
          ),
          ..._inventoryItems
              .map((item) => _buildInventoryFeedRow(item))
              .toList(),
        ],

        const SizedBox(height: 16),
        _buildFeedSummary(),
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: _responsiveFontSize(15),
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary)),
        ),
      ],
    );
  }

  Widget _buildMorningEveningFeedRow(String key, String label) {
    final morning = _feedValues[key]?['morning'] ?? 0;
    final evening = _feedValues[key]?['evening'] ?? 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: _responsiveFontSize(13),
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _buildInputCard(
                  label: 'entry_morning'.tr(),
                  value: morning,
                  icon: Icons.wb_twilight,
                  unit: 'kg',
                  color: const Color(0xFF3B82F6),
                  onChanged: (v) {
                    setState(() => _feedValues[key]!['morning'] = v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildInputCard(
                  label: 'entry_evening'.tr(),
                  value: evening,
                  icon: Icons.nightlight,
                  unit: 'kg',
                  color: const Color(0xFF8B5CF6),
                  onChanged: (v) {
                    setState(() => _feedValues[key]!['evening'] = v);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSingleFeedRow(String key, String label) {
    final value = _singleFeedValues[key] ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: _responsiveFontSize(13),
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary)),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: _buildInputCard(
              label: label,
              value: value,
              icon: Icons.science_outlined,
              unit: 'kg',
              color: const Color(0xFF7C3AED),
              onChanged: (v) {
                setState(() => _singleFeedValues[key] = v);
              },
            ),
          ),
        ],
      ),
    );
  }

  // Inventory item row — same blue/purple morning/evening colour pattern as
  // static feed rows. Stock badge uses same green as the app theme.
  Widget _buildInventoryFeedRow(Map<String, dynamic> item) {
    final id = item['id'] as String;
    final name = item['name'] as String;
    final unit = item['unit'] as String;
    final stock = item['current_stock'] as String;
    final morning = _inventoryQty[id]?['morning'] ?? 0;
    final evening = _inventoryQty[id]?['evening'] ?? 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name,
                    style: TextStyle(
                        fontSize: _responsiveFontSize(13),
                        fontWeight: FontWeight.w600,
                        color: context.textPrimary)),
              ),
              // Stock badge — same green palette as the app
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: context.successBorderColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Text(
                  'entry_stock'.tr(args: ['$stock $unit']),
                  style: TextStyle(
                      fontSize: _responsiveFontSize(10),
                      color: const Color(0xFF15803D),
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _buildInputCard(
                  label: 'entry_morning'.tr(),
                  value: morning,
                  icon: Icons.wb_twilight,
                  unit: unit,
                  color: const Color(
                      0xFF3B82F6), // same blue as other morning cards
                  onChanged: (v) =>
                      setState(() => _inventoryQty[id]!['morning'] = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildInputCard(
                  label: 'entry_evening'.tr(),
                  value: evening,
                  icon: Icons.nightlight,
                  unit: unit,
                  color: const Color(
                      0xFF8B5CF6), // same purple as other evening cards
                  onChanged: (v) =>
                      setState(() => _inventoryQty[id]!['evening'] = v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFeedSummary() {
    final staticTotal = _feedValues.values.fold<double>(
        0, (s, v) => s + (v['morning'] ?? 0) + (v['evening'] ?? 0));
    final suppTotal = _singleFeedValues.values.fold<double>(0, (s, v) => s + v);
    final invTotal = _inventoryQty.values.fold<double>(
        0, (s, v) => s + (v['morning'] ?? 0) + (v['evening'] ?? 0));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.isDark
            ? const Color(0xFF15803D).withValues(alpha: 0.12)
            : context.successBgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: context.isDark
                ? const Color(0xFF15803D).withValues(alpha: 0.26)
                : context.successBorderColor,
            width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('entry_feed_summary'.tr(),
              style: TextStyle(
                  fontSize: _responsiveFontSize(13),
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF14532D))),
          const SizedBox(height: 8),

          // Static feed rows
          ..._feedValues.entries.map((entry) {
            final key = entry.key;
            final label = _feedLabels[key] ?? key;
            final total =
                (entry.value['morning'] ?? 0) + (entry.value['evening'] ?? 0);
            if (total == 0) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontSize: _responsiveFontSize(12),
                          color: context.textSecondary)),
                  Text('${total.toStringAsFixed(2)} kg',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(13),
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF14532D))),
                ],
              ),
            );
          }).toList(),

          // Supplement rows
          ..._singleFeedValues.entries.map((entry) {
            final key = entry.key;
            final label = _singleFeedLabels[key] ?? key;
            if (entry.value == 0) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontSize: _responsiveFontSize(12),
                          color: context.textSecondary)),
                  Text('${entry.value.toStringAsFixed(2)} kg',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(13),
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF7C3AED))),
                ],
              ),
            );
          }).toList(),

          // Inventory item rows — same green as static feed values
          ..._inventoryItems.map((item) {
            final id = item['id'] as String;
            final unit = item['unit'] as String;
            final total = (_inventoryQty[id]?['morning'] ?? 0) +
                (_inventoryQty[id]?['evening'] ?? 0);
            if (total == 0) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(item['name'] as String,
                      style: TextStyle(
                          fontSize: _responsiveFontSize(12),
                          color: context.textSecondary)),
                  Text('${total.toStringAsFixed(2)} $unit',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(13),
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF14532D))),
                ],
              ),
            );
          }).toList(),

          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('herd_total'.tr(),
                  style: TextStyle(
                      fontSize: _responsiveFontSize(13),
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary)),
              Text(
                  '${(staticTotal + suppTotal + invTotal).toStringAsFixed(2)} kg',
                  style: TextStyle(
                      fontSize: _responsiveFontSize(14),
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF14532D))),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------- Shared UI Components -------------------------
  Widget _buildCowSelectionCard() {
    final bool isMilkTab = _tabController.index == 0;
    final bool individualMode = !_sameFeedForAllCows || isMilkTab;
    final List<Map<String, dynamic>> animalList =
        isMilkTab ? _cows : _feedAnimals;
    final bool isLoading =
        isMilkTab ? _isLoadingCows : (_isLoadingCows || _isLoadingCalves);

    return Container(
      decoration: BoxDecoration(
        color: context.isDark
            ? const Color(0xFF15803D).withValues(alpha: 0.12)
            : context.successBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: context.isDark
                ? const Color(0xFF15803D).withValues(alpha: 0.26)
                : context.successBorderColor,
            width: 1.5),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                    color: const Color(0xFF15803D),
                    borderRadius: BorderRadius.circular(16)),
                child: const Center(
                    child:
                        Icon(Icons.agriculture, color: Colors.white, size: 16)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('entry_select_animal'.tr(),
                        style: TextStyle(
                            fontSize: _responsiveFontSize(10),
                            fontWeight: FontWeight.w700,
                            color: context.textSecondary,
                            letterSpacing: 0.5)),
                    const SizedBox(height: 2),
                    Text(
                      isMilkTab
                          ? 'entry_select_animal_subtitle'.tr()
                          : _sameFeedForAllCows
                              ? 'entry_apply_block'.tr()
                              : 'entry_select_individual'.tr(),
                      style: TextStyle(
                          fontSize: _responsiveFontSize(12),
                          color: context.textSecondary),
                    ),
                  ],
                ),
              ),
              if (isLoading)
                const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          if (individualMode) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.borderColor, width: 1),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Builder(builder: (context) {
                        final selected = animalList.firstWhere(
                            (a) => a['id'] == _selectedCow,
                            orElse: () => const <String, dynamic>{});
                        return InkWell(
                          onTap: () => _openAnimalPicker(includeCalves: !isMilkTab),
                          child: SizedBox(
                            height: 48,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    selected.isEmpty
                                        ? 'entry_select_animal_placeholder'.tr()
                                        : _getAnimalDisplayName(selected),
                                    overflow: TextOverflow.ellipsis,
                                    style: selected.isEmpty
                                        ? TextStyle(
                                            fontSize: _responsiveFontSize(14),
                                            color: context.textSecondary)
                                        : TextStyle(
                                            fontSize: _responsiveFontSize(14),
                                            fontWeight: FontWeight.w500,
                                            color: context.textPrimary),
                                  ),
                                ),
                                Icon(Icons.arrow_drop_down,
                                    color: context.textSecondary, size: 20),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  Container(
                      width: 1,
                      height: 24,
                      color: context.borderColor,
                      margin: const EdgeInsets.symmetric(vertical: 8)),
                  SizedBox(
                    width: 40,
                    child: IconButton(
                      onPressed: _scanAnimalQR,
                      icon: Icon(Icons.qr_code_scanner,
                          color: context.textSecondary, size: 20),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_tabController.index == 1 &&
              _sameFeedForAllCows &&
              _selectedBlock.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('entry_please_select_block'.tr(),
                  style: TextStyle(
                      fontSize: _responsiveFontSize(12),
                      color: Colors.orange[700],
                      fontStyle: FontStyle.italic)),
            ),
        ],
      ),
    );
  }

  Widget _buildBlockSelectionCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.isDark
            ? const Color(0xFF0EA5E9).withValues(alpha: 0.12)
            : context.skyBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: context.isDark
                ? const Color(0xFF0EA5E9).withValues(alpha: 0.26)
                : context.skyBgColor,
            width: 1.5),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                    color: const Color(0xFF0EA5E9),
                    borderRadius: BorderRadius.circular(16)),
                child: const Center(
                    child:
                        Icon(Icons.location_on, color: Colors.white, size: 16)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('entry_select_block'.tr(),
                        style: TextStyle(
                            fontSize: _responsiveFontSize(10),
                            fontWeight: FontWeight.w700,
                            color: context.textSecondary,
                            letterSpacing: 0.5)),
                    const SizedBox(height: 2),
                    Text('entry_select_block_subtitle'.tr(),
                        style: TextStyle(
                            fontSize: _responsiveFontSize(12),
                            color: context.textSecondary)),
                  ],
                ),
              ),
              if (_isLoadingBlocks)
                const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.borderColor, width: 1),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedBlock.isEmpty ? null : _selectedBlock,
                  isExpanded: true,
                  hint: Text(
                    _isLoadingBlocks ? 'entry_loading'.tr() : 'entry_select_block_placeholder'.tr(),
                    style: TextStyle(
                        fontSize: _responsiveFontSize(14),
                        color: context.textSecondary,
                        overflow: TextOverflow.ellipsis),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: Text('entry_select_block_placeholder'.tr(),
                          style: TextStyle(
                              color: context.textSecondary, fontSize: 14)),
                    ),
                    ..._blocks.map<DropdownMenuItem<String>>((block) {
                      return DropdownMenuItem<String>(
                        value: block['id'] ?? '',
                        child: Text(_getBlockDisplayName(block),
                            style: TextStyle(
                                fontSize: _responsiveFontSize(14),
                                fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis),
                      );
                    }),
                  ],
                  onChanged: (value) =>
                      setState(() => _selectedBlock = value ?? ''),
                  icon: Icon(Icons.arrow_drop_down,
                      color: context.textSecondary, size: 20),
                  dropdownColor: context.cardColor,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          if (_selectedBlock.isNotEmpty && _sameFeedForAllCows)
            Builder(
              builder: (context) {
                final blockName = _blocks
                    .where((b) => b['id'] == _selectedBlock)
                    .map((b) => b['block_name']?.toString())
                    .firstWhere((name) => name != null && name.isNotEmpty,
                        orElse: () => 'this block');
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                      'entry_bulk_feed_note'.tr(args: [blockName ?? '']),
                      style: TextStyle(
                          fontSize: _responsiveFontSize(12),
                          color: Colors.green[700],
                          fontStyle: FontStyle.italic)),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildInputCard({
    required String label,
    required double value,
    required IconData icon,
    required String unit,
    Color color = const Color(0xFF6B7280),
    required ValueChanged<double> onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.borderColor, width: 1),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(10), topRight: Radius.circular(10)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 12, color: color),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(label,
                      style: TextStyle(
                          fontSize: _responsiveFontSize(11),
                          fontWeight: FontWeight.w600,
                          color: color),
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                // TextFormField(
                //   keyboardType:
                //       const TextInputType.numberWithOptions(decimal: true),
                //   initialValue: value == 0 ? '' : value.toString(),
                //   decoration: const InputDecoration(
                //     border: InputBorder.none,
                //     contentPadding: EdgeInsets.zero,
                //     hintText: '0.0',
                //     hintStyle:
                //         TextStyle(fontSize: 20, color: Color(0xFFD1D5DB)),
                //   ),
                //   style: TextStyle(
                //       fontSize: _responsiveFontSize(20),
                //       fontWeight: FontWeight.w700,
                //       color: const Color(0xFF111827),
                //       height: 1.2),
                //   textAlign: TextAlign.center,
                //   onChanged: (text) => onChanged(double.tryParse(text) ?? 0),
                // ),
//                 TextFormField(
//   key: ValueKey(value),
//   keyboardType:
//       const TextInputType.numberWithOptions(decimal: true),
//   initialValue: value == 0 ? '' : value.toString(),
//   decoration: const InputDecoration(
//     border: InputBorder.none,
//     contentPadding: EdgeInsets.zero,
//     hintText: '0.0',
//     hintStyle:
//         TextStyle(fontSize: 20, color: Color(0xFFD1D5DB)),
//   ),
//   style: TextStyle(
//       fontSize: _responsiveFontSize(20),
//       fontWeight: FontWeight.w700,
//       color: const Color(0xFF111827),
//       height: 1.2),
//   textAlign: TextAlign.center,
//   onChanged: (text) => onChanged(double.tryParse(text) ?? 0),
// ),
                TextFormField(
                  key: ValueKey(value),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d*'),
                    ),
                  ],
                  initialValue: value == 0 ? '' : value.toString(),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    hintText: '0.0',
                    hintStyle:
                        TextStyle(fontSize: 20, color: Color(0xFFD1D5DB)),
                  ),
                  style: TextStyle(
                    fontSize: _responsiveFontSize(20),
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                    height: 1.2,
                  ),
                  textAlign: TextAlign.center,
                  onChanged: (text) => onChanged(double.tryParse(text) ?? 0),
                ),
                Text(unit,
                    style: TextStyle(
                        fontSize: _responsiveFontSize(11),
                        color: context.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQualityField({
    required TextEditingController ctrl,
    required String label,
    required String hint,
    bool isInt = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: _responsiveFontSize(11),
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
        const SizedBox(height: 4),
        TextField(
          controller: ctrl,
          keyboardType: isInt
              ? TextInputType.number
              : const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
                isInt ? RegExp(r'^\d*') : RegExp(r'^\d*\.?\d*')),
          ],
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
                fontSize: 12, color: Color(0xFFD1D5DB)),
            filled: true,
            fillColor: context.inputFillColor,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: context.borderColor)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: context.borderColor)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                    color: Color(0xFF15803D), width: 1.5)),
          ),
          style: TextStyle(
              fontSize: _responsiveFontSize(13),
              fontWeight: FontWeight.w600,
              color: context.textPrimary),
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return Container(
      padding: EdgeInsets.all(_horizontalPadding),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, -2))
        ],
      ),
      child: ElevatedButton(
        onPressed: _isSaving ? null : _saveEntry,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF14532D),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
        child: _isSaving
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.save, size: 18),
                  const SizedBox(width: 8),
                  Text('entry_save'.tr(),
                      style: TextStyle(
                          fontSize: _responsiveFontSize(15),
                          fontWeight: FontWeight.w700)),
                ],
              ),
      ),
    );
  }

  // ================================
  // SAVE METHODS
  // ================================
  void _saveEntry() async {
    if (_tabController.index == 0) {
      if (_selectedCow.isEmpty) {
        _showSnackBar('entry_please_select_cow'.tr());
        return;
      }
      await _saveMilkProduction();
    } else {
      if (_sameFeedForAllCows && _selectedBlock.isEmpty) {
        _showSnackBar('entry_please_select_block'.tr());
        return;
      }
      if (!_sameFeedForAllCows && _selectedCow.isEmpty) {
        _showSnackBar('entry_please_select_either'.tr());
        return;
      }
      await _saveFeedConsumption();
    }
  }

  Future<void> _saveMilkProduction() async {
    setState(() => _isSaving = true);
    try {
      // Only send values for sessions this farm actually uses
      final configuredIds = _farmSessions.map((s) => s.id).toSet();
      final payload = <String, dynamic>{
        'cowId':       _selectedCow,
        'date':        _selectedDate.toLocal().toString().split(' ')[0],
        'morningMilk': configuredIds.contains('morning') ? _morningMilk : 0.0,
        'middayMilk':  configuredIds.contains('midday')  ? _middayMilk  : 0.0,
        'eveningMilk': configuredIds.contains('evening') ? _eveningMilk : 0.0,
      };
      // Optional quality metrics — only include if user entered a value
      final scc     = int.tryParse(_sccCtrl.text.trim());
      final fat     = double.tryParse(_fatCtrl.text.trim());
      final protein = double.tryParse(_proteinCtrl.text.trim());
      if (scc != null)     payload['scc']       = scc;
      if (fat != null)     payload['fatPct']     = fat;
      if (protein != null) payload['proteinPct'] = protein;

      final result = await ApiClient.post('/milk', payload);
      _clearForm(isMilk: true);
      if (result is Map && result['queued'] == true) {
        _showSnackBar('entry_saved_offline'.tr());
      } else {
        _showSuccessDialog('entry_milk_saved'.tr(), isMilk: true);
      }
    } catch (e) {
      _showSnackBar('entry_milk_failed'.tr());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _saveFeedConsumption() async {
    setState(() => _isSaving = true);
    try {
      String blockId;
      String? cowId;

      if (_sameFeedForAllCows) {
        blockId = _selectedBlock;
        cowId = null;
      } else {
        // Find block_id from cows or calves
        Map<String, dynamic> selectedAnimal = _cows
            .cast<Map<String, dynamic>>()
            .firstWhere((c) => c['id'] == _selectedCow, orElse: () => {});
        if (selectedAnimal.isEmpty) {
          selectedAnimal = _calves
              .cast<Map<String, dynamic>>()
              .firstWhere((c) => c['id'] == _selectedCow, orElse: () => {});
        }
        if (selectedAnimal.isEmpty || selectedAnimal['block_id'] == null) {
          _showSnackBar('entry_no_blocks_cached'.tr());
          setState(() => _isSaving = false);
          return;
        }
        blockId = selectedAnimal['block_id'];
        cowId = _selectedCow;
      }

      // Build dynamicFeeds from inventory items that have qty > 0
      // → backend deducts stock via feed_item_entries (existing logic unchanged)
      final List<Map<String, dynamic>> dynamicFeeds = [];
      for (final item in _inventoryItems) {
        final id = item['id'] as String;
        final morning = _inventoryQty[id]?['morning'] ?? 0;
        final evening = _inventoryQty[id]?['evening'] ?? 0;
        if (morning > 0 || evening > 0) {
          dynamicFeeds.add({
            'inventoryItemId': id,
            'morning': morning,
            'evening': evening,
          });
        }
      }

      // Build payload — all DB columns, no morning_concentrate (column doesn't exist)
      final payload = <String, dynamic>{
        'date': _selectedDate.toLocal().toString().split(' ')[0],
        'sameFeedForAll': _sameFeedForAllCows,
        'blockId': blockId,
        if (cowId != null) 'cowId': cowId,
        'dynamicFeeds': dynamicFeeds,

        // Static DB columns
        'morning_dry_grass': _feedValues['dry_grass']?['morning'] ?? 0.0,
        'evening_dry_grass': _feedValues['dry_grass']?['evening'] ?? 0.0,
        'morning_green_grass': _feedValues['green_grass']?['morning'] ?? 0.0,
        'evening_green_grass': _feedValues['green_grass']?['evening'] ?? 0.0,
        'morning_rm': _feedValues['rm']?['morning'] ?? 0.0,
        'evening_rm': _feedValues['rm']?['evening'] ?? 0.0,
        'morning_maize': _feedValues['maize']?['morning'] ?? 0.0,
        'evening_maize': _feedValues['maize']?['evening'] ?? 0.0,
        'morning_protein': _feedValues['protein']?['morning'] ?? 0.0,
        'evening_protein': _feedValues['protein']?['evening'] ?? 0.0,
        'morning_oil_cakes': _feedValues['oil_cakes']?['morning'] ?? 0.0,
        'evening_oil_cakes': _feedValues['oil_cakes']?['evening'] ?? 0.0,
        'morning_mineral': _feedValues['mineral']?['morning'] ?? 0.0,
        'evening_mineral': _feedValues['mineral']?['evening'] ?? 0.0,
        'morning_salts': _feedValues['salts']?['morning'] ?? 0.0,
        'evening_salts': _feedValues['salts']?['evening'] ?? 0.0,

        // Single-value supplement columns
        'calcium': _singleFeedValues['calcium'] ?? 0.0,
        'magnesium': _singleFeedValues['magnesium'] ?? 0.0,
        'jaggery': _singleFeedValues['jaggery'] ?? 0.0,
        'mustard_oil': _singleFeedValues['mustard_oil'] ?? 0.0,
      };

      final result = await ApiClient.post('/feed', payload);
      _clearForm(isMilk: false);
      if (result is Map && result['queued'] == true) {
        _showSnackBar('entry_saved_offline'.tr());
      } else {
        _showSuccessDialog('entry_feed_saved'.tr(), isMilk: false);
      }
    } catch (e) {
      _showSnackBar('entry_feed_failed'.tr());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ================================
  // HELPER METHODS
  // ================================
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
              primary: Color(0xFF14532D),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
            dialogBackgroundColor: Colors.white,
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
    }
  }

  void _showSuccessDialog(String message, {required bool isMilk}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.cardColor,
        surfaceTintColor: Colors.white,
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
              child:
                  const Icon(Icons.check, color: Color(0xFF15803D), size: 36),
            ),
            const SizedBox(height: 16),
            Text('entry_saved_title'.tr(),
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: _responsiveFontSize(13),
                    color: context.textSecondary)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('common_close'.tr(),
                style: const TextStyle(
                    color: Color(0xFF14532D), fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // No need to call _clearForm again because it already happened after save.
              // But we keep the button as it may still be useful if the user wants to start fresh again.
              // However, to avoid double-clearing, we simply navigate back.
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF14532D),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: Text('entry_add_another'.tr(),
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  // ================================
  // CLEAR FORM
  // ================================
  void _clearForm({required bool isMilk}) {
    setState(() {
      if (isMilk) {
        // ── Milk Production ──────────────────────────────────────────────
        _morningMilk = 0;
        _middayMilk  = 0;
        _eveningMilk = 0;
        _selectedCow = '';
        _sccCtrl.clear();
        _fatCtrl.clear();
        _proteinCtrl.clear();
      } else {
        // ── Feed Consumption ─────────────────────────────────────────────
        // Reset all static feed fields
        for (var key in _feedValues.keys) {
          _feedValues[key]!['morning'] = 0;
          _feedValues[key]!['evening'] = 0;
        }
        // Reset all supplement fields
        for (var key in _singleFeedValues.keys) {
          _singleFeedValues[key] = 0;
        }
        // Reset all inventory item quantities
        for (var key in _inventoryQty.keys) {
          _inventoryQty[key]!['morning'] = 0;
          _inventoryQty[key]!['evening'] = 0;
        }
        _selectedBlock = '';
        _selectedCow = '';
        _sameFeedForAllCows = false;
      }
    });
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontSize: 14)),
        backgroundColor: const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}

/// Immutable display metadata for a single milking session card.
class _SessionMeta {
  final String label;
  final IconData icon;
  final Color color;
  const _SessionMeta(this.label, this.icon, this.color);
}
