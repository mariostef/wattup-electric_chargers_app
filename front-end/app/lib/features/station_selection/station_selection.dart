// lib/features/station_selection/station_selection.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/points/charging_point.dart';
import '../../data/points/point_selection_store.dart';
import '../../data/points/points_repository_factory.dart';
import '../../data/points/points_refresh_store.dart';
import '../../app/config.dart';
import '../map/filters.dart';

class StationSelection extends StatefulWidget {
  const StationSelection({super.key});

  @override
  State<StationSelection> createState() => _StationSelectionState();
}

class _StationSelectionState extends State<StationSelection> {
  String query = '';
  List<ChargingPoint> _points = const [];
  bool _loading = false;
  String? _error;
  MapFilters filters = mapFiltersStore.value;
  bool _filtersInitialized = false;

  @override
  void initState() {
    super.initState();
    _loadPoints();
    PointsRefreshStore.tick.addListener(_onRefreshRequested);
  }

  @override
  void dispose() {
    PointsRefreshStore.tick.removeListener(_onRefreshRequested);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filtersInitialized) return;
    final extra = GoRouterState.of(context).extra;
    if (extra is Map<String, dynamic> && extra['filters'] is MapFilters) {
      filters = extra['filters'] as MapFilters;
      mapFiltersStore.value = filters;
      _loadPoints();
    }
    _filtersInitialized = true;
  }

  void _loadPoints() {
    final repo = buildPointsRepository();
    setState(() {
      _loading = true;
      _error = null;
    });
    repo
        .fetchPoints(status: filters.statusParam(), userId: AppConfig.userId)
        .then((list) {
          if (!mounted) return;
          setState(() {
            _points = list;
            _loading = false;
          });
        })
        .catchError((e) {
          if (!mounted) return;
          setState(() {
            _error = e.toString();
            _loading = false;
          });
        });
  }

  void _onRefreshRequested() {
    _loadPoints();
  }

  List<ChargingPoint> _applyFilters(List<ChargingPoint> points) {
    final statuses = filters.statusFilterList().toSet();
    return points.where((p) {
      if (p.cap < filters.minKw || p.cap > filters.maxKw) return false;
      if (filters.isPriceFilterActive) {
        final price = p.kwhPrice;
        if (price == null) return false;
        if (price < filters.minPrice || price > filters.maxPrice) return false;
      }
      if (statuses.isEmpty) return true;
      return statuses.contains(p.status);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final q = query.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Charger'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          // ✅ σωστό με τον νέο router: επιστρέφει εκεί που ήσουν (Map) χωρίς reset
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () async {
              final result = await showFilters(
                context,
                initial: filters,
              );
              if (!mounted) return;
              if (result != null) {
                setState(() => filters = result);
                mapFiltersStore.value = result;
                _loadPoints();
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search charger',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: const Color(0xFFF2F2F2),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (v) => setState(() => query = v),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Builder(
              builder: (context) {
                final filtered = _applyFilters(_points);
                final list = filtered.where((p) {
                  if (q.isEmpty) return true;
                  return p.pointId.toLowerCase().contains(q) ||
                      (p.stationName ?? '').toLowerCase().contains(q) ||
                      (p.stationAddress ?? '').toLowerCase().contains(q);
                }).toList();

                if (_loading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (_error != null) {
                  return Center(child: Text(_error!));
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final point = list[index];
                    return _StationTile(
                      point: point,
                      onTap: () {
                        PointSelectionStore.select(point);
                        context.go('/map');
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StationTile extends StatelessWidget {
  final ChargingPoint point;
  final VoidCallback onTap;

  const _StationTile({required this.point, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              blurRadius: 12,
              offset: Offset(0, 6),
              color: Color(0x14000000),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFEDEDED),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.ev_station),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    point.pointId,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if ((point.stationName ?? '').isNotEmpty)
                        point.stationName!,
                      if ((point.stationAddress ?? '').isNotEmpty)
                        point.stationAddress!,
                    ].join(' • '),
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${point.status} • ${point.cap} kW',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
