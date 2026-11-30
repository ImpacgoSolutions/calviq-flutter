// lib/widgets/animal_search_sheet.dart
//
// Bottom-sheet animal picker: cows (optionally followed by calves) loaded 30
// at a time and searched on the server (AnimalSearchSource), instead of a
// dropdown over the whole herd. Returns the picked row (mapped by the caller).
// Used by Daily Entry and Milk Logging.
import 'package:calviq/services/animal_search_source.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
class AnimalSearchSheet extends StatefulWidget {
  const AnimalSearchSheet({
    required this.includeCalves,
    required this.selectedId,
    required this.mapCow,
    required this.mapCalf,
    required this.displayName,
    this.cowEndpoint = '/cows',
    this.cowFilters = const {},
    this.excludeId,
  });

  final bool includeCalves;
  final String selectedId;
  final Map<String, dynamic> Function(Map<String, dynamic>) mapCow;
  final Map<String, dynamic> Function(Map<String, dynamic>) mapCalf;
  final String Function(Map<String, dynamic>) displayName;
  final String cowEndpoint;
  final Map<String, String> cowFilters;

  /// Hidden from the list (e.g. the cow being edited cannot be its own dam).
  final String? excludeId;

  @override
  State<AnimalSearchSheet> createState() => _AnimalSearchSheetState();
}

class _AnimalSearchSheetState extends State<AnimalSearchSheet> {
  late final AnimalSearchSource<Map<String, dynamic>> _source = AnimalSearchSource(
    mapCow: widget.mapCow,
    mapCalf: widget.includeCalves ? widget.mapCalf : null,
    cowEndpoint: widget.cowEndpoint,
    cowFilters: widget.cowFilters,
  );
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _source.start();
  }

  @override
  void dispose() {
    _source.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (context, sc) => ListenableBuilder(
        listenable: _source,
        builder: (context, _) {
          final items = widget.excludeId == null
              ? _source.results
              : _source.results.where((a) => a['id']?.toString() != widget.excludeId).toList();
          return Column(
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 8, bottom: 12),
                  decoration: BoxDecoration(
                      color: context.borderColor, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: false,
                  onChanged: _source.search,
                  decoration: InputDecoration(
                    hintText: 'entry_select_animal_placeholder'.tr(),
                    prefixIcon: const Icon(Icons.search, size: 20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _source.isLoading && items.isEmpty
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFF15803D)))
                    : items.isEmpty
                        ? Center(
                            child: Text(
                              _source.hasError ? 'auth_network_error'.tr() : 'entry_select_animal_placeholder'.tr(),
                              style: TextStyle(color: context.textSecondary),
                            ),
                          )
                        : NotificationListener<ScrollNotification>(
                            onNotification: _source.onScroll,
                            child: ListView.builder(
                              controller: sc,
                              itemCount: items.length + (_source.hasMore ? 1 : 0),
                              itemBuilder: (context, i) {
                                if (i >= items.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                  );
                                }
                                final a = items[i];
                                final selected = a['id'] == widget.selectedId;
                                return ListTile(
                                  leading: Icon(
                                    a['isCalf'] == true ? Icons.child_care : Icons.agriculture,
                                    color: const Color(0xFF15803D),
                                  ),
                                  title: Text(widget.displayName(a),
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w500)),
                                  trailing: selected
                                      ? const Icon(Icons.check_circle, color: Color(0xFF15803D))
                                      : null,
                                  onTap: () => Navigator.of(context).pop(a),
                                );
                              },
                            ),
                          ),
              ),
            ],
          );
        },
      ),
    );
  }
}
