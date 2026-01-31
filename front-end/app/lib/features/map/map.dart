import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../app/config.dart';
import '../../data/bookings/booking_api_factory.dart';
import '../../data/bookings/booking_models.dart';
import '../../data/points/charging_point.dart';
import '../../data/points/points_repository_factory.dart';
import '../../data/points/point_selection_store.dart';
import '../../data/points/points_refresh_store.dart';
import '../../data/mock_stations.dart';
import 'filters.dart';
import 'map_controller.dart' as points;

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  MapFilters filters = mapFiltersStore.value;
  late final VoidCallback _filtersListener;

  final MapController mapController = MapController();
  late final points.MapController pointsController;
  late final ValueNotifier<ChargingPoint?> _selectedPoint;
  String? _selectedPointId;
  bool _sheetOpen = false;
  Timer? _pollTimer;

  LatLng? _myLatLng;
  double? _accuracyMeters;

  StreamSubscription<Position>? _posSub;
  bool _centeredOnce = false;

  @override
  void initState() {
    super.initState();
    _startLiveLocation();
    _filtersListener = () {
      if (!mounted) return;
      setState(() => filters = mapFiltersStore.value);
      _loadPoints();
    };
    mapFiltersStore.addListener(_filtersListener);
    pointsController = points.MapController(buildPointsRepository());
    pointsController.addListener(_onPointsChanged);
    _selectedPoint = PointSelectionStore.selected;
    _selectedPoint.addListener(_onSelectedPoint);
    PointsRefreshStore.tick.addListener(_onRefreshRequested);
    _loadPoints();
    _pollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted) return;
      _loadPoints();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _onSelectedPoint());
  }

  @override
  void dispose() {
    _posSub?.cancel();
    mapFiltersStore.removeListener(_filtersListener);
    pointsController.removeListener(_onPointsChanged);
    _selectedPoint.removeListener(_onSelectedPoint);
    PointsRefreshStore.tick.removeListener(_onRefreshRequested);
    _pollTimer?.cancel();
    super.dispose();
  }

  void _onPointsChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onSelectedPoint() {
    final point = _selectedPoint.value;
    if (point == null) return;
    final latest = _findPointById(point.pointId) ?? point;
    setState(() => _selectedPointId = latest.pointId);
    mapController.move(LatLng(latest.lat, latest.lon), 15);
    if (_sheetOpen) return;
    _sheetOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _openChargerSheet(
        context,
        latest,
        distanceKm: _distanceKmForPoint(_myLatLng, point),
      );
      if (!mounted) return;
      _sheetOpen = false;
      PointSelectionStore.clear();
    });
  }

  ChargingPoint? _findPointById(String id) {
    for (final p in pointsController.points) {
      if (p.pointId == id) return p;
    }
    return null;
  }

  void _loadPoints() {
    pointsController.load(
      status: filters.statusParam(),
      userId: AppConfig.userId,
    );
  }

  void _onRefreshRequested() {
    _loadPoints();
  }
  Future<void> _startLiveLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    if (permission == LocationPermission.deniedForever) return;

    const settings = LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: 5,
    );

    _posSub?.cancel();
    _posSub = Geolocator.getPositionStream(locationSettings: settings).listen((
      pos,
    ) {
      if (!mounted) return;

      final latLng = LatLng(pos.latitude, pos.longitude);

      setState(() {
        _myLatLng = latLng;
        _accuracyMeters = pos.accuracy;
      });

      if (!_centeredOnce) {
        _centeredOnce = true;
        mapController.move(latLng, 15);
      }
    }, onError: (_) {});
  }

  // ✅ “Google maps” κουμπί: κέντρο + “refresh”
  Future<void> _recenterToMyLocation() async {
    if (_myLatLng != null) {
      mapController.move(_myLatLng!, 15);
      return;
    }

    // Αν δεν έχουμε ακόμα θέση από stream, πάρε μια φορά
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    if (permission == LocationPermission.deniedForever) return;

    final pos = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.best,
    );

    final latLng = LatLng(pos.latitude, pos.longitude);

    setState(() {
      _myLatLng = latLng;
      _accuracyMeters = pos.accuracy;
    });

    mapController.move(latLng, 15);
  }

  @override
  Widget build(BuildContext context) {
    final points = _applyFilters(pointsController.points, filters);
    final markerPositions = _computeMarkerPositions(points);

    return Scaffold(
      // ❌ ΟΧΙ bottomNavigationBar εδώ (το βάζει ο TabsScaffold)
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Stack(
                alignment: Alignment.centerRight,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _SearchBar(
                          hint: 'Search charger',
                          onTap: () => context.go(
                            '/map/stations',
                            extra: {'filters': filters},
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _CircleIconButton(
                        icon: Icons.filter_list,
                        onTap: () async {
                          final result = await showFilters(
                            context,
                            initial: filters,
                          );
                          if (!mounted) return;
                          if (result != null) {
                            mapFiltersStore.value = result;
                          }
                        },
                      ),
                    ],
                  ),
                  if (pointsController.loading)
                    const Positioned(
                      top: 0,
                      right: 0,
                      child: _StatusPill(label: 'Loading chargers...'),
                    ),
                  if (pointsController.error != null)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: _StatusPill(
                        label: pointsController.error ?? 'Error',
                        isError: true,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: mapController,
                    options: MapOptions(
                      initialCenter: const LatLng(37.9838, 23.7275),
                      initialZoom: 11,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.wattup',
                      ),

                      // accuracy circle
                      if (_myLatLng != null && _accuracyMeters != null)
                        CircleLayer(
                          circles: [
                            CircleMarker(
                              point: _myLatLng!,
                              radius: _accuracyMeters!,
                              useRadiusInMeter: true,
                              color: const Color(0x332196F3),
                              borderColor: const Color(0x552196F3),
                              borderStrokeWidth: 1,
                            ),
                          ],
                        ),

                      MarkerLayer(
                        markers: [
                          // blue dot
                          if (_myLatLng != null)
                            Marker(
                              point: _myLatLng!,
                              width: 28,
                              height: 28,
                              child: const _MyLocationDot(),
                            ),

                          // chargers
                          ...points.map((p) {
                            final markerPoint = markerPositions[p.pointId];
                            final myBookingActiveNow = _isBookingActiveNow(p);
                            return Marker(
                              point: markerPoint ?? LatLng(p.lat, p.lon),
                              width: 40,
                              height: 40,
                              child: GestureDetector(
                                onTap: () => PointSelectionStore.select(p),
                                child: _MapPin(
                                  status: p.status,
                                  selected: _selectedPointId == p.pointId,
                                  myActiveBooking: myBookingActiveNow,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),

                  // ✅ recenter button (σαν google maps)
                  Positioned(
                    right: 16,
                    bottom: 110, // πάνω από το station preview
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      elevation: 3,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _recenterToMyLocation,
                        child: const Padding(
                          padding: EdgeInsets.all(12),
                          child: Icon(Icons.navigation, color: Colors.black),
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: points.isNotEmpty
                        ? _ChargerPreviewCard(
                            point: points[0],
                            onView: () => PointSelectionStore.select(points[0]),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openChargerSheet(
    BuildContext context,
    ChargingPoint point, {
    double? distanceKm,
  }) async {
    ChargingPoint current = point;
    void refreshCurrent() {
      final latest = _findPointById(current.pointId);
      if (latest != null) current = latest;
    }

    void Function(void Function())? sheetSetState;
    ActiveBooking? activeBooking;
    bool bookingCheckStarted = false;
    bool bookingCheckLoading = false;
    String? bookingCheckError;
    void onPointsUpdate() {
      if (sheetSetState == null) return;
      refreshCurrent();
      sheetSetState!(() {});
    }

    pointsController.addListener(onPointsUpdate);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        isDismissible: true,
        enableDrag: true,
        builder: (sheetContext) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(sheetContext).pop(),
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                sheetSetState = setSheetState;
                refreshCurrent();
                final p = current;
                final stationId = p.stationId;
                bool isSaved =
                    stationId != null && isStationSaved(stationId.toString());

                if (!bookingCheckStarted &&
                    p.status.toLowerCase() == 'reserved' &&
                    !p.myActiveBooking) {
                  bookingCheckStarted = true;
                  bookingCheckLoading = true;
                  buildBookingApi()
                      .fetchActiveBooking(
                        userId: AppConfig.userId,
                        pointId: p.pointId,
                      )
                      .then((b) {
                        if (!context.mounted) return;
                        setSheetState(() {
                          activeBooking = b;
                          bookingCheckLoading = false;
                        });
                      })
                      .catchError((e) {
                        if (!context.mounted) return;
                        setSheetState(() {
                          bookingCheckError = e.toString();
                          bookingCheckLoading = false;
                        });
                      });
                }

                final myBookingActiveNow = _isBookingActiveNow(p);
                final hasMyBooking =
                    (p.myBookingStart ?? '').isNotEmpty ||
                        (p.myBookingEnd ?? '').isNotEmpty;
                if (myBookingActiveNow && activeBooking == null) {
                  activeBooking = ActiveBooking(
                    bookingId: p.myBookingId ?? 0,
                    start: DateTime.now(),
                    end: _parseTs(p.myBookingEnd ?? '') ?? DateTime.now(),
                  );
                }

                final statusLower = p.status.toLowerCase();
                final canStart = statusLower == 'available' || myBookingActiveNow;

                return GestureDetector(
                  onTap: () {},
                  child: DraggableScrollableSheet(
                    initialChildSize: 0.58,
                    minChildSize: 0.30,
                    maxChildSize: 0.92,
                    builder: (context, scrollController) {
                      return Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                        ),
                        child: Stack(
                          children: [
                            ListView(
                              controller: scrollController,
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                10,
                                16,
                                24,
                              ),
                              children: [
                                Center(
                                  child: Container(
                                    width: 44,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFD9D9D9),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Padding(
                                  padding: const EdgeInsets.only(right: 40),
                                  child: Text(
                                    p.pointId,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  [
                                    if ((p.stationName ?? '').isNotEmpty)
                                      p.stationName!,
                                    if ((p.stationAddress ?? '').isNotEmpty)
                                      p.stationAddress!,
                                    if (distanceKm != null)
                                      '${distanceKm.toStringAsFixed(1)} km away',
                                  ].join('\n'),
                                  style: const TextStyle(
                                    color: Colors.black54,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    _InfoChip(
                                      icon: Icons.flash_on,
                                      label: '${p.cap} kW',
                                    ),
                                    const SizedBox(width: 10),
                                    _InfoChip(
                                      icon: Icons.attach_money,
                                      label: p.kwhPrice != null
                                          ? '${p.kwhPrice!.toStringAsFixed(2)} / kWh'
                                          : '-- / kWh',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                const Text(
                                  'Charger',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 8),
                                _ConnectorRow(
                                  type: p.providerName,
                                  powerKw: p.cap,
                                  available: statusLower == 'available' ||
                                      myBookingActiveNow,
                                  busyLabel: _busyEstimateLabel(
                                    statusLower: statusLower,
                                    myActiveBooking: myBookingActiveNow,
                                    myBookingEnd: p.myBookingEnd,
                                    reservationEndTime: p.reservationEndTime,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                if ((p.nextBookingStart ?? '').isNotEmpty)
                                  Text(
                                    'Next booking: ${p.nextBookingStart} - ${p.nextBookingEnd}',
                                    style: const TextStyle(
                                      color: Colors.black54,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                if (bookingCheckLoading)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 8),
                                    child: Text(
                                      'Checking booking...',
                                      style: TextStyle(
                                        color: Colors.black54,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                if (bookingCheckError != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      bookingCheckError!,
                                      style: const TextStyle(
                                        color: Color(0xFFB71C1C),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                if (myBookingActiveNow &&
                                    (p.myBookingEnd ?? '').isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      'Using • ${_timeRemaining(p.myBookingEnd)} left',
                                      style: const TextStyle(
                                        color: Color(0xFF1E40AF),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  )
                                else if (hasMyBooking)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      'Your booking: ${p.myBookingStart ?? ''} - ${p.myBookingEnd ?? ''}',
                                      style: const TextStyle(
                                        color: Colors.black54,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  )
                                else if (activeBooking != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      'Your booking until ${activeBooking!.end}',
                                      style: const TextStyle(
                                        color: Colors.black54,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 48,
                                        child: FilledButton(
                                          onPressed: ((p.stationId ?? '')
                                                      .isNotEmpty &&
                                                  canStart)
                                              ? () {
                                                  Navigator.of(sheetContext)
                                                      .pop();
                                                  context.push(
                                                    '/session',
                                                    extra: {
                                                      'stationId': p.stationId,
                                                      'pointId': p.pointId,
                                                      'pricePerKwh':
                                                          p.kwhPrice ?? 0,
                                                      if (myBookingActiveNow)
                                                        'bookingId':
                                                            p.myBookingId,
                                                      if (myBookingActiveNow)
                                                        'bookingEnd':
                                                            p.myBookingEnd,
                                                      if (activeBooking !=
                                                              null &&
                                                          !p.myActiveBooking)
                                                        'bookingId':
                                                            activeBooking!
                                                                .bookingId,
                                                      if (activeBooking !=
                                                              null &&
                                                          !p.myActiveBooking)
                                                        'bookingEnd':
                                                            activeBooking!.end
                                                                .toIso8601String(),
                                                      'nextBookingStart':
                                                          p.nextBookingStart ??
                                                              '',
                                                      'nextBookingEnd':
                                                          p.nextBookingEnd ??
                                                              '',
                                                      'reservationEndTime':
                                                          p.reservationEndTime ??
                                                              '',
                                                    },
                                                  );
                                                }
                                              : null,
                                          style: FilledButton.styleFrom(
                                            backgroundColor: Colors.black,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                          ),
                                          child:
                                              const Text('Start Charging'),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: SizedBox(
                                        height: 48,
                                        child: OutlinedButton(
                                          onPressed: () {
                                            if ((p.stationId ?? '').isEmpty) {
                                              return;
                                            }
                                            Navigator.of(sheetContext).pop();
                                            context.push(
                                              '/booking',
                                              extra: {
                                                'stationId': p.stationId,
                                                'pointId': p.pointId,
                                              },
                                            );
                                          },
                                          style: OutlinedButton.styleFrom(
                                            side: const BorderSide(
                                              color: Colors.black,
                                              width: 1.5,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                          ),
                                          child: const Text(
                                            'Book a Charger',
                                            style: TextStyle(
                                              color: Colors.black,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Positioned(
                              top: 10,
                              right: 16,
                              child: IconButton(
                                icon: Icon(
                                  isSaved
                                      ? Icons.bookmark
                                      : Icons.bookmark_border,
                                  size: 30,
                                  color: Colors.black,
                                ),
                                onPressed: () {
                                  if (stationId == null) return;
                                  toggleSavedStation(stationId.toString());
                                  setSheetState(
                                    () => isSaved =
                                        isStationSaved(stationId.toString()),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          );
        },
      );
    } finally {
      pointsController.removeListener(onPointsUpdate);
    }
  }

  List<ChargingPoint> _applyFilters(
    List<ChargingPoint> points,
    MapFilters filters,
  ) {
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

  Map<String, LatLng> _computeMarkerPositions(List<ChargingPoint> points) {
    final groups = <String, List<ChargingPoint>>{};
    for (final p in points) {
      final stationId = (p.stationId ?? '').trim();
      final key = stationId.isNotEmpty
          ? 'station:$stationId'
          : 'coords:${p.lat.toStringAsFixed(6)},${p.lon.toStringAsFixed(6)}';
      groups.putIfAbsent(key, () => []).add(p);
    }

    final positions = <String, LatLng>{};
    for (final group in groups.values) {
      if (group.length == 1) {
        final p = group.first;
        positions[p.pointId] = LatLng(p.lat, p.lon);
        continue;
      }
      group.sort((a, b) => a.pointId.compareTo(b.pointId));
      for (var i = 0; i < group.length; i++) {
        final p = group[i];
        positions[p.pointId] = _offsetLatLng(p.lat, p.lon, i, group.length);
      }
    }
    return positions;
  }

  LatLng _offsetLatLng(double lat, double lon, int index, int total) {
    if (total <= 1) return LatLng(lat, lon);
    const radiusMeters = 18.0;
    final angle = (2 * math.pi * index) / total;
    final dx = radiusMeters * math.cos(angle);
    final dy = radiusMeters * math.sin(angle);
    final latOffset = dy / 111000.0;
    final lonOffset = dx / (111000.0 * math.cos(lat * math.pi / 180.0));
    return LatLng(lat + latOffset, lon + lonOffset);
  }

  DateTime? _parseTs(String s) {
    var v = s;
    if (v.contains(' ') && !v.contains('T')) {
      v = v.replaceFirst(' ', 'T');
    }
    if (RegExp(r'\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}$').hasMatch(v)) {
      v = '${v}:00';
    }
    try {
      return DateTime.parse(v);
    } catch (_) {
      return null;
    }
  }

  bool _isBookingActiveNow(ChargingPoint p) {
    final start = _parseTs(p.myBookingStart ?? '');
    final end = _parseTs(p.myBookingEnd ?? '');
    if (start == null || end == null) return false;
    final now = DateTime.now();
    return now.isAfter(start) && now.isBefore(end);
  }

  String _timeRemaining(String? end) {
    if (end == null || end.isEmpty) return '--';
    final dt = _parseTs(end);
    if (dt == null) return '--';
    final diff = dt.difference(DateTime.now());
    if (diff.isNegative) return '0m';
    final mins = diff.inMinutes;
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  String? _busyEstimateLabel({
    required String statusLower,
    required bool myActiveBooking,
    required String? myBookingEnd,
    required String? reservationEndTime,
  }) {
    if (statusLower == 'available' || myActiveBooking) return null;
    if (statusLower == 'reserved') {
      return _timeRemaining(myBookingEnd ?? reservationEndTime);
    }
    if (statusLower == 'charging') {
      return '≤ 1h';
    }
    return null;
  }
}

class _MapPin extends StatelessWidget {
  final String? status;
  final bool selected;
  final bool myActiveBooking;
  const _MapPin({
    this.status,
    this.selected = false,
    this.myActiveBooking = false,
  });

  Color _colorForStatus() {
    if (myActiveBooking) return const Color(0xFF1E40AF);
    switch ((status ?? '').toLowerCase()) {
      case 'available':
        return const Color(0xFF2E7D32);
      case 'reserved':
        return const Color(0xFFB71C1C);
      case 'charging':
        return const Color(0xFFB71C1C);
      case 'offline':
      case 'malfunction':
        return const Color(0xFFB71C1C);
      default:
        return Colors.black;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _colorForStatus(),
        shape: BoxShape.circle,
        border: selected ? Border.all(color: Colors.white, width: 3) : null,
      ),
      child: const Center(
        child: Icon(Icons.bolt, size: 18, color: Colors.white),
      ),
    );
  }
}

class _MyLocationDot extends StatelessWidget {
  const _MyLocationDot();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: const Color(0xFF2196F3),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(
              blurRadius: 10,
              spreadRadius: 1,
              color: Color(0x332196F3),
            ),
          ],
        ),
      ),
    );
  }
}

double? _distanceKmForPoint(LatLng? a, ChargingPoint point) {
  if (a == null) return null;
  final meters = Geolocator.distanceBetween(
    a.latitude,
    a.longitude,
    point.lat,
    point.lon,
  );
  return meters / 1000.0;
}

class _SearchBar extends StatelessWidget {
  final String hint;
  final VoidCallback? onTap;
  const _SearchBar({required this.hint, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFEDEDED),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, size: 20, color: Colors.black54),
            const SizedBox(width: 8),
            Text(hint, style: const TextStyle(color: Colors.black54)),
          ],
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _CircleIconButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFFEDEDED),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Icon(icon, size: 20, color: Colors.black87),
      ),
    );
  }
}

class _ChargerPreviewCard extends StatelessWidget {
  final ChargingPoint point;
  final double? distanceKm;
  final VoidCallback onView;
  const _ChargerPreviewCard({
    required this.point,
    required this.onView,
    this.distanceKm,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            blurRadius: 18,
            offset: Offset(0, 8),
            color: Color(0x22000000),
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
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  point.pointId,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                if ((point.stationName ?? '').isNotEmpty)
                  Text(
                    point.stationName!,
                    style:
                        const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                if (distanceKm != null)
                  Text(
                    '${distanceKm!.toStringAsFixed(1)} km',
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            height: 40,
            child: FilledButton(onPressed: onView, child: const Text('View')),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final bool isError;
  const _StatusPill({required this.label, this.isError = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFFE4E4) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            blurRadius: 12,
            offset: Offset(0, 6),
            color: Color(0x22000000),
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isError ? const Color(0xFFB71C1C) : Colors.black87,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.black87),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _ConnectorRow extends StatelessWidget {
  final String type;
  final int powerKw;
  final bool available;
  final String? busyLabel;

  const _ConnectorRow({
    required this.type,
    required this.powerKw,
    required this.available,
    this.busyLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.cable, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$type • $powerKw kW',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: available
                  ? const Color(0xFFDFF7E3)
                  : const Color(0xFFFFE1E1),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              available
                  ? 'Available'
                  : (busyLabel == null ? 'Busy' : 'Busy • $busyLabel'),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: available
                    ? const Color(0xFF137A2A)
                    : const Color(0xFF8A1A1A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
