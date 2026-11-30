import 'dart:async';
import 'package:calviq/models/inventory_item.dart';
import 'package:calviq/services/cow_api_service.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../services/event_bus.dart';
import '../services/dashboard_service.dart';
import '../models/dashboard_models.dart';
import '../services/block_api_service.dart';
import '../services/compliance_service.dart';
import '../services/task_service.dart';
import '../widgets/alert_banner.dart';
import 'cow_profile_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  String _farmName = "DFMS";
  List<_AlertData> _alerts = [];
  final Set<String> _dismissedAlertIds = {};

  List<_NotificationData> _notifications = [];
  String _currentDate = '';
  int _totalAnimals = 0;
  double _dailyMilk = 0.0;
  bool _isLoading = true;
  String? _errorMessage;
  List<BlockStats> _blocks = [];
  bool _loadingBlocks = true;
  List<InventoryItem> _inventoryItems = [];
  StreamSubscription? _eventSubscription;
  int _farmAlertCount = 0;
  int _withdrawalCount = 0;
  int _urgentWithdrawalCount = 0;
  int _todayTaskCount = 0;
  int _overdueTaskCount = 0;
  bool _loadingCompliance = true;

  List<_AlertData> get _visibleAlerts =>
      _alerts.where((a) => a.isVisible).toList();

  int get _unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead).length;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeDate();
    _loadFarmSettings();
    _loadDashboardData();
    _loadBlocksData();
    _loadInventoryData();
    _loadNotifications();
    _loadFarmAlerts();
    _loadComplianceData();

    _eventSubscription = EventBus().onEvent.listen((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _eventSubscription?.cancel();

    super.dispose();
  }

  void _initializeDate() {
    final now = DateTime.now();
    _currentDate = DateFormat('EEEE, MMMM d').format(now).toUpperCase();
  }

  Future<void> _loadFarmSettings() async {
    try {
      final settings = await DashboardService.getFarmSettings();
      if (!mounted) return;
      setState(() => _farmName = settings.farmName);
    } catch (e) {
      debugPrint("Farm fetch error: $e");
    }
  }

  Future<void> _loadFarmAlerts() async {
    try {
      final data = await CowApiService.getAlerts();
      if (!mounted) return;
      setState(() => _farmAlertCount = data['total'] as int? ?? 0);
    } catch (_) {}
  }

  Future<void> _loadComplianceData() async {
    try {
      // Only COUNTS are shown → ask the server for totals instead of
      // downloading lists. Withdrawals: total + "ends within 2 days" from the
      // server's summary (the old per-row check read a field the list never
      // had, so the urgent count was always 0).
      final results = await Future.wait<Object>([
        ComplianceService.getWithdrawalStats(),
        TaskService.getTodayTaskCount(),
        TaskService.getOverdueTaskCount(),
      ]);
      if (!mounted) return;
      final withdrawals = results[0] as ({int total, int urgent});
      final todayTaskCount = results[1] as int;
      final overdueTaskCount = results[2] as int;
      setState(() {
        _withdrawalCount = withdrawals.total;
        _urgentWithdrawalCount = withdrawals.urgent;
        _todayTaskCount = todayTaskCount;
        _overdueTaskCount = overdueTaskCount;
        _loadingCompliance = false;
      });
      _generateAlertsAndNotifications();
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingCompliance = false);
    }
  }

  Future<void> _loadDashboardData() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      // The two values shown here, requested in parallel. (A third call,
      // /dashboard/summary, was awaited first and its result never used.)
      final results = await Future.wait<Object>([
        DashboardService.getTodayMilk(),
        DashboardService.getTotalAnimals(),
      ]);
      final todayMilk = results[0] as double;
      final animalData = results[1] as Map<String, dynamic>;

      if (!mounted) return;

      setState(() {
        _totalAnimals = animalData['totalAnimals'] as int? ?? 0;
        _dailyMilk = todayMilk;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Dashboard error: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load dashboard data';
      });
    }
  }

  Future<void> _loadBlocksData() async {
    try {
      setState(() => _loadingBlocks = true);
      final apiBlocks = await BlockApiService.getBlocksWithStats();
      if (!mounted) return;

      final blocks = apiBlocks.map((apiBlock) {
        return BlockStats(
          id: apiBlock.id,
          blockName: apiBlock.blockName,
          blockType: apiBlock.blockType,
          capacity: apiBlock.capacity,
          initialStatus: apiBlock.initialStatus,
          animalCount: apiBlock.animalCount,
          lactatingCount: apiBlock.lactatingCount,
        );
      }).toList();

      setState(() {
        _blocks = List.from(blocks);
        _loadingBlocks = false;
      });

      Future.microtask(() {
        if (mounted) {
          _generateAlertsAndNotifications();
        }
      });
      _generateAlertsAndNotifications();
    } catch (e) {
      debugPrint('Blocks error: $e');
      if (!mounted) return;
      setState(() => _loadingBlocks = false);
    }
  }

  Future<void> _loadInventoryData() async {
    try {
      // Only used for the low-stock alerts → ask for low-stock items only.
      final items = await DashboardService.getInventory(lowStockOnly: true);
      if (!mounted) return;
      setState(() => _inventoryItems = items);
      _generateAlertsAndNotifications();
    } catch (e) {
      debugPrint('Inventory error: $e');
    }
  }

  Future<void> _loadNotifications() async {
    try {
      final notifications = await DashboardService.getNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = notifications.map((n) {
          return _NotificationData(
            id: n.id,
            title: n.title,
            message: n.message,
            time: _formatNotificationTime(n.createdAt),
            isRead: n.isRead,
            route: _getRouteFromType(n.type),
            extraData: {
              if (n.blockId != null) 'blockId': n.blockId,
              if (n.itemId != null) 'itemId': n.itemId,
              if (n.vaccinationId != null) 'vaccinationId': n.vaccinationId,
              if (n.issueId != null) 'issueId': n.issueId,
              if (n.cowTag != null) 'cowTag': n.cowTag,
            },
          );
        }).toList();
      });
    } catch (e) {
      debugPrint("Notification fetch error: $e");
    }
  }

  void _navigateToLogMilk(BuildContext context) async {
    final result = await context.push('/log-milk');
    if (result == true) {
      _loadDashboardData();
    }
  }

  String _formatNotificationTime(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 1) return "Just now";
    if (diff.inMinutes < 60) return "${diff.inMinutes} min ago";
    if (diff.inHours < 24) return "${diff.inHours} hr ago";
    return DateFormat('MMM d, yyyy').format(date);
  }

  String? _getRouteFromType(String? type) {
    switch (type) {
      case 'block_full':
      case 'block_attention':
      case 'block_capacity_alert':
        return '/block-management';
      case 'low_stock':
      case 'inventory_low_stock':
        return '/inventory';
      case 'vaccination_due':
      case 'vaccination_reminder':
        return '/health/vaccination';
      case 'issue_reported':
        return '/health/report-issue';
      case 'treatment_reminder':
        return '/health/treatments';
      case 'withdrawal_urgent':
        return '/compliance/withdrawals';
      case 'overdue_tasks':
        return '/tasks';
      default:
        return null;
    }
  }

  void _generateAlertsAndNotifications() {
    List<_AlertData> newAlerts = [];
    List<_NotificationData> newNotifications = [];

    for (var block in _blocks) {
      final occupancyRate =
          block.capacity > 0 ? (block.animalCount / block.capacity) * 100 : 0.0;

      if (block.initialStatus == 'full' || occupancyRate >= 90) {
        final alertId = 'block-full-${block.id}';
        if (!_dismissedAlertIds.contains(alertId)) {
          newAlerts.add(_AlertData(
            id: alertId,
            type: AlertType.error,
            title: 'Block Full: ${block.blockName}',
            message:
                '${block.blockName} is at ${occupancyRate.toInt()}% capacity '
                '(${block.animalCount}/${block.capacity} animals).',
            isVisible: true,
            route: '/block-management',
            extraData: {'blockId': block.id},
          ));
        }
        newNotifications.insert(
            0,
            _NotificationData(
              id: 'notif-block-full-${block.id}-${DateTime.now().millisecondsSinceEpoch}',
              title: 'Block Full Alert',
              message:
                  '${block.blockName} has reached ${occupancyRate.toInt()}% capacity',
              time: 'Just now',
              isRead: false,
              route: '/block-management',
              extraData: {'blockId': block.id},
            ));
      } else if (block.initialStatus == 'optimal' || occupancyRate >= 75) {
        final alertId = 'block-optimal-${block.id}';
        if (!_dismissedAlertIds.contains(alertId)) {
          newAlerts.add(_AlertData(
            id: alertId,
            type: AlertType.warning,
            title: 'Block Attention: ${block.blockName}',
            message:
                '${block.blockName} is at ${occupancyRate.toInt()}% capacity '
                '(${block.animalCount}/${block.capacity} animals).',
            isVisible: true,
            route: '/block-management',
            extraData: {'blockId': block.id},
          ));
        }
        newNotifications.insert(
            0,
            _NotificationData(
              id: 'notif-block-optimal-${block.id}-${DateTime.now().millisecondsSinceEpoch}',
              title: 'Block Attention Required',
              message:
                  '${block.blockName} has reached ${occupancyRate.toInt()}% capacity',
              time: 'Just now',
              isRead: false,
              route: '/block-management',
              extraData: {'blockId': block.id},
            ));
      }
    }

    for (var item in _inventoryItems) {
      if (item.currentStock < item.minThreshold) {
        final percentage = item.minThreshold > 0
            ? ((item.currentStock / item.minThreshold) * 100).toInt()
            : 0;
        final alertId = 'low-stock-${item.id}';
        if (!_dismissedAlertIds.contains(alertId)) {
          newAlerts.add(_AlertData(
            id: alertId,
            type: AlertType.error,
            title: 'Low Stock: ${item.name}',
            message: '${item.name} is at ${percentage}% of minimum threshold '
                '(${item.currentStock.toStringAsFixed(1)}/${item.minThreshold.toStringAsFixed(1)} ${item.unit}).',
            isVisible: true,
            route: '/inventory',
            extraData: {'itemId': item.id},
          ));
        }
        newNotifications.insert(
            0,
            _NotificationData(
              id: 'notif-low-stock-${item.id}-${DateTime.now().millisecondsSinceEpoch}',
              title: 'Low Stock Alert',
              message: '${item.name} is below minimum threshold',
              time: 'Just now',
              isRead: false,
              route: '/inventory',
              extraData: {'itemId': item.id},
            ));
      }
    }

    // Withdrawal urgency alerts
    if (_urgentWithdrawalCount > 0) {
      const alertId = 'withdrawal-urgent';
      if (!_dismissedAlertIds.contains(alertId)) {
        newAlerts.add(_AlertData(
          id: alertId,
          type: AlertType.error,
          title: 'Urgent: Milk Withdrawal',
          message: '$_urgentWithdrawalCount cow${_urgentWithdrawalCount > 1 ? 's' : ''} '
              'under milk withdrawal expire within 2 days. Check compliance.',
          isVisible: true,
          route: '/compliance/withdrawals',
        ));
      }
    }

    // Overdue tasks alert
    if (_overdueTaskCount > 0) {
      const alertId = 'overdue-tasks';
      if (!_dismissedAlertIds.contains(alertId)) {
        newAlerts.add(_AlertData(
          id: alertId,
          type: AlertType.warning,
          title: 'Overdue Tasks',
          message: '$_overdueTaskCount task${_overdueTaskCount > 1 ? 's are' : ' is'} overdue. '
              'Tap to review and complete.',
          isVisible: true,
          route: '/tasks',
        ));
      }
    }

    final previousAlertIds = _alerts.map((a) => a.id).toSet();
    final newAlertIds = newAlerts.map((a) => a.id).toSet();
    final resolvedAlertIds = previousAlertIds.difference(newAlertIds);
    for (var id in resolvedAlertIds) {
      _dismissedAlertIds.remove(id);
    }

    setState(() {
      _alerts = newAlerts;
      _notifications =
          [...newNotifications, ..._notifications].take(20).toList();
    });
  }

  Future<void> _refreshData() async {
    try {
      setState(() => _isLoading = true);

      await Future.wait([
        _loadDashboardData(),
        _loadBlocksData(),
        _loadInventoryData(),
        _loadFarmSettings(),
        _loadNotifications(),
        _loadFarmAlerts(),
        _loadComplianceData(),
      ]);
    } catch (e) {
      debugPrint('Refresh error: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _dismissAlert(String id) {
    setState(() {
      _dismissedAlertIds.add(id);
      _alerts.removeWhere((a) => a.id == id);
    });
  }

  void _clearAllNotifications() async {
    await DashboardService.clearAllNotifications();
    setState(() => _notifications.clear());
  }

  void _navigateToAddTreatment(BuildContext context) =>
      context.push('/health/add-treatment');
  void _navigateToInventory(BuildContext context) => context.push('/inventory');
  void _navigateToBlockManagement(BuildContext context) =>
      context.push('/block-management');

  void _showBlockDetails(BuildContext context, BlockStats block) {
    // Original implementation
  }

  // void _viewAnimalsInBlock(BuildContext context, BlockStats block) {
  //   Navigator.push(
  //     context,
  //     MaterialPageRoute(builder: (_) => AnimalListScreen(block: block)),
  //   );
  // }

  // ─── BUILD ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final isDesktop = w > 800;
    final hp = isDesktop ? 32.0 : 16.0;
    final alerts = _visibleAlerts.take(2).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(children: [
              _buildHeader(hp),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refreshData,
                  color: const Color(0xFF166534),
                  child: isDesktop
                    ? _buildDesktopScroll(hp, alerts)
                    : _buildMobileScroll(hp, alerts),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  // ─── HEADER ────────────────────────────────────────────────────────────────

  Widget _buildHeader(double hp) => Container(
    color: const Color(0xFF14532D),
    padding: EdgeInsets.fromLTRB(hp, 14, hp, 16),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_currentDate,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
            color: Color(0xFFBBF7D0), letterSpacing: 0.5)),
        const SizedBox(height: 2),
        Text(_farmName, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
      ])),
      Row(children: [
        if (!_isLoading) _headerIconBtn(Icons.refresh, _refreshData),
        const SizedBox(width: 8),
        _headerIconBtn(Icons.notifications_outlined, _openNotificationsSheet,
          badge: _unreadNotificationsCount, loading: _isLoading),
      ]),
    ]),
  );

  Widget _headerIconBtn(IconData icon, VoidCallback onTap,
      {int badge = 0, bool loading = false}) =>
    GestureDetector(
      onTap: onTap,
      child: Stack(children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(color: const Color(0xFF166534),
            borderRadius: BorderRadius.circular(20)),
          child: Center(child: loading
            ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Icon(icon, size: 20, color: Colors.white)),
        ),
        if (badge > 0)
          Positioned(top: 4, right: 4, child: Container(
            width: 8, height: 8,
            decoration: BoxDecoration(color: const Color(0xFFF59E0B),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF14532D), width: 1.5)),
          )),
      ]),
    );

  // ─── SCROLL LAYOUTS ────────────────────────────────────────────────────────

  Widget _buildMobileScroll(double hp, List<_AlertData> alerts) =>
    SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _buildStatsHero(hp),
        Padding(
          padding: EdgeInsets.fromLTRB(hp, 20, hp, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_errorMessage != null && !_isLoading) ...[
              _buildErrorBanner(), const SizedBox(height: 16)],
            if (alerts.isNotEmpty) ...[
              _buildAlertsSection(alerts), const SizedBox(height: 20)],
            _buildTodayStatus(),
            _buildQuickActionsSection(),
            const SizedBox(height: 24),
            _buildBlockSection(),
            const SizedBox(height: 24),
          ]),
        ),
      ]),
    );

  Widget _buildDesktopScroll(double hp, List<_AlertData> alerts) =>
    SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _buildStatsHero(hp),
        Padding(
          padding: EdgeInsets.fromLTRB(hp, 24, hp, 24),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 55, child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (_errorMessage != null && !_isLoading) ...[
                _buildErrorBanner(), const SizedBox(height: 16)],
              _buildQuickActionsSection(),
            ])),
            const SizedBox(width: 24),
            Expanded(flex: 45, child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (alerts.isNotEmpty) ...[
                _buildAlertsSection(alerts), const SizedBox(height: 20)],
              _buildTodayStatus(),
              _buildBlockSection(),
            ])),
          ]),
        ),
      ]),
    );

  // ─── STATS HERO ────────────────────────────────────────────────────────────

  Widget _buildStatsHero(double hp) => Container(
    decoration: const BoxDecoration(
      color: Color(0xFF14532D),
      borderRadius: BorderRadius.only(
        bottomLeft: Radius.circular(24), bottomRight: Radius.circular(24)),
      boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 6))],
    ),
    padding: EdgeInsets.fromLTRB(hp, 4, hp, 20),
    child: _isLoading
      ? _buildLoadingStats()
      : Column(children: [
          Row(children: [
            Expanded(child: _buildQuickStat('Daily Milk', Icons.water_drop,
              '${_dailyMilk.toStringAsFixed(1)} L')),
            const SizedBox(width: 12),
            Expanded(child: _buildQuickStat('Total Animals', Icons.pets,
              '$_totalAnimals')),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _buildQuickStat('Tasks Today', Icons.task_alt,
              _loadingCompliance ? '—' : '$_todayTaskCount',
              badge: _overdueTaskCount, badgeColor: const Color(0xFFEF4444))),
            const SizedBox(width: 12),
            Expanded(child: _buildQuickStat('Withdrawals', Icons.medication_liquid,
              _loadingCompliance ? '—' : '$_withdrawalCount active',
              badge: _urgentWithdrawalCount, badgeColor: const Color(0xFFEF4444))),
          ]),
        ]),
  );

  // ─── QUICK ACTIONS ─────────────────────────────────────────────────────────

  Widget _buildQuickActionsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionLabel('QUICK ACCESS'),
      // const SizedBox(height: 12),
      // _actionRow([
      //   _buildQuickAction('Field Log', Icons.bolt,
      //     const Color(0xFF16A34A), const Color(0xFFDCFCE7),
      //     onTap: () => context.push('/quick-event')),
      //   _buildQuickAction('Log Milk', Icons.water_drop,
      //     const Color(0xFF3B82F6), const Color(0xFFDBEAFE),
      //     onTap: () => _navigateToLogMilk(context)),
      //   _buildQuickAction('Scan Tag', Icons.qr_code_scanner,
      //     const Color(0xFF0891B2), const Color(0xFFE0F2FE),
      //     onTap: () => context.push('/more/qr-scanner')),
      // ]),
      const SizedBox(height: 12),
      _actionRow([
        _buildQuickAction('Add Animal', Icons.add_circle_outline,
          const Color(0xFF16A34A), const Color(0xFFDCFCE7),
          onTap: () => _showAddAnimalSheet()),
        _buildQuickAction('Herd Groups', Icons.groups,
          const Color(0xFF059669), const Color(0xFFDCFCE7),
          onTap: () => context.push('/herd-dashboard')),
        _buildQuickAction('Blocks', Icons.grid_view,
          const Color(0xFF7C3AED), const Color(0xFFEDE9FE),
          onTap: () => _navigateToBlockManagement(context)),
      ]),
      const SizedBox(height: 10),
      _actionRow([
        _buildQuickAction('Treatment', Icons.healing,
          const Color(0xFFDC2626), const Color(0xFFFEE2E2),
          onTap: () => _navigateToAddTreatment(context)),
        _buildQuickAction('Inventory', Icons.inventory,
          const Color(0xFFD97706), const Color(0xFFFEF3C7),
          onTap: () => _navigateToInventory(context)),
        _buildQuickActionWithBadge('Tasks', Icons.task_alt,
          const Color(0xFFEA580C), const Color(0xFFFFF7ED),
          badge: _overdueTaskCount,
          onTap: () => context.push('/tasks').then((_) => _loadComplianceData())),
      ]),
      const SizedBox(height: 10),
      _actionRow([
        _buildQuickAction('Milk Logs', Icons.water_drop_outlined,
          const Color(0xFF0891B2), const Color(0xFFE0F2FE),
          onTap: () => context.push('/milk-dashboard')),
        _buildQuickActionWithBadge('Compliance', Icons.verified_user_outlined,
          const Color(0xFFDC2626), const Color(0xFFFEE2E2),
          badge: _urgentWithdrawalCount,
          onTap: () => context.push('/compliance').then((_) => _loadComplianceData())),
        _buildQuickAction('Breeding', Icons.male,
          const Color(0xFF7C3AED), const Color(0xFFEDE9FE),
          onTap: () => context.push('/herd/bulls')),
      ]),
      const SizedBox(height: 10),
      _actionRow([
        _buildQuickAction('Lactation', Icons.show_chart,
          const Color(0xFF8B5CF6), const Color(0xFFEDE9FE),
          onTap: () => context.push('/milk/lactation-curve')),
        _buildQuickAction('Yield vs Cost', Icons.bar_chart,
          const Color(0xFFF59E0B), const Color(0xFFFEF3C7),
          onTap: () => context.push('/milk/yield-vs-cost')),
        _buildQuickActionWithBadge('Herd Alerts', Icons.crisis_alert,
          const Color(0xFFDC2626), const Color(0xFFFEE2E2),
          badge: _farmAlertCount,
          onTap: () => context.push('/alerts').then((_) => _loadFarmAlerts())),
      ]),
    ],
  );

  Widget _actionRow(List<Widget> items) => Row(
    children: List.generate(items.length * 2 - 1,
      (i) => i.isEven ? Expanded(child: items[i ~/ 2]) : const SizedBox(width: 10)));

  // ─── ADD ANIMAL SHEET ───────────────────────────────────────────────────────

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
            const Text(
              'Add New Animal',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Select the type of animal to add',
              style: TextStyle(fontSize: 14, color: Color(0xFF64748B)),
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
                  if (result == true && mounted) _loadDashboardData();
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
                  if (result == true && mounted) _loadDashboardData();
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
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1E293B))),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 13, color: Color(0xFF64748B))),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(text,
    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
      color: Color(0xFF64748B), letterSpacing: 0.5));

  // ─── BLOCK SECTION ─────────────────────────────────────────────────────────

  Widget _buildBlockSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(children: [
        _sectionLabel('BLOCK OVERVIEW'),
        const Spacer(),
        GestureDetector(
          onTap: () => _navigateToBlockManagement(context),
          child: const Row(children: [
            Text('View All', style: TextStyle(fontSize: 11,
              fontWeight: FontWeight.w700, color: Color(0xFF166534))),
            SizedBox(width: 4),
            Icon(Icons.arrow_forward, size: 12, color: Color(0xFF166534)),
          ]),
        ),
      ]),
      const SizedBox(height: 12),
      if (_loadingBlocks)
        _buildBlocksLoading()
      else if (_blocks.isEmpty)
        _buildNoBlocks()
      else
        Column(children: List.generate(_blocks.length, (i) {
          final b = _blocks[i];
          final occ = b.capacity > 0 ? (b.animalCount / b.capacity) * 100 : 0.0;
          final status = occ >= 90 || b.initialStatus == 'full' ? 'Full'
            : occ >= 75 || b.initialStatus == 'optimal' ? 'Attention' : 'Normal';
          return Column(children: [
            _buildBlockOverview(b.blockName, b.animalCount,
              '${(b.lactatingCount * 10).toInt()}L', status,
              onTap: () => _showBlockDetails(context, b)),
            if (i < _blocks.length - 1) const SizedBox(height: 12),
          ]);
        })),
    ],
  );

  // ─── ALERTS SECTION ────────────────────────────────────────────────────────

  Widget _buildAlertsSection(List<_AlertData> alerts) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionLabel('ATTENTION REQUIRED'),
      const SizedBox(height: 12),
      ...alerts.map((alert) => Padding(
        padding: EdgeInsets.only(bottom: alert != alerts.last ? 8 : 0),
        child: GestureDetector(
          onTap: () {
            if (alert.route == null) return;
            alert.route == '/inventory'
              ? _navigateToInventory(context)
              : context.push(alert.route!, extra: alert.extraData);
          },
          child: AlertBanner(key: ValueKey(alert.id), type: alert.type,
            title: alert.title, message: alert.message,
            onDismiss: () => _dismissAlert(alert.id)),
        ),
      )),
    ],
  );

  // ─── TODAY STATUS ──────────────────────────────────────────────────────────

  Widget _buildTodayStatus() {
    if (_loadingCompliance) return const SizedBox.shrink();
    if (_withdrawalCount == 0 && _todayTaskCount == 0 && _overdueTaskCount == 0)
      return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionLabel("TODAY'S STATUS"),
      const SizedBox(height: 12),
      Row(children: [
        if (_todayTaskCount > 0 || _overdueTaskCount > 0)
          Expanded(child: _buildLiveStatusCard(
            label: 'Tasks', icon: Icons.task_alt,
            mainValue: '$_todayTaskCount', mainLabel: 'due today',
            subValue: _overdueTaskCount > 0 ? '$_overdueTaskCount overdue' : null,
            color: _overdueTaskCount > 0
              ? const Color(0xFFDC2626) : const Color(0xFFEA580C),
            bgColor: _overdueTaskCount > 0
              ? const Color(0xFFFEE2E2) : const Color(0xFFFFF7ED),
            onTap: () => context.push('/tasks'),
          )),
        if ((_todayTaskCount > 0 || _overdueTaskCount > 0) && _withdrawalCount > 0)
          const SizedBox(width: 12),
        if (_withdrawalCount > 0)
          Expanded(child: _buildLiveStatusCard(
            label: 'Withdrawals', icon: Icons.medication_liquid,
            mainValue: '$_withdrawalCount', mainLabel: 'active',
            subValue: _urgentWithdrawalCount > 0
              ? '$_urgentWithdrawalCount urgent' : null,
            color: _urgentWithdrawalCount > 0
              ? const Color(0xFFDC2626) : const Color(0xFF0891B2),
            bgColor: _urgentWithdrawalCount > 0
              ? const Color(0xFFFEE2E2) : const Color(0xFFE0F2FE),
            onTap: () => context.push('/compliance/withdrawals'),
          )),
      ]),
      const SizedBox(height: 20),
    ]);
  }

  // ─── ERROR BANNER ──────────────────────────────────────────────────────────

  Widget _buildErrorBanner() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFFECACA))),
    child: Row(children: [
      const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 18),
      const SizedBox(width: 8),
      Expanded(child: Text(_errorMessage!,
        style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12))),
      GestureDetector(onTap: _refreshData,
        child: const Text('Retry', style: TextStyle(
          color: Color(0xFF3B82F6), fontSize: 12, fontWeight: FontWeight.w600))),
    ]),
  );

  // ─── NOTIFICATIONS SHEET ───────────────────────────────────────────────────

  void _openNotificationsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (_, setSt) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.65),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 12),
            child: Row(children: [
              const Text('Notifications', style: TextStyle(fontSize: 18,
                fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
              if (_unreadNotificationsCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFF59E0B),
                    borderRadius: BorderRadius.circular(10)),
                  child: Text('$_unreadNotificationsCount new',
                    style: const TextStyle(fontSize: 11,
                      fontWeight: FontWeight.w700, color: Colors.white))),
              ],
              const Spacer(),
              if (_notifications.isNotEmpty)
                TextButton(
                  onPressed: () { _clearAllNotifications(); setSt(() {}); },
                  child: const Text('Clear All', style: TextStyle(
                    fontSize: 13, color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600))),
            ]),
          ),
          const Divider(height: 1, color: Color(0xFFE7E5E4)),
          Flexible(child: _notifications.isEmpty
            ? const Padding(padding: EdgeInsets.all(40),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.notifications_none_rounded,
                    size: 48, color: Color(0xFFCBD5E1)),
                  SizedBox(height: 12),
                  Text('All caught up!', style: TextStyle(fontSize: 16,
                    fontWeight: FontWeight.w600, color: Color(0xFF94A3B8))),
                  SizedBox(height: 4),
                  Text('No new notifications', style: TextStyle(
                    fontSize: 13, color: Color(0xFFCBD5E1))),
                ]))
            : ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                itemCount: _notifications.length,
                itemBuilder: (c, i) {
                  final n = _notifications[i];
                  return GestureDetector(
                    onTap: () async {
                      final route = n.route;
                      final extraData = n.extraData;
                      final nav = Navigator.of(ctx);
                      final router = GoRouter.of(context);
                      await DashboardService.markNotificationAsRead(n.id);
                      if (!mounted) return;
                      setState(() => _notifications[i] = n.copyWith(isRead: true));
                      setSt(() {});
                      if (route != null) {
                        nav.pop();
                        router.push(route, extra: extraData);
                      }
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: n.isRead
                          ? const Color(0xFFFAFAFA)
                          : const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: n.isRead
                          ? const Color(0xFFF1F5F9)
                          : const Color(0xFFBBF7D0))),
                      child: Row(children: [
                        Container(width: 8, height: 8,
                          margin: const EdgeInsets.only(top: 4, right: 10),
                          decoration: BoxDecoration(
                            color: n.isRead
                              ? Colors.transparent
                              : const Color(0xFFF59E0B),
                            shape: BoxShape.circle)),
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                          Text(n.title, style: TextStyle(fontSize: 14,
                            fontWeight: n.isRead
                              ? FontWeight.w500 : FontWeight.w700,
                            color: const Color(0xFF1E293B))),
                          const SizedBox(height: 2),
                          Text(n.message,
                            maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12, color: Color(0xFF64748B))),
                          const SizedBox(height: 4),
                          Text(n.time, style: const TextStyle(
                            fontSize: 11, color: Color(0xFF94A3B8))),
                        ])),
                        if (n.route != null)
                          const Padding(padding: EdgeInsets.only(left: 8),
                            child: Icon(Icons.arrow_forward_ios,
                              size: 12, color: Color(0xFFCBD5E1))),
                      ]),
                    ),
                  );
                },
              )),
          SizedBox(height: MediaQuery.of(context).viewInsets.bottom + 16),
        ]),
      )),
    );
  }

  // ─── BLOCK LOADING / EMPTY ─────────────────────────────────────────────────

  Widget _buildBlocksLoading() {
    return Column(
      children: List.generate(3, (index) {
        return Column(
          children: [
            Container(
              height: 120,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE7E5E4), width: 1),
              ),
              child: const Center(
                child: CircularProgressIndicator(color: Color(0xFF14532D)),
              ),
            ),
            if (index < 2) const SizedBox(height: 12),
          ],
        );
      }),
    );
  }

  Widget _buildNoBlocks() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 🖼️ IMAGE
            Image.asset(
              'assets/emptyBlock.png',
              height: 140,
            ),

            const SizedBox(height: 24),

            // 🧾 TITLE
            const Text(
              'No Blocks Available',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),

            const SizedBox(height: 10),

            // 📄 SUBTITLE
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'You haven’t created any blocks yet.\nStart by adding a new block to manage your cows.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF64748B),
                  height: 1.5,
                ),
              ),
            ),

            const SizedBox(height: 26),

            // ➕ BUTTON
            ElevatedButton(
              onPressed: () => _navigateToBlockManagement(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF14532D),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add, size: 18, color: Colors.white),
                  SizedBox(width: 8),
                  Text(
                    'Add Block',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlockOverview(
    String name,
    int animals,
    String milk,
    String status, {
    required VoidCallback onTap,
  }) {
    final isAttention = status == 'Attention' || status == 'Full';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE7E5E4), width: 1),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 3,
                  offset: const Offset(0, 1)),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF292524))),
                      Text('$animals Animals',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF78716C))),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(milk,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF292524))),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: isAttention
                            ? const Color(0xFFFEF3C7)
                            : const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: isAttention
                              ? const Color(0xFF92400E)
                              : const Color(0xFF166534),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingStats() {
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF15803D).withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: const Color(0xFF15803D).withValues(alpha: 0.5), width: 1),
            ),
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Color(0xFFA7F3D0))),
                      SizedBox(width: 8),
                      SizedBox(
                          width: 60,
                          height: 12,
                          child: LinearProgressIndicator(
                              backgroundColor: Color(0xFF15803D),
                              color: Color(0xFFA7F3D0))),
                    ],
                  ),
                  SizedBox(height: 8),
                  SizedBox(
                      width: 40,
                      height: 20,
                      child: LinearProgressIndicator(
                          backgroundColor: Color(0xFF15803D),
                          color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF15803D).withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: const Color(0xFF15803D).withValues(alpha: 0.5), width: 1),
            ),
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Color(0xFFA7F3D0))),
                      SizedBox(width: 8),
                      SizedBox(
                          width: 60,
                          height: 12,
                          child: LinearProgressIndicator(
                              backgroundColor: Color(0xFF15803D),
                              color: Color(0xFFA7F3D0))),
                    ],
                  ),
                  SizedBox(height: 8),
                  SizedBox(
                      width: 40,
                      height: 20,
                      child: LinearProgressIndicator(
                          backgroundColor: Color(0xFF15803D),
                          color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }


  Widget _buildQuickStat(String label, IconData icon, String value, {int badge = 0, Color? badgeColor}) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF15803D).withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: const Color(0xFF15803D).withValues(alpha: 0.5), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: const Color(0xFFA7F3D0)),
                const SizedBox(width: 8),
                Expanded(child: Text(label,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFA7F3D0)))),
                if (badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeColor ?? const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(value,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveStatusCard({
    required String label,
    required IconData icon,
    required String mainValue,
    required String mainLabel,
    String? subValue,
    required Color color,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 3, offset: const Offset(0, 1))],
        ),
        child: Row(children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
            const SizedBox(height: 2),
            RichText(text: TextSpan(children: [
              TextSpan(text: mainValue, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color)),
              TextSpan(text: ' $mainLabel', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
            ])),
            if (subValue != null) ...[
              const SizedBox(height: 2),
              Text(subValue, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
            ],
          ])),
          Icon(Icons.arrow_forward_ios, size: 12, color: color.withValues(alpha: 0.6)),
        ]),
      ),
    );
  }

  Widget _buildQuickAction(
    String label,
    IconData icon,
    Color iconColor,
    Color bgColor, {
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE7E5E4), width: 1),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 3,
                  offset: const Offset(0, 1)),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: bgColor, borderRadius: BorderRadius.circular(20)),
                  child: Center(child: Icon(icon, size: 20, color: iconColor)),
                ),
                const SizedBox(height: 8),
                Text(label,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E293B))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionWithBadge(
    String label,
    IconData icon,
    Color iconColor,
    Color bgColor, {
    required VoidCallback onTap,
    int badge = 0,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: badge > 0 ? iconColor.withValues(alpha: 0.4) : const Color(0xFFE7E5E4)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 3, offset: const Offset(0, 1))],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(children: [
                Container(width: 40, height: 40,
                  decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(20)),
                  child: Center(child: Icon(icon, size: 20, color: iconColor))),
                if (badge > 0)
                  Positioned(top: 0, right: 0, child: Container(
                    width: 16, height: 16,
                    decoration: BoxDecoration(color: iconColor, shape: BoxShape.circle),
                    child: Center(child: Text('$badge',
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700))))),
              ]),
              const SizedBox(height: 8),
              Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
            ]),
          ),
        ),
      ),
    );
  }
}

