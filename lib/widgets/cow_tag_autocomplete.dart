import 'package:flutter/material.dart';
import 'package:dfms/services/lookup_service.dart';

class CowTagAutocomplete extends StatefulWidget {
  final String? initialValue;
  final void Function(String tagNumber) onSelected;
  final String label;
  final bool required;

  const CowTagAutocomplete({
    super.key,
    this.initialValue,
    required this.onSelected,
    this.label = 'Cow Tag',
    this.required = true,
  });

  @override
  State<CowTagAutocomplete> createState() => _CowTagAutocompleteState();
}

class _CowTagAutocompleteState extends State<CowTagAutocomplete> {
  List<Map<String,dynamic>> _options = [];
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialValue != null) _controller.text = widget.initialValue!;
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    final tags = await LookupService.getCowTags();
    if (!mounted) return;
    setState(() => _options = tags);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Autocomplete<Map<String,dynamic>>(
      initialValue: widget.initialValue != null
          ? TextEditingValue(text: widget.initialValue!)
          : null,
      optionsBuilder: (TextEditingValue value) {
        if (value.text.isEmpty) return _options.take(20);
        final query = value.text.toLowerCase();
        return _options.where((c) {
          final tag = (c['tag_number'] ?? '').toString().toLowerCase();
          final name = (c['name'] ?? '').toString().toLowerCase();
          return tag.contains(query) || name.contains(query);
        });
      },
      displayStringForOption: (option) => option['tag_number']?.toString() ?? '',
      onSelected: (option) {
        widget.onSelected(option['tag_number']?.toString() ?? '');
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmit) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          onSubmitted: (_) => onSubmit(),
          decoration: InputDecoration(
            labelText: widget.required ? '${widget.label} *' : widget.label,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            suffixIcon: _options.isEmpty
                ? const SizedBox(
                    width: 20, height: 20,
                    child: Padding(
                      padding: EdgeInsets.all(10),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ))
                : const Icon(Icons.arrow_drop_down, size: 20),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200, maxWidth: 320),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (_, i) {
                  final opt = options.elementAt(i);
                  final tag = opt['tag_number']?.toString() ?? '';
                  final name = opt['name']?.toString() ?? '';
                  final status = opt['status']?.toString() ?? '';
                  return InkWell(
                    onTap: () => onSelected(opt),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(tag, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                              if (name.isNotEmpty)
                                Text(name, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                            ],
                          ),
                        ),
                        if (status.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: status == 'active'
                                  ? const Color(0xFFDCFCE7)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                fontSize: 10,
                                color: status == 'active'
                                    ? const Color(0xFF16A34A)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
