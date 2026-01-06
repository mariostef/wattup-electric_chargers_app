import 'package:flutter/material.dart';
import '../../shared/widgets/app_bottom_nav.dart';
import 'filter_sheet.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  MapFilters filters = MapFilters.defaults();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: AppBottomNav(
        currentIndex: 0,
        onTap: (i) {
          // TODO: όταν φτιάξουμε routes για tabs, θα κάνουμε navigation εδώ.
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Tab $i (TODO)')),
          );
        },
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),

            // Top controls
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _SearchBar(
                      hint: 'Search station',
                      onTap: () {
                        // TODO: Search screen / search overlay
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  _CircleIconButton(
                    icon: Icons.filter_list,
                    onTap: () async {
                      final result = await showFilterSheet(
                        context,
                        initial: filters,
                      );
                      if (result != null) {
                        setState(() => filters = result);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Filters: ${filters.maxDistanceKm.toStringAsFixed(0)}km, '
                              'avail=${filters.onlyAvailable}, '
                              'CCS=${filters.ccs}, Type2=${filters.type2}, '
                              'CHAdeMO=${filters.chademo}',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  const SizedBox(width: 10),
                  _CircleIconButton(
                    icon: Icons.my_location,
                    onTap: () {
                      // TODO: center map on user
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Center location (TODO)')),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Map placeholder + pins
            Expanded(
              child: Stack(
                children: [
                  Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF4F4F4),
                    ),
                    child: const Center(
                      child: Text(
                        'MAP (placeholder)',
                        style: TextStyle(color: Colors.black54),
                      ),
                    ),
                  ),

                  // Example pins
                  Positioned(
                    left: 70,
                    top: 120,
                    child: _StationPin(
                      onTap: () => _openStationSheet(
                        context,
                        _demoStations[0],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 85,
                    top: 220,
                    child: _StationPin(
                      onTap: () => _openStationSheet(
                        context,
                        _demoStations[1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 160,
                    bottom: 220,
                    child: _StationPin(
                      onTap: () => _openStationSheet(
                        context,
                        _demoStations[2],
                      ),
                    ),
                  ),

                  // Small “selected station” card preview (optional)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: _StationPreviewCard(
                      station: _demoStations[0],
                      onView: () => _openStationSheet(
                        context,
                        _demoStations[0],
                      ),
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

void _openStationSheet(BuildContext context, Station station) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return DraggableScrollableSheet(
        initialChildSize: 0.42,
        minChildSize: 0.28,
        maxChildSize: 0.9,
        builder: (context, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: ListView(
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

                Text(
                  station.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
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
                      label: '${station.pricePerKwh.toStringAsFixed(2)} / kWh',
                    ),
                    const SizedBox(width: 10),
                    _InfoChip(
                      icon: Icons.ev_station,
                      label: '${station.available}/${station.total} available',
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

                SizedBox(
                  height: 46,
                  child: FilledButton(
                    onPressed: () {
                      // TODO: navigate to booking/charging flow
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Start charging (TODO)')),
                      );
                    },
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text('Start charging'),
                  ),
                ),
              ],
            ),
          );
        },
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
            Text(
              hint,
              style: const TextStyle(color: Colors.black54),
            ),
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

class _StationPin extends StatelessWidget {
  final VoidCallback onTap;
  const _StationPin({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 26,
        height: 26,
        decoration: const BoxDecoration(
          color: Colors.black,
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: Icon(Icons.bolt, size: 16, color: Colors.white),
        ),
      ),
    );
  }
}

class _StationPreviewCard extends StatelessWidget {
  final Station station;
  final VoidCallback onView;

  const _StationPreviewCard({
    required this.station,
    required this.onView,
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
                  station.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${station.distanceKm.toStringAsFixed(1)} km • ${station.available}/${station.total} available',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            height: 40,
            child: FilledButton(
              onPressed: onView,
              child: const Text('View'),
            ),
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
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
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
              color: available ? const Color(0xFFDFF7E3) : const Color(0xFFFFE1E1),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              available ? 'Available' : 'Busy',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: available ? const Color(0xFF137A2A) : const Color(0xFF8A1A1A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/* ------------------ Demo data ------------------ */

class Station {
  final String id;
  final String name;
  final String address;
  final double distanceKm;
  final int maxKw;
  final double pricePerKwh;
  final int available;
  final int total;
  final List<Connector> connectors;

  const Station({
    required this.id,
    required this.name,
    required this.address,
    required this.distanceKm,
    required this.maxKw,
    required this.pricePerKwh,
    required this.available,
    required this.total,
    required this.connectors,
  });
}

class Connector {
  final String type;
  final int powerKw;
  final bool available;

  const Connector({
    required this.type,
    required this.powerKw,
    required this.available,
  });
}

const _demoStations = <Station>[
  Station(
    id: 'st1',
    name: 'Wattup Station — Syntagma',
    address: 'Syntagma Square, Athens',
    distanceKm: 1.2,
    maxKw: 150,
    pricePerKwh: 0.45,
    available: 2,
    total: 4,
    connectors: [
      Connector(type: 'CCS', powerKw: 150, available: true),
      Connector(type: 'Type 2', powerKw: 22, available: false),
    ],
  ),
  Station(
    id: 'st2',
    name: 'Wattup Station — Marousi',
    address: 'Kifisias Ave, Athens',
    distanceKm: 7.8,
    maxKw: 50,
    pricePerKwh: 0.39,
    available: 1,
    total: 3,
    connectors: [
      Connector(type: 'CCS', powerKw: 50, available: true),
      Connector(type: 'CHAdeMO', powerKw: 50, available: false),
    ],
  ),
  Station(
    id: 'st3',
    name: 'Wattup Station — Piraeus',
    address: 'Port of Piraeus',
    distanceKm: 11.4,
    maxKw: 22,
    pricePerKwh: 0.29,
    available: 3,
    total: 3,
    connectors: [
      Connector(type: 'Type 2', powerKw: 22, available: true),
    ],
  ),
];


