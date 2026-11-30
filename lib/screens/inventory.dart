import 'package:flutter/material.dart';
import 'package:calviq/utils/app_theme.dart';

class BlockManagementScreen extends StatefulWidget {
  const BlockManagementScreen({Key? key}) : super(key: key);

  @override
  State<BlockManagementScreen> createState() => _BlockManagementScreenState();
}

class _BlockManagementScreenState extends State<BlockManagementScreen> {
  final List<FarmBlock> _blocks = [
    FarmBlock(
      name: 'Block A',
      totalCows: 45,
      lactating: 28,
      pregnant: 8,
      calves: 4,
      sick: 5,
      milkProduction: 320,
      status: 'Normal',
      lastMilking: DateTime.now().subtract(const Duration(hours: 3)),
    ),
    FarmBlock(
      name: 'Block B',
      totalCows: 32,
      lactating: 18,
      pregnant: 6,
      calves: 3,
      sick: 5,
      milkProduction: 180,
      status: 'Attention',
      lastMilking: DateTime.now().subtract(const Duration(hours: 5)),
    ),
    FarmBlock(
      name: 'Block C',
      totalCows: 65,
      lactating: 42,
      pregnant: 12,
      calves: 6,
      sick: 5,
      milkProduction: 410,
      status: 'Normal',
      lastMilking: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    FarmBlock(
      name: 'Block D',
      totalCows: 28,
      lactating: 15,
      pregnant: 5,
      calves: 2,
      sick: 6,
      milkProduction: 210,
      status: 'Low Production',
      lastMilking: DateTime.now().subtract(const Duration(hours: 6)),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Color(0xFF15803D),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 8,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Block Management',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Manage farm blocks and cattle distribution',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white70,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add, color: Colors.white, size: 24),
                        onPressed: _addNewBlock,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Stats Overview
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: _buildFarmStat(
                      context,
                      'Total Blocks',
                      '${_blocks.length}',
                      Icons.grid_view,
                      const Color(0xFF15803D),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildFarmStat(
                      context,
                      'Total Cows',
                      '${_blocks.fold(0, (sum, block) => sum + block.totalCows)}',
                      Icons.agriculture,
                      const Color(0xFF3B82F6),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildFarmStat(
                      context,
                      'Daily Milk',
                      '${_blocks.fold(0, (sum, block) => sum + block.milkProduction)} L',
                      Icons.water_drop,
                      const Color(0xFF8B5CF6),
                    ),
                  ),
                ],
              ),
            ),

            // Blocks List
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: _blocks.length,
                itemBuilder: (context, index) {
                  final block = _blocks[index];
                  return _buildBlockCard(context, block);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFarmStat(BuildContext context, String label, String value, IconData icon, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 16),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlockCard(BuildContext context, FarmBlock block) {
    final statusColor = _getStatusColor(block.status);
    final totalCows = block.totalCows;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Block Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  block.name,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor.withOpacity(0.3)),
                  ),
                  child: Text(
                    block.status,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Stats Grid
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.5,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                _buildStatCell(
                  context,
                  'Total',
                  '$totalCows',
                  Icons.people,
                  const Color(0xFF15803D),
                ),
                _buildStatCell(
                  context,
                  'Lactating',
                  '${block.lactating}',
                  Icons.water_drop,
                  const Color(0xFF3B82F6),
                ),
                _buildStatCell(
                  context,
                  'Pregnant',
                  '${block.pregnant}',
                  Icons.pregnant_woman,
                  const Color(0xFF8B5CF6),
                ),
                _buildStatCell(
                  context,
                  'Calves',
                  '${block.calves}',
                  Icons.child_care,
                  const Color(0xFFF59E0B),
                ),
                _buildStatCell(
                  context,
                  'Sick',
                  '${block.sick}',
                  Icons.medical_services,
                  const Color(0xFFDC2626),
                ),
                _buildStatCell(
                  context,
                  'Milk',
                  '${block.milkProduction}L',
                  Icons.local_drink,
                  const Color(0xFF10B981),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Last Milking & Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Last Milking: ${_formatTime(block.lastMilking)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecondary,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.visibility, size: 18, color: Color(0xFF64748B)),
                      onPressed: () => _viewBlockDetails(block),
                      padding: EdgeInsets.zero,
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, size: 18, color: Color(0xFF3B82F6)),
                      onPressed: () => _editBlock(block),
                      padding: EdgeInsets.zero,
                    ),
                    IconButton(
                      icon: const Icon(Icons.agriculture, size: 18, color: Color(0xFF15803D)),
                      onPressed: () => _assignCows(block),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCell(BuildContext context, String label, String value, IconData icon, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 12, color: color),
                const SizedBox(width: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: context.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'normal':
        return const Color(0xFF10B981);
      case 'attention':
        return const Color(0xFFF59E0B);
      case 'low production':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF64748B);
    }
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inHours == 0) {
      return 'Just now';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }

  void _addNewBlock() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Block'),
        content: const Text('This feature is under development.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _viewBlockDetails(FarmBlock block) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BlockDetailsScreen(block: block),
      ),
    );
  }

  void _editBlock(FarmBlock block) {
    // Implementation for editing block
  }

  void _assignCows(FarmBlock block) {
    // Implementation for assigning cows
  }
}

class FarmBlock {
  final String name;
  final int totalCows;
  final int lactating;
  final int pregnant;
  final int calves;
  final int sick;
  final int milkProduction;
  final String status;
  final DateTime lastMilking;

  FarmBlock({
    required this.name,
    required this.totalCows,
    required this.lactating,
    required this.pregnant,
    required this.calves,
    required this.sick,
    required this.milkProduction,
    required this.status,
    required this.lastMilking,
  });
}

// Block Details Screen
class BlockDetailsScreen extends StatelessWidget {
  final FarmBlock block;

  const BlockDetailsScreen({Key? key, required this.block}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: _getStatusColor(block.status),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              block.name,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              block.status,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.9),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Block Info Card
                    Container(
                      decoration: BoxDecoration(
                        color: context.cardColor,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            _buildDetailRow(context, 'Total Cows', '${block.totalCows}'),
                            const Divider(),
                            _buildDetailRow(context, 'Lactating Cows', '${block.lactating}'),
                            const Divider(),
                            _buildDetailRow(context, 'Pregnant Cows', '${block.pregnant}'),
                            const Divider(),
                            _buildDetailRow(context, 'Calves', '${block.calves}'),
                            const Divider(),
                            _buildDetailRow(context, 'Sick Cows', '${block.sick}'),
                            const Divider(),
                            _buildDetailRow(context, 'Daily Milk Production', '${block.milkProduction} L'),
                            const Divider(),
                            _buildDetailRow(context, 'Last Milking', _formatTime(block.lastMilking)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'normal':
        return const Color(0xFF10B981);
      case 'attention':
        return const Color(0xFFF59E0B);
      case 'low production':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF64748B);
    }
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inHours == 0) {
      return 'Just now';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }
}
