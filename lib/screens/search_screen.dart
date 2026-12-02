import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/mahfil_repository.dart';
import '../strings.dart';
import '../utils/bn_format.dart';
import '../widgets/common.dart';
import 'mahfil_detail_screen.dart';

/// "Khujun": search by name/place, district and a specific date.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _repo = MahfilRepository.instance;
  final _text = TextEditingController();
  List<District> _districts = const [];
  int? _districtId;
  DateTime? _date;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _repo.districts().then((d) {
      if (mounted) setState(() => _districts = d);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = today();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _search() {
    FocusScope.of(context).unfocus();
    setState(() => _query = _text.text.trim());
  }

  void _clear() {
    _text.clear();
    setState(() {
      _query = '';
      _districtId = null;
      _date = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(S.searchTitle),
        backgroundColor: brandGreen,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Column(
              children: [
                TextField(
                  controller: _text,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: S.searchHint,
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _search(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: DistrictDropdown(
                          districts: _districts,
                          value: _districtId,
                          onChanged: (v) => setState(() => _districtId = v),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48)),
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_month),
                        label: Text(
                          _date == null ? S.anyDate : formatDate(_date!),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    TextButton(onPressed: _clear, child: const Text(S.clear)),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _search,
                      icon: const Icon(Icons.search),
                      label: const Text(S.search),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: MahfilListView(
              filterKey: '$_districtId|$_query|$_date',
              load: () => _repo.list(
                districtId: _districtId,
                query: _query,
                from: _date,
                to: _date,
              ),
              onTap: (m) => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      MahfilDetailScreen(mahfilId: m.id, initial: m))),
            ),
          ),
        ],
      ),
    );
  }
}