class AnimalListScreen extends StatefulWidget {
  final BlockStats block;
  const AnimalListScreen({Key? key, required this.block}) : super(key: key);

  @override
  State<AnimalListScreen> createState() => _AnimalListScreenState();
}

class _AnimalListScreenState extends State<AnimalListScreen> {
  List<Cow> _animals = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadAnimals();
  }

  Future<void> _loadAnimals() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final animals = await DashboardService.getAnimalsInBlock(widget.block.id);
      setState(() {
        _animals = animals;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load animals: $e';
      });
    }
  }

  Future<void> _refreshData() async => _loadAnimals();

  void _navigateToCowProfile(BuildContext context, Cow animal) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CowProfileScreen(cowId: animal.id)),
    );
  }

  Color _getBlockColor(String blockId) {
    final colors = [
      const Color(0xFF3B82F6),
      const Color(0xFF10B981),
      const Color(0xFF8B5CF6),
      const Color(0xFFF59E0B),
      const Color(0xFFEF4444),
      const Color(0xFF06B6D4),
    ];
    final hash = blockId.hashCode.abs();
    return colors[hash % colors.length];
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'sick':
        return const Color(0xFFDC2626);
      case 'lactating':
        return const Color(0xFF2563EB);
      case 'pregnant':
        return const Color(0xFF8B5CF6);
      case 'dry':
        return const Color(0xFFF59E0B);
      case 'calf':
        return const Color(0xFF06B6D4);
      case 'open':
        return const Color(0xFF10B981);
      default:
        return const Color(0xFF64748B);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 800;
    final horizontalPadding = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.block.blockName,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B)),
            ),
            Text(
              '${widget.block.animalCount} Animals',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF1E293B)),
            onPressed: _refreshData,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: _isLoading
              ? _buildLoadingState()
              : _errorMessage != null
                  ? _buildErrorState()
                  : Column(
                      children: [
                        Container(
                          margin: const EdgeInsets.all(16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2)),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: _getBlockColor(widget.block.id)
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    widget.block.blockName
                                        .substring(0, 1)
                                        .toUpperCase(),
                                    style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                        color: _getBlockColor(widget.block.id)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.block.blockType,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1E293B)),
                                    ),
                                    Text(
                                      'Capacity: ${widget.block.animalCount}/${widget.block.capacity} animals',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ),
                              if (widget.block.lactatingCount > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${widget.block.lactatingCount} Lactating',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF2563EB)),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: horizontalPadding),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'ANIMALS IN BLOCK',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF64748B),
                                    letterSpacing: 0.5),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: const Color(0xFFE2E8F0)),
                                ),
                                child: Text(
                                  '${_animals.length} Animals',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1E293B)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: _animals.isEmpty
                              ? _buildEmptyState()
                              : RefreshIndicator(
                                  onRefresh: _refreshData,
                                  color: const Color(0xFF14532D),
                                  child: ListView.builder(
                                    padding: EdgeInsets.all(horizontalPadding),
                                    itemCount: _animals.length,
                                    itemBuilder: (context, index) {
                                      final animal = _animals[index];
                                      return _buildAnimalCard(animal, context);
                                    },
                                  ),
                                ),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFF14532D)),
          const SizedBox(height: 16),
          Text(
            'Loading animals...',
            style: TextStyle(
                color: const Color(0xFF64748B),
                fontSize: 14,
                fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Color(0xFFDC2626)),
          const SizedBox(height: 16),
          Text(
            _errorMessage ?? 'Failed to load animals',
            style: const TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 16,
                fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadAnimals,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF14532D),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: const Text('Try Again',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
                color: Color(0xFFF1F5F9), shape: BoxShape.circle),
            child: const Center(
                child: Icon(Icons.pets, size: 32, color: Color(0xFF94A3B8))),
          ),
          const SizedBox(height: 24),
          const Text(
            'No animals in this block',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 8),
          const Text(
            'Animals added to this block will appear here',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 14,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimalCard(Cow animal, BuildContext context) {
    return GestureDetector(
      onTap: () => _navigateToCowProfile(context, animal),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: _getStatusColor(animal.status).withValues(alpha: 0.1),
              child: Icon(Icons.pets, color: _getStatusColor(animal.status)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(animal.tagNumber,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text("${animal.breed} • Age: ${animal.age}",
                      style: const TextStyle(
                          fontSize: 13, color: Color(0xFF64748B))),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _getStatusColor(animal.status).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                animal.status,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _getStatusColor(animal.status)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlertData {
  final String id;
  final AlertType type;
  final String title;
  final String message;
  final bool isVisible;
  final String? route;
  final Map<String, dynamic>? extraData;

  _AlertData({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.isVisible,
    this.route,
    this.extraData,
  });

  _AlertData copyWith({
    String? id,
    AlertType? type,
    String? title,
    String? message,
    bool? isVisible,
    String? route,
    Map<String, dynamic>? extraData,
  }) {
    return _AlertData(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      message: message ?? this.message,
      isVisible: isVisible ?? this.isVisible,
      route: route ?? this.route,
      extraData: extraData ?? this.extraData,
    );
  }
}

class _NotificationData {
  final String id;
  final String title;
  final String message;
  final String time;
  final bool isRead;
  final String? route;
  final Map<String, dynamic>? extraData;

  _NotificationData({
    required this.id,
    required this.title,
    required this.message,
    required this.time,
    required this.isRead,
    this.route,
    this.extraData,
  });

  _NotificationData copyWith({
    String? id,
    String? title,
    String? message,
    String? time,
    bool? isRead,
    String? route,
    Map<String, dynamic>? extraData,
  }) {
    return _NotificationData(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      time: time ?? this.time,
      isRead: isRead ?? this.isRead,
      route: route ?? this.route,
      extraData: extraData ?? this.extraData,
    );
  }
}
