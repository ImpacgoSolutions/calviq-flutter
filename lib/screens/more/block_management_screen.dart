//screens/more/block_management_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/block_api_service.dart';
import '../health/reports/cow_block_detail_screen.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class BlockManagementMoreScreen extends StatefulWidget {
  const BlockManagementMoreScreen({super.key});

  @override
  State<BlockManagementMoreScreen> createState() =>
      _BlockManagementMoreScreenState();
}

class _BlockManagementMoreScreenState extends State<BlockManagementMoreScreen> {
  List<BlockData> _allBlocks = [];
  bool _isLoading = true;
  String? _errorMessage;
  int _totalBlocks = 0;
  int _totalAnimals = 0;

  @override
  void initState() {
    super.initState();
    _loadBlocks();
  }

  Future<void> _loadBlocks() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final blocks = await BlockApiService.getBlocksWithStats();
      _allBlocks = blocks.map((apiBlock) {
        final occupancyRate = apiBlock.capacity > 0
            ? (apiBlock.animalCount / apiBlock.capacity) * 100
            : 0.0;
        BlockStatus status;
        if (occupancyRate >= 90) {
          status = BlockStatus.full;
        } else if (occupancyRate >= 75) {
          status = BlockStatus.optimal;
        } else {
          status = BlockStatus.available;
        }

        if (apiBlock.initialStatus == 'full') {
          status = BlockStatus.full;
        } else if (apiBlock.initialStatus == 'optimal') {
          status = BlockStatus.optimal;
        } else if (apiBlock.initialStatus == 'available') {
          status = BlockStatus.available;
        }

        return BlockData(
          id: apiBlock.id,
          name: apiBlock.blockName,
          type: apiBlock.blockType,
          count: apiBlock.animalCount,
          capacity: apiBlock.capacity,
          milk: apiBlock.lactatingCount,
          status: status,
          lastMilking: 'Today',
        );
      }).toList();

