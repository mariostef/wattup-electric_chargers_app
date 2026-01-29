import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import 'filters.dart';
import '../../data/mock_stations.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  MapFilters filters = MapFilters.defaults();

  final MapController mapController = MapController();

  LatLng? _myLatLng;
  double? _accuracyMeters;

  StreamSubscription<Position>? _posSub;
  bool _centeredOnce = false;

  @override
  void initState() {
    super.initState();
    _startLiveLocation();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    super.dispose();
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
    return Scaffold(
      // ❌ ΟΧΙ bottomNavigationBar εδώ (το βάζει ο TabsScaffold)
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _SearchBar(
                      hint: 'Search station',
                      onTap: () => context.go('/map/stations'),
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
                      if (result != null) setState(() => filters = result);
                    },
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

                          // stations
                          ...demoStations.map((s) {
                            final pos = _fakeLatLngForStation(s.id);
                            return Marker(
                              point: pos,
                              width: 40,
                              height: 40,
                              child: GestureDetector(
                                onTap: () => _openStationSheet(context, s),
                                child: const _MapPin(),
                              ),
                            );
                          }).toList(),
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
                    child: _StationPreviewCard(
                      station: demoStations[0],
                      onView: () => _openStationSheet(context, demoStations[0]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

LatLng _fakeLatLngForStation(String id) {
  switch (id) {
    case 'st1':
      return const LatLng(37.975, 23.734);
    case 'st2':
      return const LatLng(38.045, 23.805);
    default:
      return const LatLng(37.940, 23.645);
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.black,
        shape: BoxShape.circle,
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

void _openStationSheet(BuildContext context, Station station) {
  showModalBottomSheet<void>(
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
            bool isSaved = isStationSaved(station.id);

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
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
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
                                station.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${station.address}\n${station.distanceKm.toStringAsFixed(1)} km away',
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
                                  label: '${station.maxKw} kW',
                                ),
                                const SizedBox(width: 10),
                                _InfoChip(
                                  icon: Icons.attach_money,
                                  label:
                                      '${station.pricePerKwh.toStringAsFixed(2)} / kWh',
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            const Text(
                              'Connectors',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            ...station.connectors.map(
                              (c) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _ConnectorRow(
                                  type: c.type,
                                  powerKw: c.powerKw,
                                  available: c.available,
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
                                      onPressed: () {
                                        Navigator.of(sheetContext).pop();
                                        context.push(
                                          '/session',
                                          extra: {'stationId': station.id},
                                        );
                                      },
                                      style: FilledButton.styleFrom(
                                        backgroundColor: Colors.black,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                      ),
                                      child: const Text('Start Charging'),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: OutlinedButton(
                                      onPressed: () {
                                        Navigator.of(sheetContext).pop();
                                        context.push('/booking');
                                      },
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(
                                          color: Colors.black,
                                          width: 1.5,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'Book Slot',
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
                              isSaved ? Icons.bookmark : Icons.bookmark_border,
                              size: 30,
                              color: Colors.black,
                            ),
                            onPressed: () {
                              toggleSavedStation(station.id);
                              setSheetState(
                                () => isSaved = isStationSaved(station.id),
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

class _StationPreviewCard extends StatelessWidget {
  final Station station;
  final VoidCallback onView;
  const _StationPreviewCard({required this.station, required this.onView});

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
                  station.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${station.distanceKm.toStringAsFixed(1)} km',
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

  const _ConnectorRow({
    required this.type,
    required this.powerKw,
    required this.available,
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
              available ? 'Available' : 'Busy',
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
