// lib/screens/cow_list_screen.dart
import 'dart:async';
import 'package:calviq/services/paginated_list_controller.dart';
import 'package:calviq/widgets/animal_picker_scanner.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../widgets/cow_card.dart';
import '../models/cow_model.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../widgets/empty_state.dart';

class CowListScreen extends StatefulWidget {
  const CowListScreen({Key? key}) : super(key: key);

  @override
  State<CowListScreen> createState() => _CowListScreenState();
}

class _CowListScreenState extends State<CowListScreen> {
  String _filter = 'All';
  String _search = '';
  final TextEditingController _searchController = TextEditingController();

  // Server-side pagination. The list shows cows first, then calves (the
  // same order as before), each loaded 50 at a time as the user scrolls.
  // Status chip and search are applied by the server before paging.
  PaginatedListController? _cowsList;
  PaginatedListController? _calvesList;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadCows();
  }

  /// Calves have no herd status, so they belong to "All" and "Calf" only.
  bool get _includeCalves => _filter == 'All' || _filter == 'Calf';

  /// (Re)loads page 1 with the current chip + search. Also used by
  /// pull-to-refresh, retry and after adding an animal.
  Future<void> _loadCows() async {
    if (!mounted) return;
    final search = _search.trim();
    final cowFilters = <String, String>{
      if (search.isNotEmpty) 'search': search,
      if (_filter != 'All') 'status': _filter,
    };
    _cowsList?.dispose();
    _calvesList?.dispose();
    _cowsList = PaginatedListController(endpoint: '/cows', filters: cowFilters)
      ..addListener(_onListChanged);
    _calvesList = _includeCalves
        ? (PaginatedListController(endpoint: '/calves', filters: {
            if (search.isNotEmpty) 'search': search,
          })
          ..addListener(_onListChanged))
        : null;
    setState(() {});
    await _cowsList!.refresh();
    // A short cow list may not fill the screen — start calves right away.
    if (mounted && !_cowsList!.hasNext && !_cowsList!.hasError) {
      await _calvesList?.refresh();
    }
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  bool get _loading =>
      _cowsList == null || (_cowsList!.isLoading && _cowsList!.items.isEmpty);

  String? get _error => _filteredCows.isEmpty &&
          ((_cowsList?.hasError ?? false) || (_calvesList?.hasError ?? false))
      ? 'cow_list_failed'.tr()
      : null;

  bool get _hasMore =>
      (_cowsList?.hasNext ?? false) ||
      (_calvesList != null && (!_calvesList!.hasStarted || _calvesList!.hasNext));

  bool get _pageError =>
      (_cowsList?.hasError ?? false) || (_calvesList?.hasError ?? false);

  /// Loads the next page: remaining cows first, then calves.
  void _loadMore() {
    final cows = _cowsList, calves = _calvesList;
    if (cows == null) return;
    if (cows.hasNext || cows.isLoading || cows.isLoadingMore) {
      cows.loadMore();
    } else if (calves != null) {
      calves.hasStarted ? calves.loadMore() : calves.refresh();
    }
  }

  void _retryPage() {
    if (_cowsList?.hasError ?? false) {
      _cowsList!.retry();
    } else {
      _calvesList?.retry();
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 400) _loadMore();
    return false;
  }

  void _onSearchChanged(String value) {
    setState(() => _search = value);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), _loadCows);
  }

  List<CowData> get _filteredCows => [
        ...?_cowsList?.items.map(CowData.fromJson),
        if (!(_cowsList?.hasNext ?? true)) ...?_calvesList?.items.map(CowData.fromCalfJson),
      ];

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _cowsList?.dispose();
    _calvesList?.dispose();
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
              'dashboard_add_new_animal'.tr(),
              style: TextStyle(
                fontSize: _responsiveFontSize(18, context),
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'dashboard_select_type'.tr(),
              style: TextStyle(
                fontSize: _responsiveFontSize(14, context),
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            _animalTypeOption(
              ctx: ctx,
              icon: Icons.agriculture,
              title: 'dashboard_add_cow'.tr(),
              subtitle: 'dashboard_add_cow_desc'.tr(),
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
              title: 'dashboard_add_calf'.tr(),
              subtitle: 'dashboard_add_calf_desc'.tr(),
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
          color: context.bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: context.successBgColor,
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
                          color: context.textPrimary)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: _responsiveFontSize(13, context),
                          color: context.textSecondary)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: context.textSecondary),
          ],
        ),
      ),
    );
  }

  Future<void> _scanQRCode() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()),
    );
    if (result == null || !mounted) return;
    final tag = result['tag_number']?.toString() ?? '';
    if (tag.isEmpty) return;
    setState(() {
      _search = tag;
      _searchController.text = tag;
    });
    _searchDebounce?.cancel();
    _loadCows();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Scanned: $tag'),
        backgroundColor: const Color(0xFF15803D),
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
      backgroundColor: context.bgColor,
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddAnimalSheet,
        backgroundColor: const Color(0xFF166634),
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
                    color: context.cardColor,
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
                          color: context.successBgColor,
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
                              'cow_list_title'.tr(),
                              style: TextStyle(
                                fontSize: _responsiveFontSize(22, context),
                                fontWeight: FontWeight.w700,
                                color: context.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'cow_list_subtitle'.tr(),
                              style: TextStyle(
                                fontSize: _responsiveFontSize(14, context),
                                color: context.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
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
                          color: context.cardColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: context.borderColor,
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
                                  hintText: 'cow_list_search'.tr(),
                                  hintStyle: TextStyle(
                                    fontSize: _responsiveFontSize(14, context),
                                    color: context.textSecondary,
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
                                      color: context.textSecondary,
                                    ),
                                  ),
                                  suffixIcon: _search.isNotEmpty
                                      ? IconButton(
                                          onPressed: () {
                                            setState(() {
                                              _search = '';
                                              _searchController.clear();
                                            });
                                            _searchDebounce?.cancel();
                                            _loadCows();
                                          },
                                          icon: Icon(
                                            Icons.clear,
                                            size: 18,
                                            color: context.textSecondary,
                                          ),
                                        )
                                      : null,
                                ),
                                style: TextStyle(
                                  fontSize: _responsiveFontSize(14, context),
                                  color: context.textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                onChanged: _onSearchChanged,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 24,
                              color: context.borderColor,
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
                                      color: const Color(0xFF166634)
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
                              final filterLabel = {
                                'All': 'cow_list_filter_all'.tr(),
                                'Lactating': 'cow_list_filter_lactating'.tr(),
                                'Pregnant': 'cow_list_filter_pregnant'.tr(),
                                'Dry': 'cow_list_filter_dry'.tr(),
                                'Calf': 'cow_list_filter_calf'.tr(),
                                'Sick': 'cow_list_filter_sick'.tr(),
                              }[filter] ?? filter;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    filterLabel,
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
                                  backgroundColor: context.cardColor,
                                  side: BorderSide(
                                    color: isSelected
                                        ? const Color(0xFF166534)
                                        : context.borderColor,
                                    width: 1,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  onSelected: (selected) {
                                    if (_filter == filter) return;
                                    setState(() {
                                      _filter = filter;
                                    });
                                    _loadCows(); // server filter, back to page 1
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
                              : RefreshIndicator(
                                  onRefresh: _loadCows,
                                  color: const Color(0xFF166634),
                                  child: NotificationListener<ScrollNotification>(
                                  onNotification: _onScroll,
                                  child: Builder(builder: (context) {
                                    final animals = _filteredCows;
                                    return ListView.builder(
                                    physics: const AlwaysScrollableScrollPhysics(),
                                    padding: EdgeInsets.only(
                                      left: horizontalPadding,
                                      right: horizontalPadding,
                                      bottom: 80,
                                    ),
                                    itemCount: animals.length + (_hasMore || _pageError ? 1 : 0),
                                    itemBuilder: (context, index) {
                                      if (index >= animals.length) return _buildListFooter();
                                      final cow = animals[index];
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
                                  );
                                  }),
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

  /// Bottom row of the list: spinner while the next page loads, retry on error.
  Widget _buildListFooter() {
    if (_pageError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: _retryPage,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFF166534)),
            label: Text('cow_list_failed'.tr(),
                style: const TextStyle(color: Color(0xFF166534))),
          ),
        ),
      );
    }
    // Fill the screen if the loaded page is shorter than the viewport.
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF166534))),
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
            'cow_list_loading'.tr(),
            style: TextStyle(
              fontSize: _responsiveFontSize(16, context),
              color: context.textSecondary,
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
            _error ?? 'cow_list_failed'.tr(),
            style: TextStyle(
              fontSize: _responsiveFontSize(16, context),
              color: context.textPrimary,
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
              'common_try_again'.tr(),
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
    return EmptyStateWidget(
      icon: Icons.pets,
      title: 'No Cows Added Yet',
      subtitle: 'Start building your herd by adding your first cow to get started.',
      actionLabel: 'Add Cow',
      onAction: () => context.push('/add-cow'),
    );
  }
}
