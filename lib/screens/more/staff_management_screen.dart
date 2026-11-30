//lib/screens/more/staff_managment_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../models/staff_member.dart';
import '../../controllers/staff_controller.dart';
import 'add_staff_screen.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({super.key});

  @override
  State<StaffManagementScreen> createState() =>
      _StaffManagementScreenState();
}

class _StaffManagementScreenState
    extends State<StaffManagementScreen> {

  List<StaffMember> _staffMembers = [];

  bool _loading = true;

  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStaff();
  }

Future<void> _loadStaff() async {
  try {
    final data = await StaffController.getStaffMembers();
    setState(() {
      _staffMembers = data;
      _error = null;          // important!
    });
  } catch (e) {
    print("Staff load error: $e");
    setState(() {
      _error = "common_failed".tr();
    });
  } finally {
    setState(() {
      _loading = false;
    });
  }
}
  Color _statusColor(bool active) =>
      active ? const Color(0xFF10B981) : const Color(0xFFF59E0B);

  String _statusText(bool active) =>
      active ? "dashboard_active".tr() : "Inactive";

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: context.bgColor,

      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,

        leading: IconButton(
          icon: Icon(Icons.arrow_back,
              color: context.textPrimary),
          onPressed: () => context.pop(),
        ),

        title: Text(
          "staff_management".tr(),
          style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700),
        ),

        actions: [

          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () async {

              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AddStaffScreen(),
                ),
              );

              if (result == true) {
                _loadStaff();
              }
            },
          )
        ],
      ),

      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : _buildStaffList(),
    );
  }

  Widget _buildStaffList() {

    if (_staffMembers.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.people_outline_rounded,
        title: 'No Staff Members',
        subtitle: 'Add your farm team members to manage schedules, tasks, and payroll.',
      );
    }

    return RefreshIndicator(
      onRefresh: _loadStaff,
      color: const Color(0xFF166634),
      child: ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _staffMembers.length,
      itemBuilder: (_, i) {

        final member = _staffMembers[i];

        final color = _statusColor(member.isActive);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),

          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.neutralBgColor),
          ),

          child: ListTile(

            leading: CircleAvatar(
              backgroundColor:
                  context.purpleBgColor,
              child: Text(
                member.initials,
                style: const TextStyle(
                    color: Color(0xFF7C3AED)),
              ),
            ),

            title: Text(member.username),

            subtitle: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [

                Text(member.email),

                Text(
                  "Role: ${member.role}",
                  style: const TextStyle(
                      fontSize: 12),
                )
              ],
            ),

            trailing: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 6),

              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color),
              ),

              child: Text(
                _statusText(member.isActive),
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color),
              ),
            ),
          ),
        );
      },
    ),
    );
  }
}
