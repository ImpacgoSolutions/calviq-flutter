import 'package:flutter/material.dart';
import 'package:calviq/services/lookup_service.dart';
import 'package:calviq/utils/app_theme.dart';

class CowTagAutocomplete extends StatefulWidget {
  final String? initialValue;
  final void Function(String tagNumber) onSelected;
  final String label;
  final bool required;
  /// Optional: called when user taps the QR scan icon. Should push
  /// [AnimalPickerScanner] and return the selected tag string, or null.
  final Future<String?> Function()? onQrScan;

  const CowTagAutocomplete({
    super.key,
    this.initialValue,
    required this.onSelected,
    this.label = 'Cow Tag',
    this.required = true,
    this.onQrScan,
  });

  @override
  State<CowTagAutocomplete> createState() => _CowTagAutocompleteState();
}

class _CowTagAutocompleteState extends State<CowTagAutocomplete> {
  // First 20 tags (shown for an empty field); typed text is searched on the
  // server (debounced). Stale responses are discarded by RawAutocomplete
  // itself (each keystroke gets a call id; older results never replace newer).
  List<Map<String,dynamic>> _options = [];
  bool _loaded = false;
  String _latestText = '';
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialValue != null) _controller.text = widget.initialValue!;
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    final tags = await LookupService.searchCowTags('');
    if (!mounted) return;
    setState(() {
      _options = tags;
      _loaded = true;
    });
  }

  Future<Iterable<Map<String, dynamic>>> _search(TextEditingValue value) async {
    final text = value.text.trim();
    _latestText = text;
    if (text.isEmpty) return _options;
    // debounce: only the last keystroke within 300 ms sends a request
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (text != _latestText) return const [];
    return LookupService.searchCowTags(text);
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
      optionsBuilder: _search,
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
            suffixIcon: !_loaded
                ? const SizedBox(
                    width: 20, height: 20,
                    child: Padding(
                      padding: EdgeInsets.all(10),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ))
                : widget.onQrScan != null
                    ? IconButton(
                        icon: const Icon(Icons.qr_code_scanner, size: 18, color: Color(0xFF2563EB)),
                        tooltip: 'Scan QR tag',
                        onPressed: () async {
                          final tag = await widget.onQrScan!();
                          if (tag != null) {
                            controller.text = tag;
                            widget.onSelected(tag);
                          }
                        },
                      )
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
                                Text(name, style: TextStyle(fontSize: 12, color: context.textSecondary)),
                            ],
                          ),
                        ),
                        if (status.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: status == 'active'
                                  ? context.successBorderColor
                                  : context.neutralBgColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                fontSize: 10,
                                color: status == 'active'
                                    ? const Color(0xFF16A34A)
                                    : context.textSecondary,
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
