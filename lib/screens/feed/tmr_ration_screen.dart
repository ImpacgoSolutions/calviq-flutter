import 'package:flutter/material.dart';
import '../../services/feed_nutrition_service.dart';

class TmrRationScreen extends StatefulWidget {
  const TmrRationScreen({super.key});

  @override
  State<TmrRationScreen> createState() => _TmrRationScreenState();
}

class _TmrRationScreenState extends State<TmrRationScreen> {
  List<Map<String, dynamic>> _recipes = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await FeedNutritionService.getRations();
    if (!mounted) return;
    setState(() { _recipes = r; _loading = false; });
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('TMR Ration Builder',
            style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        centerTitle: true,
        actions: [IconButton(icon: const Icon(Icons.refresh, color: Color(0xFF166634)), onPressed: _load)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showRationDialog(context),
        backgroundColor: const Color(0xFF166534),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text('New Recipe', style: TextStyle(color: Colors.white, fontSize: _rfs(13), fontWeight: FontWeight.w600)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF166534)))
          : _recipes.isEmpty
              ? _emptyState()
              : ListView(
                  padding: EdgeInsets.fromLTRB(hp, 16, hp, 100),
                  children: [
                    _infoBanner(),
                    const SizedBox(height: 16),
                    Text('YOUR RATION RECIPES (${_recipes.length})',
                        style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                            color: const Color(0xFF64748B), letterSpacing: 0.5)),
                    const SizedBox(height: 10),
                    ..._recipes.map((r) => _recipeCard(r)),
                  ],
                ),
    );
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.info_outline, color: Color(0xFF166534), size: 16),
        const SizedBox(width: 8),
        Expanded(child: Text(
          'A ration recipe is the daily meal plan for a group of cows. '
          'Tap a recipe to add ingredients and see the full nutritional breakdown.',
          style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF14532D), height: 1.4),
        )),
      ]),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(36)),
            child: const Icon(Icons.science_outlined, size: 36, color: Color(0xFF166534)),
          ),
          const SizedBox(height: 16),
          Text('No ration recipes yet',
              style: TextStyle(fontSize: _rfs(17), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
          const SizedBox(height: 10),
          Text('A ration recipe is the daily meal plan for your cows — what they eat, in what quantity, and its nutritional value.\n\nCreate your first recipe by tapping the button below.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: _rfs(13), color: const Color(0xFF64748B), height: 1.5)),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => _showRationDialog(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF166534),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.add),
            label: Text('Create First Recipe', style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
    );
  }

  Widget _recipeCard(Map<String, dynamic> r) {
    final totalKg = _n(r['total_ingredients_kg']);
    final costPerCow = _n(r['total_cost_per_cow']);
    final dm = _n(r['total_dm_pct']);
    final cp = _n(r['total_protein_pct']);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openRecipeDetail(r),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(20)),
                child: Text(r['target_group'] ?? 'All',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF166534))),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                onPressed: () => _deleteRation(r['id']),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ]),
            const SizedBox(height: 8),
            Text(r['name'] ?? '',
                style: TextStyle(fontSize: _rfs(16), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
            if (r['notes'] != null && r['notes'].toString().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(r['notes'], style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF64748B)),
                  maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            const Divider(height: 18),
            Row(children: [
              _statChip('Total', totalKg > 0 ? '${totalKg.toStringAsFixed(1)} kg' : '— kg', Icons.scale, 'Dry matter per day'),
              const SizedBox(width: 6),
              _statChip('DM%', dm > 0 ? '${dm.toStringAsFixed(1)}%' : '—', Icons.grain, 'Dry matter (target: 45–60%)'),
              const SizedBox(width: 6),
              _statChip('Protein', cp > 0 ? '${cp.toStringAsFixed(1)}%' : '—', Icons.biotech, 'Crude protein (target: 16–18%)'),
              const SizedBox(width: 6),
              _statChip('Cost/Cow', costPerCow > 0 ? '₹${costPerCow.toStringAsFixed(0)}' : '—', Icons.monetization_on, 'Daily feed cost per cow'),
            ]),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text('Tap to view & add ingredients',
                  style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF166534), fontWeight: FontWeight.w500)),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_forward_ios, size: 11, color: Color(0xFF166534)),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _statChip(String label, String value, IconData icon, String hint) {
    return Expanded(
      child: Tooltip(
        message: hint,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(8)),
          child: Column(children: [
            Icon(icon, size: 14, color: const Color(0xFF166534)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
            Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
          ]),
        ),
      ),
    );
  }

  Future<void> _openRecipeDetail(Map<String, dynamic> recipe) async {
    final detail = await FeedNutritionService.getRation(recipe['id']);
    if (!mounted) return;
    Navigator.push(context, MaterialPageRoute(
        builder: (_) => _RationDetailScreen(recipe: detail, onUpdated: _load)));
  }

  Future<void> _deleteRation(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Recipe'),
        content: const Text('This will permanently delete the recipe and all its ingredients. Continue?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete', style: TextStyle(color: Color(0xFFDC2626)))),
        ],
      ),
    ) ?? false;
    if (ok) { await FeedNutritionService.deleteRation(id); _load(); }
  }

  void _showRationDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    String group = 'Lactating';
    final notesCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) => AlertDialog(
        title: const Text('Create New Ration Recipe'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Recipe Name *',
                hintText: 'e.g. Lactating Cow Summer Mix',
                border: OutlineInputBorder(),
                helperText: 'Give it a meaningful name you will recognise',
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: group,
              decoration: const InputDecoration(
                labelText: 'Which cows is this for?',
                border: OutlineInputBorder(),
                helperText: 'Select the group of cows that will eat this ration',
              ),
              items: ['All', 'Lactating', 'Dry', 'Pregnant', 'Calves']
                  .map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
              onChanged: (v) => setSt(() => group = v!),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                hintText: 'e.g. Use during dry season, high-yielding cows',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              await FeedNutritionService.createRation({'name': nameCtrl.text.trim(), 'target_group': group, 'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim()});
              _load();
            },
            child: const Text('Create Recipe'),
          ),
        ],
      )),
    );
  }
}

