import 'package:flutter/material.dart';

/// ------------------ Model ------------------

class MapFilters {
  // Charging power range
  final double minKw;
  final double maxKw;

  // Price per kWh range
  final double minPrice;
  final double maxPrice;

  // Access
  final bool availableStations;
  final bool inUseStations;

  const MapFilters({
    required this.minKw,
    required this.maxKw,
    required this.minPrice,
    required this.maxPrice,
    required this.availableStations,
    required this.inUseStations,
  });

  factory MapFilters.defaults() => const MapFilters(
    minKw: 0,
    maxKw: 350,
    minPrice: 0,
    maxPrice: 1.0,
    availableStations: false,
    inUseStations: false,
  );

  List<String> statusFilterList() {
    if (!availableStations && !inUseStations) return [];
    if (availableStations && inUseStations) {
      return const ["available", "charging", "reserved"];
    }
    if (availableStations) return const ["available"];
    return const ["charging", "reserved"];
  }

  String? statusParam() {
    final list = statusFilterList();
    if (list.isEmpty) return null;
    return list.join(",");
  }

  bool get isPriceFilterActive => minPrice > 0 || maxPrice < 1.0;

  MapFilters copyWith({
    double? minKw,
    double? maxKw,
    double? minPrice,
    double? maxPrice,
    bool? availableStations,
    bool? inUseStations,
  }) {
    return MapFilters(
      minKw: minKw ?? this.minKw,
      maxKw: maxKw ?? this.maxKw,
      minPrice: minPrice ?? this.minPrice,
      maxPrice: maxPrice ?? this.maxPrice,
      availableStations: availableStations ?? this.availableStations,
      inUseStations: inUseStations ?? this.inUseStations,
    );
  }
}

final ValueNotifier<MapFilters> mapFiltersStore =
    ValueNotifier<MapFilters>(MapFilters.defaults());

/// ------------------ Bottom sheet API ------------------

Future<MapFilters?> showFilters(
  BuildContext context, {
  required MapFilters initial,
}) {
  return showModalBottomSheet<MapFilters>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _FiltersSheet(initial: initial),
  );
}

/// ------------------ UI ------------------

class _FiltersSheet extends StatefulWidget {
  final MapFilters initial;

  const _FiltersSheet({required this.initial});

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late RangeValues powerRange;
  late RangeValues priceRange;

  late bool availableStations;
  late bool inUseStations;

  @override
  void initState() {
    super.initState();
    powerRange = RangeValues(widget.initial.minKw, widget.initial.maxKw);
    priceRange = RangeValues(widget.initial.minPrice, widget.initial.maxPrice);

    availableStations = widget.initial.availableStations;
    inUseStations = widget.initial.inUseStations;
  }

  void _reset() {
    final d = MapFilters.defaults();
    setState(() {
      powerRange = RangeValues(d.minKw, d.maxKw);
      priceRange = RangeValues(d.minPrice, d.maxPrice);
      availableStations = d.availableStations;
      inUseStations = d.inUseStations;
    });
  }

  void _apply() {
    final result = MapFilters(
      minKw: powerRange.start,
      maxKw: powerRange.end,
      minPrice: priceRange.start,
      maxPrice: priceRange.end,
      availableStations: availableStations,
      inUseStations: inUseStations,
    );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.of(context).padding.bottom;

    return Container(
      margin: const EdgeInsets.only(top: 40),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),

            // Header (X + title)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(onPressed: _reset, child: const Text('Reset')),
                ],
              ),
            ),

            const SizedBox(height: 6),

            // Body (scrollable)
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                child: Column(
                  children: [
                    _SectionCard(
                      title: 'Charging Power',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${powerRange.start.toStringAsFixed(0)} kW  —  ${powerRange.end.toStringAsFixed(0)} kW',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 10),
                          RangeSlider(
                            values: powerRange,
                            min: 0,
                            max: 350,
                            divisions: 35,
                            labels: RangeLabels(
                              powerRange.start.toStringAsFixed(0),
                              powerRange.end.toStringAsFixed(0),
                            ),
                            onChanged: (v) => setState(() => powerRange = v),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    _SectionCard(
                      title: 'Price (€/kWh)',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${priceRange.start.toStringAsFixed(2)} €  —  ${priceRange.end.toStringAsFixed(2)} €',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 10),
                          RangeSlider(
                            values: priceRange,
                            min: 0,
                            max: 1.0,
                            divisions: 100,
                            labels: RangeLabels(
                              priceRange.start.toStringAsFixed(2),
                              priceRange.end.toStringAsFixed(2),
                            ),
                            onChanged: (v) => setState(() => priceRange = v),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    _SectionCard(
                      title: 'Access',
                      child: Column(
                        children: [
                          _AccessRow(
                            icon: Icons.bolt,
                            label: 'Available Chargers',
                            value: availableStations,
                            onChanged: (v) =>
                                setState(() => availableStations = v),
                          ),
                          const SizedBox(height: 10),
                          _AccessRow(
                            icon: Icons.bolt_outlined,
                            label: 'In Use Chargers',
                            value: inUseStations,
                            onChanged: (v) => setState(() => inUseStations = v),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Apply button bottom
            Padding(
              padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + safeBottom),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _apply,
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text('Apply'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ------------------ Small widgets ------------------

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEDED),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _AccessRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _AccessRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
        ],
      ),
    );
  }
}
