import 'package:flutter/material.dart';
import 'package:calviq/services/lookup_service.dart';

class StaffDropdown extends StatefulWidget {
  final String? initialValue;
  final void Function(String name) onChanged;
  final String label;
  final bool includeNoneOption;

  const StaffDropdown({
    super.key,
    this.initialValue,
    required this.onChanged,
    this.label = 'Staff Member',
    this.includeNoneOption = true,
  });

  @override
  State<StaffDropdown> createState() => _StaffDropdownState();
}

class _StaffDropdownState extends State<StaffDropdown> {
  List<Map<String,dynamic>> _staff = [];
  String? _selected;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialValue;
    _load();
  }

  Future<void> _load() async {
    final list = await LookupService.getStaffList();
    if (!mounted) return;
    setState(() {
      _staff = list;
      _loading = false;
      // If initialValue is set and it's a valid staff name, keep it
      // If not in the list, keep as free text (handled by controller fallback)
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return TextField(
        enabled: false,
        decoration: InputDecoration(
          labelText: widget.label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          suffixIcon: const SizedBox(
            width: 20, height: 20,
            child: Padding(
              padding: EdgeInsets.all(10),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    }

    final items = <DropdownMenuItem<String>>[];
    if (widget.includeNoneOption) {
      items.add(const DropdownMenuItem(value: '', child: Text('— None —')));
    }
    for (final s in _staff) {
      final name = s['name']?.toString() ?? '';
      final role = s['role']?.toString() ?? '';
      items.add(DropdownMenuItem(
        value: name,
        child: Text('$name${role.isNotEmpty ? " ($role)" : ""}',
            overflow: TextOverflow.ellipsis),
      ));
    }

    // Ensure selected value is in the list
    final validSelected = items.any((i) => i.value == _selected) ? _selected : '';

    return DropdownButtonFormField<String>(
      value: validSelected,
      decoration: InputDecoration(
        labelText: widget.label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      isExpanded: true,
      items: items,
      onChanged: (v) {
        setState(() => _selected = v ?? '');
        widget.onChanged(v ?? '');
      },
    );
  }
}
