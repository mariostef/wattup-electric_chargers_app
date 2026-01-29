import 'package:flutter/material.dart';

/// ------------------ Model ------------------

class MapFilters {
  final bool useMyLocation;

  // Charger types (demo όπως στο figma: Type 1..Type 5)
  final bool type1;
  final bool type2;
  final bool type3;
  final bool type4;
  final bool type5;

  // Charging power range
  final double minKw;
  final double maxKw;

  // Access
  final bool availableStations;
  final bool inUseStations;

  const MapFilters({
    required this.useMyLocation,
    required this.type1,
    required this.type2,
    required this.type3,
    required this.type4,
    required this.type5,
    required this.minKw,
    required this.maxKw,
    required this.availableStations,
    required this.inUseStations,
  });

  factory MapFilters.defaults() => const MapFilters(
    useMyLocation: true,
    type1: true,
    type2: true,
    type3: false,
    type4: false,
    type5: false,
    minKw: 0,
    maxKw: 350,
    availableStations: true,
    inUseStations: false,
  );

  MapFilters copyWith({
    bool? useMyLocation,
    bool? type1,
    bool? type2,
    bool? type3,
    bool? type4,
    bool? type5,
    double? minKw,
    double? maxKw,
    bool? availableStations,
    bool? inUseStations,
  }) {
    return MapFilters(
      useMyLocation: useMyLocation ?? this.useMyLocation,
      type1: type1 ?? this.type1,
      type2: type2 ?? this.type2,
      type3: type3 ?? this.type3,
      type4: type4 ?? this.type4,
      type5: type5 ?? this.type5,
      minKw: minKw ?? this.minKw,
      maxKw: maxKw ?? this.maxKw,
      availableStations: availableStations ?? this.availableStations,
      inUseStations: inUseStations ?? this.inUseStations,
    );
  }
}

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
  late bool useMyLocation;

  late bool type1;
  late bool type2;
  late bool type3;
  late bool type4;
  late bool type5;

  late RangeValues powerRange;

  late bool availableStations;
  late bool inUseStations;

  @override
  void initState() {
    super.initState();
    useMyLocation = widget.initial.useMyLocation;

    type1 = widget.initial.type1;
    type2 = widget.initial.type2;
    type3 = widget.initial.type3;
    type4 = widget.initial.type4;
    type5 = widget.initial.type5;

    powerRange = RangeValues(widget.initial.minKw, widget.initial.maxKw);

    availableStations = widget.initial.availableStations;
    inUseStations = widget.initial.inUseStations;
  }

  void _reset() {
    final d = MapFilters.defaults();
    setState(() {
      useMyLocation = d.useMyLocation;
      type1 = d.type1;
      type2 = d.type2;
      type3 = d.type3;
      type4 = d.type4;
      type5 = d.type5;
      powerRange = RangeValues(d.minKw, d.maxKw);
      availableStations = d.availableStations;
      inUseStations = d.inUseStations;
    });
  }

  void _apply() {
    final result = MapFilters(
      useMyLocation: useMyLocation,
      type1: type1,
      type2: type2,
      type3: type3,
      type4: type4,
      type5: type5,
      minKw: powerRange.start,
      maxKw: powerRange.end,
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
                      title: 'Location',
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Use My Current Location',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          Switch(
                            value: useMyLocation,
                            onChanged: (v) => setState(() => useMyLocation = v),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    _SectionCard(
                      title: 'Charger Type',
                      child: Column(
                        children: [
                          _CheckRow(
                            label: 'Type 1',
                            value: type1,
                            onChanged: (v) => setState(() => type1 = v),
                          ),
                          const SizedBox(height: 8),
                          _CheckRow(
                            label: 'Type 2',
                            value: type2,
                            onChanged: (v) => setState(() => type2 = v),
                          ),
                          const SizedBox(height: 8),
                          _CheckRow(
                            label: 'Type 3',
                            value: type3,
                            onChanged: (v) => setState(() => type3 = v),
                          ),
                          const SizedBox(height: 8),
                          _CheckRow(
                            label: 'Type 4',
                            value: type4,
                            onChanged: (v) => setState(() => type4 = v),
                          ),
                          const SizedBox(height: 8),
                          _CheckRow(
                            label: 'Type 5',
                            value: type5,
                            onChanged: (v) => setState(() => type5 = v),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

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
                      title: 'Access',
                      child: Column(
                        children: [
                          _AccessRow(
                            icon: Icons.bolt,
                            label: 'Available Stations',
                            value: availableStations,
                            onChanged: (v) =>
                                setState(() => availableStations = v),
                          ),
                          const SizedBox(height: 10),
                          _AccessRow(
                            icon: Icons.bolt_outlined,
                            label: 'In Use Stations',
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

class _CheckRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _CheckRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
          ],
        ),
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