      _totalBlocks = _allBlocks.length;
      _totalAnimals = _allBlocks.fold(0, (sum, block) => sum + block.count);

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading blocks: $e');
      setState(() {
        _isLoading = false;
        _errorMessage = 'dashboard_failed_to_load'.tr();
      });
    }
  }

  Color _getStatusColor(BlockStatus status) {
    switch (status) {
      case BlockStatus.full:
        return const Color(0xFFDC2626);
      case BlockStatus.optimal:
        return const Color(0xFFF59E0B);
      case BlockStatus.available:
        return const Color(0xFF10B981);
    }
  }

  String _getStatusText(BlockStatus status) {
    switch (status) {
      case BlockStatus.full:
        return 'dashboard_active'.tr();
      case BlockStatus.optimal:
        return 'dashboard_active'.tr();
      case BlockStatus.available:
        return 'dashboard_active'.tr();
    }
  }

  Color _getBlockColor(String blockId) {
    final colors = [
      const Color(0xFF3B82F6),
      const Color(0xFF10B981),
      const Color(0xFF8B5CF6),
      const Color(0xFFF59E0B),
      const Color(0xFFEF4444),
      const Color(0xFF06B6D4),
      const Color(0xFFF97316),
    ];

    final hash = blockId.hashCode.abs();
    return colors[hash % colors.length];
  }

  void _addNewBlock() {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: AddBlockDialog(
            onBlockAdded: (newBlock) async {
              try {
                await BlockApiService.createBlock(newBlock);
                await _loadBlocks();
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('block_add'.tr()),
                    backgroundColor: const Color(0xFF10B981),
                  ),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('common_failed'.tr()),
                    backgroundColor: const Color(0xFFDC2626),
                  ),
                );
              }
            },
            onCancel: () => Navigator.pop(context),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'more_block_mgmt'.tr(),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
        actions: const [],
      ),
      body: _isLoading
          ? _buildLoadingState()
          : _errorMessage != null
              ? _buildErrorState()
              : RefreshIndicator(
                  onRefresh: _loadBlocks,
                  color: const Color(0xFF166634),
                  child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Overview Card
                      Container(
                        decoration: BoxDecoration(
                          color: context.infoBgColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: context.infoBgColor, width: 1),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline,
                                color: Color(0xFF2563EB), size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'dashboard_block_overview'.tr(),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: context.textPrimary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      _buildQuickStat(
                                          'block_title'.tr(), '$_totalBlocks'),
                                      const SizedBox(width: 16),
                                      _buildQuickStat(
                                          'common_animals'.tr(), '$_totalAnimals'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Blocks List
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'block_title'.tr().toUpperCase(),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: context.textSecondary,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ..._buildBlockList(),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Add New Block Button
                      ElevatedButton(
                        onPressed: _addNewBlock,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.add, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'dashboard_add_block'.tr(),
                              style: const TextStyle(
                                fontSize: 16,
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
                ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(
            color: Color(0xFF2563EB),
          ),
          const SizedBox(height: 16),
          Text(
            'common_loading'.tr(),
            style: TextStyle(
              color: context.textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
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
          const Icon(
            Icons.error_outline,
            size: 48,
            color: Color(0xFFDC2626),
          ),
          const SizedBox(height: 16),
          Text(
            _errorMessage ?? 'dashboard_failed_to_load'.tr(),
            style: TextStyle(
              color: context.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadBlocks,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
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
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: context.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildBlockList() {
    if (_allBlocks.isEmpty) {
      return [
        const EmptyStateWidget(
          icon: Icons.grid_view_rounded,
          title: 'No Blocks Added',
          subtitle: 'Add paddocks or housing blocks to organise your animals by location.',
        ),
      ];
    }

    return _allBlocks.map((block) {
      final statusColor = _getStatusColor(block.status);
      final statusText = _getStatusText(block.status);
      final blockColor = _getBlockColor(block.id);

      return GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CowBlockDetailScreen(
                blockId: block.id,
                blockName: block.name,
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: blockColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    block.name.substring(0, 1).toUpperCase(),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: blockColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      block.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    Text(
                      '${block.count} cows • ${block.milk}L milk • ${block.type}',
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'dashboard_animals_in_block'.tr(args: ['${block.count}/${block.capacity}']),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF9CA3AF),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor, width: 1),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }
}

// Add Block Dialog
class AddBlockDialog extends StatelessWidget {
  final Function(ExtendedBlock) onBlockAdded;
  final VoidCallback onCancel;

  const AddBlockDialog(
      {Key? key, required this.onBlockAdded, required this.onCancel})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final _formKey = GlobalKey<FormState>();
    final TextEditingController _nameController = TextEditingController();
    final TextEditingController _descriptionController =
        TextEditingController();
    final TextEditingController _capacityController =
        TextEditingController(text: '50');
    String _selectedType = 'General';
    String _selectedStatus = 'available';

    final List<String> _blockTypes = [
      'General',
      'Milking Cows',
      'Dry / Pregnant',
      'Calves & Heifers',
      'Quarantine',
      'Bulls',
      'Sick Bay',
      'Maternity',
      'Weaning',
    ];

    final List<String> _statusTypes = ['available', 'optimal', 'full'];

    return StatefulBuilder(
      builder: (context, setState) {
        return Container(
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(20),
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'dashboard_add_block'.tr(),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: context.textSecondary),
                        onPressed: onCancel,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'dashboard_no_blocks_subtitle'.tr(),
                    style: TextStyle(
                      fontSize: 14,
                      color: context.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _nameController,
                          decoration: InputDecoration(
                            labelText: 'block_title'.tr(),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: context.borderColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  const BorderSide(color: Color(0xFF3B82F6)),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'add_cow_enter_tag'.tr();
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _descriptionController,
                          decoration: InputDecoration(
                            labelText: 'add_cow_notes'.tr(),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: context.borderColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  const BorderSide(color: Color(0xFF3B82F6)),
                            ),
                          ),
                          maxLines: 2,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          value: _selectedType,
                          decoration: InputDecoration(
                            labelText: 'add_cow_select_status'.tr(),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: context.borderColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  const BorderSide(color: Color(0xFF3B82F6)),
                            ),
                          ),
                          items: _blockTypes.map((type) {
                            return DropdownMenuItem(
                              value: type,
                              child: Text(type),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedType = value!;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _capacityController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'common_animals'.tr(),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: context.borderColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  const BorderSide(color: Color(0xFF3B82F6)),
                            ),
                            suffixText: 'common_animals'.tr(),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'entry_please_select_cow'.tr();
                            }
                            if (int.tryParse(value) == null) {
                              return 'common_error'.tr();
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          value: _selectedStatus,
                          decoration: InputDecoration(
                            labelText: 'add_cow_select_status'.tr(),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: context.borderColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  const BorderSide(color: Color(0xFF3B82F6)),
                            ),
                          ),
                          items: _statusTypes.map((status) {
                            return DropdownMenuItem(
                              value: status,
                              child: Text(status.toUpperCase()),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedStatus = value!;
                            });
                          },
                        ),
                        const SizedBox(height: 32),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: onCancel,
                                style: OutlinedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  side: BorderSide(
                                      color: context.borderColor),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: Text(
                                  'common_cancel'.tr(),
                                  style: TextStyle(
                                    color: context.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  if (_formKey.currentState!.validate()) {
                                    final newBlock = ExtendedBlock(
                                      name: _nameController.text,
                                      description:
                                          _descriptionController.text.isNotEmpty
                                              ? _descriptionController.text
                                              : null,
                                      type: _selectedType,
                                      capacity:
                                          int.parse(_capacityController.text),
                                      initialStatus: _selectedStatus,
                                    );

                                    onBlockAdded(newBlock);
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF10B981),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: Text(
                                  'block_add'.tr(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// Models (copied from your main block management screen)
enum BlockStatus { full, optimal, available }

class BlockData {
  final String id;
  final String name;
  final String type;
  final int count;
  final int capacity;
  final int milk;
  final BlockStatus status;
  final String lastMilking;

  const BlockData({
    required this.id,
    required this.name,
    required this.type,
    required this.count,
    required this.capacity,
    required this.milk,
    required this.status,
    required this.lastMilking,
  });
}
