import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/auth/api_client.dart';
import '../../utils/constants.dart';
import '../../widgets/offline_banner.dart';

class QuickEventScreen extends StatefulWidget {
  const QuickEventScreen({super.key});

  @override
  State<QuickEventScreen> createState() => _QuickEventScreenState();
}

class _QuickEventScreenState extends State<QuickEventScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _suggestions = [];
  bool _searching = false;
  Map<String, dynamic>? _selectedAnimal;
  String? _selectedType; // 'cow' | 'calf'

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _searchAnimal(String query) async {
    if (query.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    setState(() => _searching = true);
    try {
      final r = await ApiClient.get('${ApiConstants.cows}?tag=${query.trim()}');
      final cowList = r is List ? r : (r is Map ? (r['data'] as List? ?? []) : []);
      final results = cowList.take(8).map((c) {
        final m = c as Map;
        return {
          'id': m['cow_id']?.toString() ?? m['id']?.toString() ?? '',
          'tag': m['tag_number']?.toString() ?? '',
          'breed': m['breed']?.toString() ?? '',
          'type': 'cow',
        };
      }).where((c) => (c['id'] as String).isNotEmpty).toList();

      if (mounted) setState(() { _suggestions = results; _searching = false; });
    } catch (_) {
      if (mounted) setState(() { _suggestions = []; _searching = false; });
    }
  }

  void _selectAnimal(Map<String, dynamic> animal) {
    setState(() {
      _selectedAnimal = animal;
      _selectedType = animal['type'] as String?;
      _suggestions = [];
      _searchCtrl.text = animal['tag'] as String? ?? '';
    });
  }

  void _clearAnimal() {
    setState(() { _selectedAnimal = null; _selectedType = null; _searchCtrl.clear(); _suggestions = []; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF14532D),
        foregroundColor: Colors.white,
        title: const Text('Field Event Log', style: TextStyle(fontWeight: FontWeight.w700)),
        elevation: 0,
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Animal search
                  _buildAnimalSearch(),
                  const SizedBox(height: 20),

                  // Event grid
                  const Text('SELECT EVENT TYPE',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B), letterSpacing: 0.8)),
                  const SizedBox(height: 12),
                  _buildEventGrid(),

                  const SizedBox(height: 24),

                  // Scan tag shortcut
                  _buildScanCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimalSearch() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8)],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Animal (optional)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
          const SizedBox(height: 8),
          if (_selectedAnimal != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(children: [
                const Icon(Icons.pets, size: 18, color: Color(0xFF16A34A)),
                const SizedBox(width: 8),
                Expanded(child: Text(
                  '${_selectedAnimal!['tag']}  ${_selectedAnimal!['breed'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF14532D)),
                )),
                GestureDetector(onTap: _clearAnimal,
                    child: const Icon(Icons.close, size: 18, color: Color(0xFF16A34A))),
              ]),
            )
          else
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by tag number...',
                hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                prefixIcon: _searching
                    ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 16, height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2)))
                    : const Icon(Icons.search, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(icon: const Icon(Icons.clear, size: 18), onPressed: _clearAnimal)
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade300)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade300)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFF16A34A))),
              ),
              onChanged: _searchAnimal,
            ),
          if (_suggestions.isNotEmpty) ...[
            const SizedBox(height: 4),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade200),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _suggestions.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100),
                itemBuilder: (_, i) {
                  final a = _suggestions[i];
                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(radius: 16,
                        backgroundColor: const Color(0xFFDCFCE7),
                        child: Text(a['type'] == 'cow' ? '🐄' : '🐣', style: const TextStyle(fontSize: 14))),
                    title: Text(a['tag'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: a['breed'] != null && (a['breed'] as String).isNotEmpty
                        ? Text(a['breed'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12)) : null,
                    onTap: () => _selectAnimal(a),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEventGrid() {
    final events = _eventItems();
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.35,
      children: events.map((e) => _EventCard(
        title: e['title'] as String,
        subtitle: e['subtitle'] as String,
        icon: e['icon'] as IconData,
        color: e['color'] as Color,
        bgColor: e['bgColor'] as Color,
        onTap: () => _navigate(e),
      )).toList(),
    );
  }

  List<Map<String, dynamic>> _eventItems() => [
    {
      'title': 'Log Milk',
      'subtitle': 'Record session yield',
      'icon': Icons.water_drop,
      'color': const Color(0xFF2563EB),
      'bgColor': const Color(0xFFDBEAFE),
      'route': '/log-milk',
    },
    {
      'title': 'Log Calving',
      'subtitle': 'New calf born',
      'icon': Icons.child_care,
      'color': const Color(0xFF16A34A),
      'bgColor': const Color(0xFFDCFCE7),
      'route': '/herd/calving',
    },
    {
      'title': 'Add Treatment',
      'subtitle': 'Medication or procedure',
      'icon': Icons.medical_services,
      'color': const Color(0xFFDC2626),
      'bgColor': const Color(0xFFFEE2E2),
      'route': '/health/add-treatment',
    },
    {
      'title': 'Vaccination',
      'subtitle': 'Record vaccine given',
      'icon': Icons.vaccines,
      'color': const Color(0xFF7C3AED),
      'bgColor': const Color(0xFFEDE9FE),
      'route': '/health/vaccination',
    },
    {
      'title': 'Report Issue',
      'subtitle': 'Injury, illness, concern',
      'icon': Icons.warning_amber_rounded,
      'color': const Color(0xFFD97706),
      'bgColor': const Color(0xFFFEF3C7),
      'route': '/health/report-issue',
    },
    {
      'title': 'Log Movement',
      'subtitle': 'Block or paddock change',
      'icon': Icons.swap_horiz,
      'color': const Color(0xFF0891B2),
      'bgColor': const Color(0xFFE0F2FE),
      'route': '/herd-dashboard',
    },
    {
      'title': 'Add Animal',
      'subtitle': 'Register cow or calf',
      'icon': Icons.add_circle_outline,
      'color': const Color(0xFF16A34A),
      'bgColor': const Color(0xFFDCFCE7),
      'route': '/add-cow',
    },
    {
      'title': 'Daily Entry',
      'subtitle': 'Feed & general records',
      'icon': Icons.edit_note,
      'color': const Color(0xFF64748B),
      'bgColor': const Color(0xFFF1F5F9),
      'route': '/entry',
    },
  ];

  void _navigate(Map<String, dynamic> event) {
    final route = event['route'] as String;
    final Map<String, dynamic>? extra = _selectedAnimal != null
        ? {'cowId': _selectedAnimal!['id'], 'tag': _selectedAnimal!['tag'], 'animalType': _selectedType}
        : null;
    context.push(route, extra: extra);
  }

  Widget _buildScanCard() {
    return GestureDetector(
      onTap: () => context.push('/more/qr-scanner'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF14532D),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.qr_code_scanner, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          const Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Scan EID Tag', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
              SizedBox(height: 2),
              Text('Point camera at ear tag to instantly pull up animal profile',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          )),
          const Icon(Icons.arrow_forward_ios, color: Colors.white54, size: 16),
        ]),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final VoidCallback onTap;

  const _EventCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade100),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 38, height: 38,
                decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 11, color: Colors.grey.shade500), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}
