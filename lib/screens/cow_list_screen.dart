// lib/screens/cow_list_screen.dart
import 'package:dfms/services/cow_api_service.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../widgets/cow_card.dart';
import '../models/cow_model.dart';

class CowListScreen extends StatefulWidget {
  const CowListScreen({Key? key}) : super(key: key);

  @override
  State<CowListScreen> createState() => _CowListScreenState();
}

class _CowListScreenState extends State<CowListScreen> {
  String _filter = 'All';
  String _search = '';
  final TextEditingController _searchController = TextEditingController();

  List<CowData> _cows = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCows();
  }

  Future<void> _loadCows() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        CowApiService.getCows(),
        CowApiService.getCalves(),
      ]);
      if (!mounted) return;
      setState(() {
        _cows = [...results[0], ...results[1]];
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Failed to load animals.';
      });
    }
  }

  List<CowData> get _filteredCows {
    if (_search.isEmpty && _filter == 'All') return _cows;
    return _cows.where((cow) {
      final matchesFilter =
          _filter == 'All' || cow.status.toLowerCase() == _filter.toLowerCase();
      final matchesSearch = _search.isEmpty ||
          cow.tagNumber.toLowerCase().contains(_search.toLowerCase()) ||
          (cow.serialNumber?.toLowerCase().contains(_search.toLowerCase()) ??
              false) ||
          cow.breed.toLowerCase().contains(_search.toLowerCase());
      return matchesFilter && matchesSearch;
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAddAnimalSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add New Animal',
              style: TextStyle(
                fontSize: _responsiveFontSize(18, context),
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Select the type of animal to add',
              style: TextStyle(
                fontSize: _responsiveFontSize(14, context),
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 20),
            _animalTypeOption(
              ctx: ctx,
              icon: Icons.agriculture,
              title: 'Add Cow',
              subtitle: 'Adult dairy cow with full details',
              onTap: () {
                Navigator.pop(ctx);
                context.push('/add-cow').then((result) {
                  if (result == true && mounted) _loadCows();
                });
              },
            ),
            const SizedBox(height: 12),
            _animalTypeOption(
              ctx: ctx,
              icon: Icons.pets,
              title: 'Add Calf',
              subtitle: 'Young calf born on the farm',
              onTap: () {
                Navigator.pop(ctx);
                context.push('/add-calf').then((result) {
                  if (result == true && mounted) _loadCows();
                });
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _animalTypeOption({
    required BuildContext ctx,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: const Color(0xFF166534), size: 22),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: _responsiveFontSize(15, context),
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1E293B))),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: _responsiveFontSize(13, context),
                          color: const Color(0xFF64748B))),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }

  void _scanQRCode() {
    setState(() {
      _search = 'UK-2023-001';
      _searchController.text = 'UK-2023-001';
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Scanned: UK-2023-001'),
        backgroundColor: Color(0xFF15803D),
      ),
    );
  }

  // Responsive font size – only scales UP on desktop, mobile stays exactly as original
  double _responsiveFontSize(double baseSize, BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    // On desktop (width > 800) slightly increase font size for better readability
    if (width > 800) return baseSize * 1.1;
    // On mobile, return the original size – no scaling down
    return baseSize;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 800;
    final horizontalPadding = isDesktop ? 32.0 : 16.0; // mobile: original 16

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddAnimalSheet,
        backgroundColor: const Color(0xFF166534),
        elevation: 4,
        child: const Icon(Icons.add, color: Colors.white, size: 24),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              children: [
                // Header
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.fromLTRB(
                      horizontalPadding, 20, horizontalPadding, 16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.agriculture,
                            color: Color(0xFF15803D),
                            size: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Livestock',
                              style: TextStyle(
                                fontSize: _responsiveFontSize(22, context),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Manage your farm animals efficiently',
                              style: TextStyle(
                                fontSize: _responsiveFontSize(14, context),
                                color: const Color(0xFF64748B),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _loadCows,
                        icon: Icon(
                          Icons.refresh,
                          size: 24,
                          color: const Color(0xFF166534),
                        ),
                      ),
                    ],
                  ),
                ),

                // Search and Filter
                Padding(
                  padding: EdgeInsets.all(horizontalPadding),
                  child: Column(
                    children: [
                      // Search Bar
                      Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFE2E8F0),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                decoration: InputDecoration(
                                  hintText:
                                      'Search by tag, serial, or breed...',
                                  hintStyle: TextStyle(
                                    fontSize: _responsiveFontSize(14, context),
                                    color: const Color(0xFF94A3B8),
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                  prefixIcon: Padding(
                                    padding: const EdgeInsets.only(
                                      left: 16,
                                      right: 12,
                                    ),
                                    child: Icon(
                                      Icons.search,
                                      size: 18,
                                      color: const Color(0xFF94A3B8),
                                    ),
                                  ),
                                  suffixIcon: _search.isNotEmpty
                                      ? IconButton(
                                          onPressed: () {
                                            setState(() {
                                              _search = '';
                                              _searchController.clear();
                                            });
                                          },
                                          icon: Icon(
                                            Icons.clear,
                                            size: 18,
                                            color: const Color(0xFF94A3B8),
                                          ),
                                        )
                                      : null,
                                ),
                                style: TextStyle(
                                  fontSize: _responsiveFontSize(14, context),
                                  color: const Color(0xFF1E293B),
                                  fontWeight: FontWeight.w500,
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    _search = value;
                                  });
                                },
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 24,
                              color: const Color(0xFFE2E8F0),
                              margin: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            SizedBox(
                              width: 56,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: _scanQRCode,
                                  borderRadius: const BorderRadius.only(
                                    topRight: Radius.circular(12),
                                    bottomRight: Radius.circular(12),
                                  ),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF166534)
                                          .withValues(alpha: 0.1),
                                      borderRadius: const BorderRadius.only(
                                        topRight: Radius.circular(12),
                                        bottomRight: Radius.circular(12),
                                      ),
                                    ),
                                    child: Center(
                                      child: Icon(
                                        Icons.qr_code_scanner,
                                        size: 18,
                                        color: const Color(0xFF166534),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Filter Chips
                      SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            ...[
                              'All',
                              'Lactating',
                              'Pregnant',
                              'Dry',
                              'Calf',
                              'Sick'
                            ].map<Widget>((filter) {
                              final isSelected = _filter == filter;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    filter,
                                    style: TextStyle(
                                      fontSize:
                                          _responsiveFontSize(12, context),
                                      fontWeight: FontWeight.w600,
                                      color: isSelected
                                          ? Colors.white
                                          : const Color(0xFF475569),
                                    ),
                                  ),
                                  selected: isSelected,
                                  selectedColor: const Color(0xFF166534),
                                  backgroundColor: Colors.white,
                                  side: BorderSide(
                                    color: isSelected
                                        ? const Color(0xFF166534)
                                        : const Color(0xFFE2E8F0),
                                    width: 1,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  onSelected: (selected) {
                                    setState(() {
                                      _filter = filter;
                                    });
                                  },
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Content
                Expanded(
                  child: _loading
                      ? _buildLoadingState(context)
                      : _error != null
                          ? _buildErrorState(context)
                          : _filteredCows.isEmpty
                              ? _buildEmptyState(context)
                              : ListView.builder(
                                  padding: EdgeInsets.only(
                                    left: horizontalPadding,
                                    right: horizontalPadding,
                                    bottom: 80,
                                  ),
                                  itemCount: _filteredCows.length,
                                  itemBuilder: (context, index) {
                                    final cow = _filteredCows[index];
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      child: CowCard(
                                        cow: cow,
                                        onTap: () {
                                          // 🔁 ONLY CHANGE: navigate to calf profile if status is 'Calf'
                                          if (cow.status.toLowerCase() ==
                                              'calf') {
                                            context.push('/calf/${cow.id}');
                                          } else {
                                            context.push('/cow/${cow.id}');
                                          }
                                        },
                                      ),
                                    );
                                  },
                                ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFF166534)),
          const SizedBox(height: 16),
          Text(
            'Loading cows...',
            style: TextStyle(
              fontSize: _responsiveFontSize(16, context),
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.error_outline,
            size: 48,
            color: Color(0xFFDC2626),
          ),
          const SizedBox(height: 16),
          Text(
            _error ?? 'Failed to load cows',
            style: TextStyle(
              fontSize: _responsiveFontSize(16, context),
              color: const Color(0xFF1E293B),
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadCows,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 12,
              ),
            ),
            child: Text(
              'Try Again',
              style: TextStyle(
                fontSize: _responsiveFontSize(14, context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 800;
    final horizontalPadding = isDesktop ? 32.0 : 16.0;

    return SingleChildScrollView(
      padding: EdgeInsets.all(horizontalPadding),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(
                Icons.search,
                size: 32,
                color: Color(0xFF94A3B8),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            _cows.isEmpty ? 'No cows added yet' : 'No cows found',
            style: TextStyle(
              fontSize: _responsiveFontSize(20, context),
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _cows.isEmpty
                ? 'Add your first cow to get started'
                : 'Try adjusting your search or filters',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: _responsiveFontSize(14, context),
              color: const Color(0xFF64748B),
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 32),
          if (_cows.isEmpty)
            ElevatedButton(
              onPressed: _showAddAnimalSheet,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    'Add First Animal',
                    style: TextStyle(
                      fontSize: _responsiveFontSize(14, context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                ElevatedButton(
                  onPressed: _scanQRCode,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF166534),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.qr_code_scanner, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        'Scan Cow QR',
                        style: TextStyle(
                          fontSize: _responsiveFontSize(14, context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_search.isNotEmpty || _filter != 'All')
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _search = '';
                        _filter = 'All';
                        _searchController.clear();
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF1F5F9),
                      foregroundColor: const Color(0xFF475569),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.refresh, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          'Clear Filters',
                          style: TextStyle(
                            fontSize: _responsiveFontSize(14, context),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
