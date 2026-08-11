//lib/screens/more/staff_managment_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../utils/constants.dart';
import '../../models/staff_member.dart';
import '../../controllers/staff_controller.dart';
import 'add_staff_screen.dart';
 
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
      _error = "Failed to load staff";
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
      active ? "Active" : "Inactive";
 
  @override
  Widget build(BuildContext context) {
 
    return Scaffold(
      backgroundColor: AppColors.background,
 
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
 
        leading: IconButton(
          icon: const Icon(Icons.arrow_back,
              color: Color(0xFF1E293B)),
          onPressed: () => context.pop(),
        ),
 
        title: const Text(
          "User Management",
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700),
        ),
 
        actions: [
 
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadStaff,
          ),
 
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
      return const Center(
        child: Text("No Staff Members"),
      );
    }
 
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _staffMembers.length,
      itemBuilder: (_, i) {
 
        final member = _staffMembers[i];
 
        final color = _statusColor(member.isActive);
 
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
 
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFF3F4F6)),
          ),
 
          child: ListTile(
 
            leading: CircleAvatar(
              backgroundColor:
                  const Color(0xFFEDE9FE),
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
    );
  }
}
 