// lib/screens/health/report_issue_screen.dart
import '../../services/auth/api_client.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:calviq/services/animal_search_source.dart';
import 'package:calviq/models/cow_model.dart';
import '../../widgets/animal_picker_scanner.dart';
import 'package:calviq/utils/app_theme.dart';

class ReportIssueScreen extends StatefulWidget {
  const ReportIssueScreen({super.key});

  @override
  State<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends State<ReportIssueScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _issueNameController = TextEditingController();
  final _notesController = TextEditingController();
  final _treatmentController = TextEditingController();
  final _searchController = TextEditingController();

  String _selectedAnimal = ''; // Will store tag number (display)
  String _selectedAnimalId = ''; // Will store actual ID for API
  String _selectedIssueType = 'General Illness';
  String _selectedPriority = 'Medium';
  bool _immediateActionRequired = false;
  bool _submitting = false;
  bool _loadingAnimals = true;

  // Animals are searched on the server, 30 at a time (cows, then calves),
  // instead of downloading the whole herd and filtering on the device.
  late final AnimalSearchSource<CowData> _animals =
      AnimalSearchSource(mapCow: CowData.fromJson, mapCalf: _mapCalf);
  List<CowData> get _searchResults => _animals.results;
  bool _hasAnimals = false; // herd is not empty
  bool _selectedIsCalf = false;

  final List<String> _issueTypes = [
    'General Illness',
    'Injury',
    'Digestive Issues',
    'Respiratory Problems',
    'Skin Conditions',
    'Reproductive Issues',
    'Mastitis',
    'Lameness',
    'Nutritional Deficiency',
    'Metabolic Disorders',
    'Udder Problems',
    'Foot Problems',
    'Eye Issues',
    'Parasitic Infection',
    'Other'
  ];

  final List<String> _priorities = ['Low', 'Medium', 'High', 'Critical'];

  @override
  void initState() {
    super.initState();
    _loadAnimalsFromApi();
  }

  @override
  void dispose() {
    _animals.dispose();
    _searchController.dispose();
    _descriptionController.dispose();
    _issueNameController.dispose();
    _notesController.dispose();
    _treatmentController.dispose();
    super.dispose();
  }

