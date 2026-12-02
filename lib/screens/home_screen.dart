import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/mahfil_repository.dart';
import '../strings.dart';
import '../utils/bn_format.dart';
import '../widgets/common.dart';
import 'mahfil_detail_screen.dart';

enum DateFilter { all, today, week, month }

/// Classified-app style list: green header with search + district,
/// filter chips, then listing cards.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repo = MahfilRepository.instance;
  final _searchCtrl = TextEditingController();
  List<District> _districts = const [];
  int? _districtId;
  String _query = '';
  DateFilter _filter = DateFilter.all;

  @override
  void initState() {
    super.initState();
    _repo.districts().then((d) {
      if (mounted) setState(() => _districts = d);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<List<Mahfil>> _load() {
    DateTime? from;
    DateTime? to;
    final now = today();
    switch (_filter) {
      case DateFilter.all:
        break;
      case DateFilter.today:
        from = now;
        to = now;
      case DateFilter.week:
        final r = weekRange(now);
        from = r.start;
        to = r.end;
      case DateFilter.month:
        final r = monthRange(now);
        from = r.start;
        to = r.end;
    }
    return _repo.list(
        districtId: _districtId, query: _query, from: from, to: to);
  }

  void _openDetail(Mahfil m) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => MahfilDetailScreen(mahfilId: m.id, initial: m)));

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _header(context),
        _chips(),
        Expanded(
          child: MahfilListView(
            load: _load,
            filterKey: '$_districtId|$_query|$_filter',
            onTap: _openDetail,
          ),
        ),
      ],
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      color: brandGreen,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: _whiteBox(
                  TextField(
                    controller: _searchCtrl,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: S.searchHint,
                      border: InputBorder.none,
                      isDense: true,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                    onSubmitted: (v) => setState(() => _query = v.trim()),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _whiteBox(
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: DistrictDropdown(
                      districts: _districts,
                      value: _districtId,
                      onChanged: (v) => setState(() => _districtId = v),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _whiteBox(Widget child) => Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        child: child,
      );

  Widget _chips() {
    const labels = {
      DateFilter.all: S.chipAll,
      DateFilter.today: S.chipToday,
      DateFilter.week: S.chipWeek,
      DateFilter.month: S.chipMonth,
    };
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (final f in DateFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(labels[f]!),
                selected: _filter == f,
                selectedColor: brandGreen.withValues(alpha: 0.15),
                onSelected: (_) => setState(() => _filter = f),
              ),
            ),
        ],
      ),
    );
  }
}
