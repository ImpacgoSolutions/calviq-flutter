// lib/widgets/parent_cow_picker_field.dart
//
// Dam (mother) picker for the Add/Edit Cow and Add/Edit Calf forms. It looks
// like the old dropdown field but opens the shared AnimalSearchSheet, which
// loads adult cows (/cows/adults) 30 at a time with server search, instead of
// downloading every adult cow of the farm when the form opens.
import 'package:calviq/services/auth/api_client.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/widgets/animal_search_sheet.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class ParentCowPickerField extends StatefulWidget {
  const ParentCowPickerField({
    super.key,
    required this.selectedId,
    required this.onChanged,
    this.excludeId,
    this.fontSize = 14,
    this.loadTag,
  });

  final String? selectedId;
  final ValueChanged<String?> onChanged;

  /// The cow being edited (cannot be its own dam).
  final String? excludeId;
  final double fontSize;

  /// Resolves the tag of an already-selected cow (edit mode). Injectable for tests.
  final Future<String?> Function(String id)? loadTag;

  @override
  State<ParentCowPickerField> createState() => _ParentCowPickerFieldState();
}

class _ParentCowPickerFieldState extends State<ParentCowPickerField> {
  String? _tag;
  String? _tagFor;

  @override
  void initState() {
    super.initState();
    _resolveTag();
  }

  @override
  void didUpdateWidget(covariant ParentCowPickerField old) {
    super.didUpdateWidget(old);
    if (widget.selectedId != old.selectedId) _resolveTag();
  }

  static Future<String?> _fetchTag(String id) async {
    final r = await ApiClient.get('/cows/$id');
    final m = r is Map ? (r['data'] is Map ? r['data'] as Map : r) : null;
    return m?['tag_number']?.toString();
  }

  Future<void> _resolveTag() async {
    final id = widget.selectedId;
    if (id == null || id.isEmpty) {
      setState(() { _tag = null; _tagFor = null; });
      return;
    }
    if (_tagFor == id && _tag != null) return;
    _tagFor = id;
    try {
      final tag = await (widget.loadTag ?? _fetchTag)(id);
      if (mounted && _tagFor == id) setState(() => _tag = tag);
    } catch (_) {/* label falls back below */}
  }

  Future<void> _open() async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => AnimalSearchSheet(
        includeCalves: false,
        cowEndpoint: '/cows/adults',
        excludeId: widget.excludeId,
        selectedId: widget.selectedId ?? '',
        mapCow: (r) => {'id': r['id']?.toString() ?? '', 'tag_number': r['tag_number']?.toString() ?? '', 'breed': r['breed']},
        mapCalf: (r) => r,
        displayName: (a) {
          final tag = a['tag_number']?.toString() ?? '';
          final breed = a['breed']?.toString() ?? '';
          return breed.isEmpty ? tag : '$tag · $breed';
        },
      ),
    );
    if (picked == null) return;
    final id = picked['id']?.toString() ?? '';
    if (id.isEmpty) return;
    setState(() { _tag = picked['tag_number']?.toString(); _tagFor = id; });
    widget.onChanged(id);
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = widget.selectedId != null && widget.selectedId!.isNotEmpty;
    final label = !hasValue ? null : (_tag ?? '…');
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _open,
      child: InputDecorator(
        isEmpty: !hasValue,
        decoration: InputDecoration(
          hintText: 'add_calf_select_mother'.tr(),
          hintStyle: TextStyle(fontSize: widget.fontSize, color: const Color(0xFF94A3B8)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.borderColor)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.borderColor)),
          fillColor: context.inputFillColor,
          filled: true,
          suffixIcon: hasValue
              ? IconButton(
                  tooltip: 'common_no'.tr(),
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () {
                    setState(() { _tag = null; _tagFor = null; });
                    widget.onChanged(null);
                  },
                )
              : const Icon(Icons.search, size: 20),
        ),
        child: label == null ? null : Text(label, style: TextStyle(fontSize: widget.fontSize)),
      ),
    );
  }
}
