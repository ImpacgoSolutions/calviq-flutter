import 'package:calviq/models/cow_model.dart';
import 'package:calviq/services/cow_api_service.dart';
import 'package:flutter/material.dart';
//import '../services/cow_api_service.dart';
//import '../models/cow_model.dart';

class CalfDetailScreen extends StatefulWidget {
  final String calfId;
  const CalfDetailScreen({Key? key, required this.calfId}) : super(key: key);

  @override
  State<CalfDetailScreen> createState() => _CalfDetailScreenState();
}

class _CalfDetailScreenState extends State<CalfDetailScreen> {
  CowData? _calf;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCalf();
  }

  Future<void> _loadCalf() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // You need to add a method in CowApiService: getCalfById(id)
      final calf = await CowApiService.getCalfById(widget.calfId);
      if (mounted) {
        setState(() {
          _calf = calf;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Failed to load calf details';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Calf Details')),
      body: RefreshIndicator(
        onRefresh: _loadCalf,
        color: const Color(0xFF166634),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: _loading
              ? const SizedBox(
                  height: 400,
                  child: Center(child: CircularProgressIndicator()),
                )
              : _error != null
                  ? SizedBox(
                      height: 400,
                      child: Center(child: Text(_error!)),
                    )
                  : _calf == null
                      ? const SizedBox(
                          height: 400,
                          child: Center(child: Text('No data')),
                        )
                      : Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _infoTile('Tag Number', _calf!.tagNumber),
                              _infoTile(
                                  'Serial Number', _calf!.serialNumber ?? '—'),
                              _infoTile('Breed', _calf!.breed),
                              _infoTile('Gender', _calf!.gender ?? '—'),
                              _infoTile(
                                'Birth Date',
                                _calf!.birthDate != null
                                    ? '${_calf!.birthDate!.day}/${_calf!.birthDate!.month}/${_calf!.birthDate!.year}'
                                    : '—',
                              ),
                              _infoTile(
                                  'Block',
                                  _calf!.blockId.isNotEmpty
                                      ? _calf!.blockName
                                      : 'Not assigned'),
                              _infoTile(
                                  'Parent Cow ID', _calf!.parentCowId ?? '—'),
                            ],
                          ),
                        ),
        ),
      ),
    );
  }

  Widget _infoTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