// ─────────────────────────────────────────────
// Ration Detail Screen (inline)
// ─────────────────────────────────────────────
class _RationDetailScreen extends StatefulWidget {
  final Map<String, dynamic> recipe;
  final VoidCallback onUpdated;
  const _RationDetailScreen({required this.recipe, required this.onUpdated});
  @override
  State<_RationDetailScreen> createState() => _RationDetailScreenState();
}

class _RationDetailScreenState extends State<_RationDetailScreen> {
  late Map<String, dynamic> _recipe;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _recipe = widget.recipe;
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final r = await FeedNutritionService.getRation(_recipe['id']);
    if (!mounted) return;
    setState(() { _recipe = r; _loading = false; });
    widget.onUpdated();
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final ingredients = (_recipe['ingredients'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(_recipe['name'] ?? '',
            style: TextStyle(fontSize: _rfs(16), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        actions: [IconButton(icon: const Icon(Icons.refresh, color: Color(0xFF166534)), onPressed: _refresh)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addIngredientDialog(context),
        backgroundColor: const Color(0xFF166534),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text('Add Ingredient', style: TextStyle(color: Colors.white, fontSize: _rfs(13), fontWeight: FontWeight.w600)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF166534)))
          : SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(hp, 16, hp, 100),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Totals card
                _totalsCard(),
                const SizedBox(height: 20),
                // Ingredients
                Row(children: [
                  Text('INGREDIENTS (${ingredients.length})',
                      style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B), letterSpacing: 0.5)),
                ]),
                const SizedBox(height: 10),
                if (ingredients.isEmpty)
                  _noIngredientsCard()
                else
                  ...ingredients.map((ing) => _ingredientRow(ing)),
              ]),
            ),
    );
  }

  Widget _totalsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF14532D), Color(0xFF166534)],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.science, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text('Recipe Totals', style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w700, color: Colors.white)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
            child: Text(_recipe['target_group'] ?? 'All',
                style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 8, children: [
          _totalChip('DM %', '${_n(_recipe['total_dm_pct']).toStringAsFixed(1)}%', 'Dry Matter\n(target 45–60%)'),
          _totalChip('Energy', '${_n(_recipe['total_energy_mjme']).toStringAsFixed(1)} MJ', 'Metabolisable Energy\n(target 10–12 MJ/kg DM)'),
          _totalChip('Protein', '${_n(_recipe['total_protein_pct']).toStringAsFixed(1)}%', 'Crude Protein\n(target 16–18%)'),
          _totalChip('NDF', '${_n(_recipe['total_ndf_pct']).toStringAsFixed(1)}%', 'Neutral Detergent Fibre\n(target 35–45%)'),
          _totalChip('Cost/Cow', '₹${_n(_recipe['total_cost_per_cow']).toStringAsFixed(0)}/day', 'Daily feed cost per cow'),
        ]),
      ]),
    );
  }

  Widget _totalChip(String label, String value, String hint) {
    return Tooltip(
      message: hint,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
        child: Column(children: [
          Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.white70)),
        ]),
      ),
    );
  }

  Widget _noIngredientsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(children: [
        const Icon(Icons.add_circle_outline, size: 40, color: Color(0xFF94A3B8)),
        const SizedBox(height: 12),
        Text('No ingredients added yet',
            style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w600, color: const Color(0xFF1E293B))),
        const SizedBox(height: 6),
        Text('Add the feed items in this ration (e.g. maize silage, wheat straw, soybean meal, mineral mix). The app will calculate total nutrition automatically.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF64748B), height: 1.4)),
      ]),
    );
  }

  Widget _ingredientRow(Map<String, dynamic> ing) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.grass, color: Color(0xFF166534), size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ing['ingredient_name'] ?? '',
                  style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w600, color: const Color(0xFF1E293B))),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                _chip('${_n(ing['quantity_kg']).toStringAsFixed(1)} kg/cow/day', const Color(0xFF166534)),
                if (_n(ing['dm_pct']) > 0) _chip('DM ${_n(ing['dm_pct']).toStringAsFixed(0)}%', const Color(0xFF0891B2)),
                if (_n(ing['protein_pct']) > 0) _chip('CP ${_n(ing['protein_pct']).toStringAsFixed(0)}%', const Color(0xFF7C3AED)),
                if (_n(ing['cost_per_kg']) > 0) _chip('₹${_n(ing['cost_per_kg']).toStringAsFixed(1)}/kg', const Color(0xFFD97706)),
              ]),
            ]),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 18),
            onPressed: () => _deleteIngredient(ing['id']),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ]),
      ),
    );
  }

  Widget _chip(String t, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(t, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w500)));

  Future<void> _deleteIngredient(String id) async {
    await FeedNutritionService.deleteIngredient(id);
    _refresh();
  }

  void _addIngredientDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final dmCtrl = TextEditingController();
    final energyCtrl = TextEditingController();
    final cpCtrl = TextEditingController();
    final ndfCtrl = TextEditingController();
    final costCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Ingredient'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _tf(nameCtrl, 'Ingredient Name *',
                hint: 'e.g. Maize Silage, Wheat Straw, Soybean Meal'),
            const SizedBox(height: 10),
            _tf(qtyCtrl, 'Quantity (kg per cow per day) *',
                hint: 'How many kg does each cow get per day?', num: true),
            const Divider(height: 20),
            Text('Nutritional Values (optional — ask your feed supplier)',
                style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF64748B), fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _tf(dmCtrl, 'DM% (Dry Matter)',
                  hint: 'e.g. silage=30, straw=88', num: true)),
              const SizedBox(width: 8),
              Expanded(child: _tf(energyCtrl, 'Energy MJ/ME',
                  hint: 'e.g. maize=13, straw=7', num: true)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _tf(cpCtrl, 'Protein %',
                  hint: 'e.g. soybean=44, straw=4', num: true)),
              const SizedBox(width: 8),
              Expanded(child: _tf(ndfCtrl, 'NDF% (Fibre)',
                  hint: 'e.g. straw=75, maize=45', num: true)),
            ]),
            const SizedBox(height: 8),
            _tf(costCtrl, 'Cost per kg (₹)',
                hint: 'What you pay per kg for this ingredient', num: true),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty || qtyCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              await FeedNutritionService.addIngredient(_recipe['id'], {
                'ingredient_name': nameCtrl.text.trim(),
                'quantity_kg': double.tryParse(qtyCtrl.text) ?? 0,
                'dm_pct': double.tryParse(dmCtrl.text),
                'energy_mjme': double.tryParse(energyCtrl.text),
                'protein_pct': double.tryParse(cpCtrl.text),
                'ndf_pct': double.tryParse(ndfCtrl.text),
                'cost_per_kg': double.tryParse(costCtrl.text),
              });
              _refresh();
            },
            child: const Text('Add Ingredient'),
          ),
        ],
      ),
    );
  }

  Widget _tf(TextEditingController c, String label, {String? hint, bool num = false}) {
    return TextField(
      controller: c,
      keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }
}