  // Load both cows and calves from API
  Future<void> _loadAnimalsFromApi() async {
    try {
      setState(() {
        _loadingAnimals = true;
      });

      // First page of cows (then calves); more load as the list scrolls
      _animals.search('', immediate: true);
      await _animals.start();
      if (!mounted) return;
      setState(() {
        _hasAnimals = _animals.total > 0 || _animals.results.isNotEmpty;
        _loadingAnimals = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingAnimals = false);
    }
  }

  CowData _mapCalf(Map<String, dynamic> calf) => CowData(
                id: calf['id']?.toString() ?? '',
                tagNumber: calf['tag_number']?.toString() ?? 'N/A',
                breed: calf['breed']?.toString() ?? 'Calf',
                age: calf['age'] != null
                    ? int.tryParse(calf['age'].toString())
                    : null,
                lactationCount: 0,
                status: calf['status']?.toString() ?? 'Calf',
                blockId: calf['block_id']?.toString() ?? '',
              );


  void _openSearchBottomSheet() {
    _searchController.clear();
    _animals.search('', immediate: true);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                color: Colors.black.withOpacity(0.4),
                child: GestureDetector(
                  onTap: () {},
                  child: DraggableScrollableSheet(
                    initialChildSize: 0.9,
                    minChildSize: 0.5,
                    maxChildSize: 0.95,
                    builder: (context, scrollController) {
                      return ListenableBuilder(
                        listenable: _animals,
                        builder: (context, _) => Container(
                        decoration: BoxDecoration(
                          color: context.surfaceColor,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(20),
                            topRight: Radius.circular(20),
                          ),
                        ),
                        child: Column(
                          children: [
                            // Drag handle
                            Container(
                              width: 40,
                              height: 5,
                              margin: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: context.borderColor,
                                borderRadius: BorderRadius.circular(2.5),
                              ),
                            ),

                            // Header
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 10),
                              child: Row(
                                children: [
                                  Text(
                                    'Search Animal',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    icon: Icon(Icons.close,
                                        color: context.textSecondary),
                                    onPressed: () => Navigator.pop(context),
                                  ),
                                ],
                              ),
                            ),

                            // Search bar
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border:
                                      Border.all(color: Colors.grey.shade200),
                                ),
                                child: Row(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(left: 16),
                                      child: Icon(Icons.search,
                                          color: context.textSecondary),
                                    ),
                                    Expanded(
                                      child: TextField(
                                        controller: _searchController,
                                        autofocus: true,
                                        onChanged: (value) {
                                          // server-side search (tag, serial, breed)
                                          _animals.search(value);
                                          setState(() {});
                                        },
                                        decoration: InputDecoration(
                                          hintText:
                                              'Search by tag, breed, age, status...',
                                          border: InputBorder.none,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 16, vertical: 16),
                                          hintStyle: TextStyle(
                                              color: context.textSecondary),
                                          suffixIcon: _searchController
                                                  .text.isNotEmpty
                                              ? IconButton(
                                                  icon: Icon(Icons.clear,
                                                      size: 20,
                                                      color: context.textSecondary),
                                                  onPressed: () {
                                                    _searchController.clear();
                                                    _animals.search('', immediate: true);
                                                    setState(() {});
                                                  },
                                                )
                                              : null,
                                        ),
                                        style: const TextStyle(fontSize: 16),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Results count
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 8),
                              child: Row(
                                children: [
                                  Text(
                                    _searchController.text.isEmpty
                                        ? '${_animals.total} animals'
                                        : '${_animals.total} animals found',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: context.textSecondary,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (_searchController.text.isNotEmpty)
                                    GestureDetector(
                                      onTap: () {
                                        _searchController.clear();
                                        _animals.search('', immediate: true);
                                        setState(() {});
                                      },
                                      child: const Text(
                                        'Clear',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Color(0xFF2563EB),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),

                            // Divider
                            const Divider(height: 1, thickness: 1),

                            // Results list
                            Expanded(
                              child: _animals.isLoading && _searchResults.isEmpty
                                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
                                  : _searchResults.isEmpty && _animals.query.isEmpty
                                  ? _buildEmptyState()
                                  : _searchResults.isEmpty &&
                                          _searchController.text.isNotEmpty
                                      ? _buildNoResults(_searchController.text)
                                      : NotificationListener<ScrollNotification>(
                                          onNotification: _animals.onScroll,
                                          child: ListView.builder(
                                          controller: scrollController,
                                          padding:
                                              const EdgeInsets.only(bottom: 20),
                                          itemCount: _searchResults.length + (_animals.hasMore ? 1 : 0),
                                          itemBuilder: (context, index) {
                                            if (index >= _searchResults.length) {
                                              return const Padding(
                                                padding: EdgeInsets.all(16),
                                                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                              );
                                            }
                                            final animal =
                                                _searchResults[index];
                                            final isSelected =
                                                _selectedAnimal ==
                                                    animal.tagNumber;
                                            return _buildAnimalListItem(
                                                animal,
                                                isSelected,
                                                _searchController.text);
                                          },
                                        )),
                            ),
                          ],
                        ),
                      ));
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAnimalListItem(CowData animal, bool isSelected, String query) {
    // Helper function to highlight search text
    Widget _buildTextWithHighlight(String text, String query) {
      if (query.isEmpty || !text.toLowerCase().contains(query.toLowerCase())) {
        return Text(
          text,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: context.textPrimary,
          ),
        );
      }

      final lowerText = text.toLowerCase();
      final lowerQuery = query.toLowerCase();
      final index = lowerText.indexOf(lowerQuery);

      if (index == -1) {
        return Text(
          text,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: context.textPrimary,
          ),
        );
      }

      return RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: text.substring(0, index),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
            ),
            TextSpan(
              text: text.substring(index, index + query.length),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF2563EB),
                backgroundColor: context.infoBgColor,
              ),
            ),
            TextSpan(
              text: text.substring(index + query.length),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
            ),
          ],
        ),
      );
    }

    final statusColor = _getStatusColor(animal.status);
    final bool isCalf = animal.status.toLowerCase() == 'calf' ||
        animal.breed.toLowerCase() == 'calf';

    return Material(
      color: isSelected ? context.infoBgColor : Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedAnimal = animal.tagNumber;
            _selectedAnimalId = animal.id;
            _selectedIsCalf = isCalf;
          });
          Navigator.pop(context); // Close bottom sheet
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Selected: ${animal.tagNumber}${isCalf ? ' (Calf)' : ''}'),
              backgroundColor: const Color(0xFF10B981),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Colors.grey.shade100),
            ),
          ),
          child: Row(
            children: [
              // Animal icon
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF2563EB).withOpacity(0.1)
                      : statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isCalf ? Icons.egg : Icons.pets,
                  color: isSelected ? const Color(0xFF2563EB) : statusColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),

              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child:
                              _buildTextWithHighlight(animal.tagNumber, query),
                        ),
                        const SizedBox(width: 8),
                        if (isSelected)
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Selected',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF10B981),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        if (isCalf && !isSelected)
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: context.warningBgColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Calf',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFD97706),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${animal.breed} • ${animal.age ?? "N/A"} years',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Age: ${animal.age ?? "N/A"}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              animal.status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: statusColor,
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

              // Selection icon
              if (isSelected)
                const Icon(
                  Icons.check_circle,
                  color: Color(0xFF10B981),
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.pets,
            size: 64,
            color: context.borderColor,
          ),
          const SizedBox(height: 16),
          Text(
            'No animals available',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add cows or calves to the system first',
            style: TextStyle(
              fontSize: 14,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _loadAnimalsFromApi();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Refresh'),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults(String query) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: 64,
            color: context.borderColor,
          ),
          const SizedBox(height: 16),
          Text(
            'No results for "$query"',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try different search terms',
            style: TextStyle(
              fontSize: 14,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              _searchController.clear();
              _animals.search('', immediate: true);
              setState(() {});
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Show All Animals'),
          ),
        ],
      ),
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
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Report Health Issue',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.qr_code_scanner, color: context.textPrimary),
            onPressed: _scanAnimalQR,
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Animal Selection Card
              _buildAnimalSelectionCard(),
              const SizedBox(height: 20),

              // Issue Type Card
              _buildIssueTypeCard(),
              const SizedBox(height: 20),

              // Issue Name/Description Card
              _buildIssueNameCard(),
              const SizedBox(height: 20),

              // Notes Card
              _buildNotesCard(),
              const SizedBox(height: 20),

              // Treatment Given Card
              _buildTreatmentCard(),
              const SizedBox(height: 20),

              // Priority Selector
              _buildPrioritySelector(),
              const SizedBox(height: 20),

              // Immediate Action Required
              _buildImmediateActionCard(),
              const SizedBox(height: 20),

              // Description (General)
              _buildDescriptionCard(),
              const SizedBox(height: 24),

              // Submit Button
              SizedBox(
                height: 50,
                child: _submitting
                    ? Center(
                        child: CircularProgressIndicator(
                          color: const Color(0xFFDC2626),
                        ),
                      )
                    : ElevatedButton(
                        onPressed: _submitReport,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'SUBMIT HEALTH REPORT',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnimalSelectionCard() {
    final bool isCalfSelected = _selectedIsCalf;
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: context.borderColor)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.errorBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.pets,
                    size: 20,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Affected Animal',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary,
                        ),
                      ),
                      if (_selectedAnimal.isNotEmpty)
                        Text(
                          _selectedAnimal + (isCalfSelected ? ' (Calf)' : ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            color: context.textPrimary,
                          ),
                        ),
                      if (_selectedAnimal.isEmpty)
                        Text(
                          'No animal selected',
                          style: TextStyle(
                            fontSize: 14,
                            color: context.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (_selectedAnimal.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close,
                        size: 20, color: Color(0xFFEF4444)),
                    onPressed: () {
                      setState(() {
                        _selectedAnimal = '';
                        _selectedAnimalId = '';
                      });
                    },
                  ),
              ],
            ),
          ),

          // Search Section
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Search Bar
                GestureDetector(
                  onTap: _openSearchBottomSheet,
                  child: Container(
                    decoration: BoxDecoration(
                      color: context.inputFillColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 16),
                          child: Icon(Icons.search,
                              color: context.textSecondary, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              _selectedAnimal.isEmpty
                                  ? 'Tap to search and select an animal...'
                                  : _selectedAnimal,
                              style: TextStyle(
                                fontSize: 14,
                                color: _selectedAnimal.isEmpty
                                    ? context.textSecondary
                                    : context.textPrimary,
                                fontWeight: _selectedAnimal.isEmpty
                                    ? FontWeight.normal
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        if (_loadingAnimals)
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: const Color(0xFFDC2626),
                              ),
                            ),
                          )
                        else if (!_loadingAnimals && _selectedAnimal.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: Icon(
                              Icons.arrow_drop_down,
                              size: 24,
                              color: context.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Selected Animal Display
                if (_selectedAnimal.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.successBgColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFD1FAE5)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.check_circle,
                            size: 24,
                            color: Color(0xFF10B981),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      _selectedAnimal,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: context.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (isCalfSelected)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: context.warningBgColor,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'Calf',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFFD97706),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: context.errorBgColor,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'Cow',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFFDC2626),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Ready to report issue',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close,
                              size: 20, color: Color(0xFFEF4444)),
                          onPressed: () {
                            setState(() {
                              _selectedAnimal = '';
                              _selectedAnimalId = '';
                            });
                          },
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                  ),
                ],

                // Empty state
                if (_selectedAnimal.isEmpty &&
                    !_loadingAnimals &&
                    _hasAnimals) ...[
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _openSearchBottomSheet,
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: context.bgColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.borderColor),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.pets_outlined,
                            size: 40,
                            color: context.textSecondary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Select an Animal',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: context.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap above to search and select a cow or calf for reporting',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIssueTypeCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: context.borderColor)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.errorBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.warning,
                    size: 20,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Issue Type',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: DropdownButtonFormField<String>(
              value: _selectedIssueType,
              decoration: InputDecoration(
                hintText: 'Select issue type',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: context.borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFDC2626)),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              items: _issueTypes.map((type) {
                return DropdownMenuItem(
                  value: type,
                  child: Text(type),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedIssueType = value!;
                });
              },
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please select an issue type';
                }
                return null;
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIssueNameCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: context.borderColor)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.errorBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.description,
                    size: 20,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Issue Name / Description',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextFormField(
              controller: _issueNameController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'e.g., Mastitis in left udder, Lameness in right leg',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: context.borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFDC2626)),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please describe the issue';
                }
                return null;
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: context.borderColor)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.errorBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.note,
                    size: 20,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Additional Notes',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextFormField(
              controller: _notesController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Any additional observations, history, or context...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: context.borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFDC2626)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTreatmentCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: context.borderColor)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.errorBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.medical_services,
                    size: 20,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Treatment Given (If any)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextFormField(
              controller: _treatmentController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText:
                    'e.g., Antibiotics, First aid, Pain relief medication',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: context.borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFDC2626)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrioritySelector() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.errorBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.flag,
                      size: 20, color: Color(0xFFDC2626)),
                ),
                const SizedBox(width: 12),
                Text(
                  'Priority Level',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _priorities.map((priority) {
                final bool isSelected = _selectedPriority == priority;
                final Color color = _getPriorityColor(priority);
                return ChoiceChip(
                  label: Text(priority),
                  selected: isSelected,
                  onSelected: (selected) {
                    setState(() => _selectedPriority = priority);
                  },
                  backgroundColor: color.withOpacity(0.1),
                  selectedColor: color,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : color,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: color),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImmediateActionCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: context.errorBgColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.emergency,
                  size: 20, color: Color(0xFFDC2626)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Immediate Action Required',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  Text(
                    'Requires urgent veterinary attention',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: _immediateActionRequired,
              onChanged: (value) {
                setState(() {
                  _immediateActionRequired = value;
                });
              },
              activeColor: const Color(0xFFDC2626),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDescriptionCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: context.borderColor)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.errorBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.description,
                    size: 20,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Detailed Description',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextFormField(
              controller: _descriptionController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText:
                    'Provide detailed symptoms, observations, timeline, and impact...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: context.borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFDC2626)),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please provide a detailed description';
                }
                return null;
              },
            ),
          ),
        ],
      ),
    );
  }

  Color _getPriorityColor(String priority) {
    switch (priority) {
      case 'Low':
        return const Color(0xFF10B981);
      case 'Medium':
        return const Color(0xFFF59E0B);
      case 'High':
        return const Color(0xFFEF4444);
      case 'Critical':
        return const Color(0xFF7C2AED);
      default:
        return context.textSecondary;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'lactating':
        return const Color(0xFF16A34A);
      case 'pregnant':
        return const Color(0xFF8B5CF6);
      case 'dry':
        return const Color(0xFFF59E0B);
      case 'calf':
        return const Color(0xFF3B82F6);
      case 'sick':
        return const Color(0xFFDC2626);
      default:
        return context.textSecondary;
    }
  }

  Future<void> _scanAnimalQR() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()),
    );
    if (result == null || !mounted) return;
    setState(() {
      _selectedAnimal = result['tag_number'] ?? '';
      _selectedAnimalId = result['id'] ?? '';
      _selectedIsCalf = result['is_calf'] == true;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Scanned: ${result['tag_number']}'),
      backgroundColor: const Color(0xFF16A34A),
    ));
  }

  Future<void> _submitReport() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedAnimal.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select an animal first'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
        return;
      }

      setState(() {
        _submitting = true;
      });

      try {
        final reportData = {
          'cowTag': _selectedAnimal,
          'animalId': _selectedAnimalId, // include actual ID
          'issueType': _selectedIssueType,
          'issueName': _issueNameController.text,
          'notes':
              _notesController.text.isNotEmpty ? _notesController.text : null,
          'treatmentGiven': _treatmentController.text.isNotEmpty
              ? _treatmentController.text
              : null,
          'priority': _selectedPriority,
          'immediateAction': _immediateActionRequired,
          'description': _descriptionController.text,
        };

        final response = await ApiClient.post(
          "/healthissue",
          reportData,
        );

        setState(() {
          _submitting = false;
        });

        if (response != null) {
          await _showSuccessDialog(response);
          _clearForm();
        }
      } catch (e) {
        setState(() {
          _submitting = false;
        });

        _showErrorDialog("Network error: $e");
      }
    }
  }

  Future<void> _showSuccessDialog(Map<String, dynamic> responseData) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: context.surfaceColor,
        surfaceTintColor: context.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: context.successBorderColor,
                borderRadius: BorderRadius.circular(35),
              ),
              child: const Icon(
                Icons.check,
                color: Color(0xFF16A34A),
                size: 36,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Report Submitted Successfully!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Health issue for $_selectedAnimal has been reported.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Priority: $_selectedPriority',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _getPriorityColor(_selectedPriority),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Issue Type: $_selectedIssueType',
              style: TextStyle(
                fontSize: 12,
                color: context.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              final messenger = ScaffoldMessenger.of(context);
              Navigator.pop(context); // Close dialog
              context.pop(); // Go back to previous screen
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                      'Health report for $_selectedAnimal submitted successfully'),
                  backgroundColor: const Color(0xFF10B981),
                  duration: const Duration(seconds: 3),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              minimumSize: const Size(double.infinity, 48),
            ),
            child: const Text(
              'OK',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String errorMessage) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.surfaceColor,
        surfaceTintColor: context.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: context.errorBgColor,
                borderRadius: BorderRadius.circular(35),
              ),
              child: const Icon(
                Icons.error,
                color: Color(0xFFDC2626),
                size: 36,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Submission Failed',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              errorMessage.length > 100
                  ? '${errorMessage.substring(0, 100)}...'
                  : errorMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: context.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: context.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _submitReport(); // Retry
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3B82F6),
            ),
            child: const Text(
              'Retry',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _clearForm() {
    _formKey.currentState?.reset();
    setState(() {
      _selectedAnimal = '';
      _selectedAnimalId = '';
      _selectedIssueType = 'General Illness';
      _selectedPriority = 'Medium';
      _immediateActionRequired = false;
    });
    _issueNameController.clear();
    _notesController.clear();
    _treatmentController.clear();
    _descriptionController.clear();
    _searchController.clear();
    _animals.search('', immediate: true);
  }
}
